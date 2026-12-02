#!/usr/bin/env python3
"""Extract simple autosomal deletions from the HG002 v5.0q benchmark."""

import argparse
import sys
import gzip
from bisect import bisect_right
from collections import Counter, defaultdict
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
BENCHMARK_DIR = ROOT / 'GIAB/benchmark/v5.0q'
PREFIX = 'HG002_GRCh38_v5.0q_stvar'
AUTOSOMES = [f'chr{number}' for number in range(1, 23)]


def read_benchmark_regions(path):
    regions = defaultdict(list)
    with path.open() as handle:
        for line in handle:
            if not line.strip() or line.startswith('#'):
                continue
            chrom, start, end = line.split()[:3]
            if chrom in AUTOSOMES:
                start, end = int(start), int(end)
                if start < 0 or end <= start:
                    raise ValueError(f'Invalid BED interval: {line.strip()}')
                regions[chrom].append((start, end))

    merged_regions = {}
    for chrom, intervals in regions.items():
        merged = []
        for start, end in sorted(intervals):
            if merged and start <= merged[-1][1]:
                merged[-1] = (merged[-1][0], max(end, merged[-1][1]))
            else:
                merged.append((start, end))
        merged_regions[chrom] = ([start for start, end in merged], merged)
    return merged_regions


def fully_contained(chrom, start, end, regions):
    starts, intervals = regions.get(chrom, ([], []))
    index = bisect_right(starts, start) - 1
    return index >= 0 and end <= intervals[index][1]


def deletion_interval(position, reference, alternate):
    """Return the deleted reference interval in zero-based BED coordinates."""
    if not reference or not alternate or any(base not in 'ACGT' for base in reference + alternate):
        return None
    if len(reference) <= len(alternate):
        return None

    prefix_length = 0
    while prefix_length < len(alternate) and reference[prefix_length] == alternate[prefix_length]:
        prefix_length += 1
    suffix_length = 0
    while suffix_length < len(alternate) - prefix_length and reference[-1 - suffix_length] == alternate[-1 - suffix_length]:
        suffix_length += 1
    if prefix_length + suffix_length != len(alternate):
        return None

    start = position - 1 + prefix_length
    end = position - 1 + len(reference) - suffix_length
    return start, end


def read_deletions(path, regions, minimum_size):
    counts = Counter()
    candidates = defaultdict(list)
    deletion_spans = defaultdict(list)
    sample_index = None
    with gzip.open(path, 'rt') as handle:
        for line in handle:
            if line.startswith('#CHROM'):
                sample_index = line.rstrip('\n').split('\t').index('HG002')
                continue
            if line.startswith('#'):
                continue
            fields = line.rstrip('\n').split('\t')
            chrom, position, _, reference, alternate, _, filter_status, info = fields[:8]
            if 'SVTYPE=DEL' not in info.split(';'):
                continue
            counts['SV deletion records'] += 1
            if chrom not in AUTOSOMES:
                counts['Non-autosomal deletions'] += 1
                continue
            position = int(position)
            if sample_index is None:
                raise ValueError('Missing HG002 VCF sample header')
            format_values = dict(zip(fields[8].split(':'), fields[sample_index].split(':')))
            genotype = format_values.get('GT', '.')
            interval = deletion_interval(position, reference, alternate)
            # Include even smaller or filtered SV deletions in the ambiguity check.
            # For complex alleles, conservatively use the full REF span.
            span_start, span_end = interval or (position - 1, position - 1 + len(reference))
            record_number = counts['SV deletion records']
            deletion_spans[chrom].append((span_start, span_end, record_number))
            info_values = dict(entry.split('=', 1) for entry in info.split(';') if '=' in entry)
            if abs(int(info_values['SVLEN'])) < minimum_size:
                counts['Below minimum size'] += 1
                continue
            if filter_status not in ('.', 'PASS'):
                counts['Filtered'] += 1
                continue
            if interval is None or interval[1] - interval[0] != abs(int(info_values['SVLEN'])):
                counts['Complex or inconsistent deletion'] += 1
                continue
            if genotype not in ('0|1', '1|0', '1|1', '0/1', '1/0', '1/1'):
                counts['Unsupported genotype'] += 1
                continue
            start, end = interval
            if not fully_contained(chrom, start, end, regions):
                counts['Not fully contained'] += 1
                continue
            copy_number = 0 if genotype in ('1|1', '1/1') else 1
            candidates[chrom].append((start, end, copy_number, record_number))
    if sample_index is None:
        raise ValueError('Missing HG002 VCF sample header')
    return candidates, deletion_spans, counts


def exclude_overlapping_deletions(candidates, deletion_spans, counts):
    retained = []
    for chrom in AUTOSOMES:
        spans = sorted(deletion_spans[chrom])
        for start, end, copy_number, record_number in sorted(candidates[chrom]):
            overlapping = False
            for other_start, other_end, other_record in spans:
                if other_start >= end:
                    break
                if other_record != record_number and other_end > start:
                    overlapping = True
                    break
            if overlapping:
                counts['Overlapping SV deletions'] += 1
                continue
            retained.append((chrom, start, end, copy_number))
    return retained


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--vcf', type=Path, default=BENCHMARK_DIR / f'{PREFIX}.vcf.gz')
    parser.add_argument('--regions', type=Path, default=BENCHMARK_DIR / f'{PREFIX}.benchmark.bed')
    parser.add_argument('--output', type=Path, default=BENCHMARK_DIR / 'HG002_GRCh38_v5.0q_deletions.bed')
    parser.add_argument('--minimum-size', type=int, default=1000)
    parser.add_argument('--force', action='store_true')
    args = parser.parse_args()
    if args.minimum_size < 1:
        parser.error('--minimum-size must be positive')
    if args.output.exists() and not args.force:
        parser.error(f'Output already exists: {args.output}; use --force to replace it')

    regions = read_benchmark_regions(args.regions)
    candidates, deletion_spans, counts = read_deletions(args.vcf, regions, args.minimum_size)
    retained = exclude_overlapping_deletions(candidates, deletion_spans, counts)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    temporary_output = args.output.with_name(args.output.name + '.part')
    with temporary_output.open('w') as handle:
        for chrom, start, end, copy_number in retained:
            handle.write(f'{chrom}\t{start}\t{end}\t{copy_number}\n')
    temporary_output.replace(args.output)

    print(f'Minimum deletion size: {args.minimum_size:,} bp')
    print(f'Output: {args.output}')
    print(f'\n{"Selection metric":<38} {"Records":>10}')
    for metric in ('SV deletion records', 'Non-autosomal deletions', 'Below minimum size', 'Filtered',
                   'Complex or inconsistent deletion', 'Unsupported genotype', 'Not fully contained', 'Overlapping SV deletions'):
        print(f'{metric:<38} {counts[metric]:>10,}')
    print(f'{"Retained":<38} {len(retained):>10,}')
    print(f'\n{"Deletion size":<22} {"CN 0":>10} {"CN 1":>10} {"Total":>10}')
    for lower, upper, label in ((0, 1000, '<1 kb'), (1000, 10000, '1 kb - 10 kb'), (10000, 100000, '10 kb - 100 kb'),
                                (100000, 1000000, '100 kb - 1 Mb'), (1000000, float('inf'), '>=1 Mb')):
        size_counts = Counter(copy_number for _, start, end, copy_number in retained if lower <= end - start < upper)
        print(f'{label:<22} {size_counts[0]:>10,} {size_counts[1]:>10,} {sum(size_counts.values()):>10,}')


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, EOFError) as error:
        print(f'ERROR: {error}', file=sys.stderr)
        sys.exit(2)
