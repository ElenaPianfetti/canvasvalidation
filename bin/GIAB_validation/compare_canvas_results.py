#!/usr/bin/env python3
"""Compare single-sample Canvas VCFs by exact records, events and copy-number profiles."""
import argparse
from collections import Counter, defaultdict
import csv
from dataclasses import dataclass
import gzip
from pathlib import Path
import sys


@dataclass(frozen=True)
class Segment:
    chrom: str
    start: int  # zero-based, inclusive
    end: int    # exclusive
    kind: str
    cn: int
    passed: bool
    id: str

    @property
    def length(self):
        return self.end - self.start


def read_vcf(path):
    if path.is_dir():
        path = path / 'CNV.vcf.gz'
    records, segments, contigs = Counter(), [], {}
    sample = None
    with gzip.open(path, 'rt') as handle:
        for line in handle:
            if line.startswith('##contig=<ID='):
                fields = dict(field.split('=', 1) for field in line.strip()[10:-1].split(','))
                contigs[fields['ID']] = int(fields['length'])
            elif line.startswith('#CHROM'):
                fields = line.rstrip('\n').split('\t')
                if len(fields) != 10 or fields[9] != 'HG002':
                    raise ValueError(f'{path}: expected one HG002 sample')
                sample = fields[9]
            elif not line.startswith('#'):
                fields = line.rstrip('\n').split('\t')
                chrom, position, record_id, _, _, _, filter_status, info_fields, format_fields, sample_values = fields
                annotations = dict(field.split('=', 1) for field in info_fields.split(';') if '=' in field)
                genotype = dict(zip(format_fields.split(':'), sample_values.split(':')))
                prefix, kind, _, coordinates = record_id.split(':')
                if prefix != 'Canvas' or kind not in ('REF', 'GAIN', 'LOSS'):
                    raise ValueError(f'Unsupported Canvas ID: {record_id}')
                # Symbolic variants use an anchor at POS; REF segments do not.
                start = int(position) - (kind == 'REF')
                end = int(annotations['END'])
                if coordinates != f'{start + 1}-{end}' or end <= start:
                    raise ValueError(f'Invalid interval: {record_id}')
                if kind != 'REF' and int(annotations['CNVLEN']) != end - start:
                    raise ValueError(f'CNVLEN inconsistent with coordinates: {record_id}')
                if not 0 <= start < end <= contigs[chrom]:
                    raise ValueError(f'Interval outside contig: {record_id}')
                segments.append(Segment(chrom, start, end, kind, int(genotype['CN']),
                                        filter_status == 'PASS' and genotype['FT'] == 'PASS', record_id))
                records[tuple(fields)] += 1
    if sample is None or not records:
        raise ValueError(f'{path}: missing sample header or empty callset')
    segments.sort(key=lambda s: (s.chrom, s.start, s.end))
    for previous_segment, next_segment in zip(segments, segments[1:]):
        if previous_segment.chrom == next_segment.chrom and previous_segment.end > next_segment.start:
            raise ValueError(f'Overlapping segments within {path}: {previous_segment.id}, {next_segment.id}')
    return records, segments, contigs


def intersections(first_segments, second_segments):
    """Sweep two sorted, internally non-overlapping interval lists."""
    first_index = second_index = 0
    while first_index < len(first_segments) and second_index < len(second_segments):
        first_segment, second_segment = first_segments[first_index], second_segments[second_index]
        if first_segment.chrom < second_segment.chrom:
            first_index += 1
        elif first_segment.chrom > second_segment.chrom:
            second_index += 1
        else:
            overlap_bp = min(first_segment.end, second_segment.end) - max(first_segment.start, second_segment.start)
            if overlap_bp > 0:
                yield first_segment, second_segment, overlap_bp
            if first_segment.end <= second_segment.end:
                first_index += 1
            if second_segment.end <= first_segment.end:
                second_index += 1


def percent(numerator, denominator):
    return f'{100 * numerator / denominator:.2f}%' if denominator else 'NA'


def matching(edges, threshold, require_same_copy_number):
    """Maximum-cardinality one-to-one matching; prefer greater overlap locally."""
    candidate_matches = defaultdict(list)
    for first_segment, second_segment, overlap_bp in edges:
        if first_segment.kind == second_segment.kind and (not require_same_copy_number or first_segment.cn == second_segment.cn) and overlap_bp >= threshold * max(first_segment.length, second_segment.length):
            candidate_matches[first_segment].append((second_segment, overlap_bp / max(first_segment.length, second_segment.length)))
    for first_segment in candidate_matches:
        candidate_matches[first_segment].sort(key=lambda candidate: (-candidate[1], candidate[0].id))
    matched_first_by_second = {}

    def augment(first_segment, visited_second_segments):
        for second_segment, _ in candidate_matches[first_segment]:
            if second_segment in visited_second_segments:
                continue
            visited_second_segments.add(second_segment)
            if second_segment not in matched_first_by_second or augment(matched_first_by_second[second_segment], visited_second_segments):
                matched_first_by_second[second_segment] = first_segment
                return True
        return False

    for first_segment in candidate_matches:
        augment(first_segment, set())
    return sorted(((first_segment, second_segment) for second_segment, first_segment in matched_first_by_second.items()), key=lambda pair: (pair[0].chrom, pair[0].start))


def report(first_segments, second_segments, label, details):
    print(f'\n{label}')
    print(f'{"Metric":<16} {"First":>10} {"Second":>10}')
    for kind in ('REF', 'LOSS', 'GAIN'):
        for passed in (True, False):
            metric = f'{kind} {"PASS" if passed else "filtered"}'
            first_count = sum(segment.kind == kind and segment.passed == passed for segment in first_segments)
            second_count = sum(segment.kind == kind and segment.passed == passed for segment in second_segments)

            print(f'{metric:<16} {first_count:>10} {second_count:>10}')
    first_segments, second_segments = [segment for segment in first_segments if segment.passed], [segment for segment in second_segments if segment.passed]
    edges = list(intersections(first_segments, second_segments))
    jointly_called_bp = sum(overlap_bp for _, _, overlap_bp in edges)
    equal_copy_number_bp = sum(overlap_bp for first_segment, second_segment, overlap_bp in edges if first_segment.cn == second_segment.cn)
    joint_variant_bp = sum(overlap_bp for first_segment, second_segment, overlap_bp in edges if first_segment.kind != 'REF' or second_segment.kind != 'REF')
    equal_variant_copy_number_bp = sum(overlap_bp for first_segment, second_segment, overlap_bp in edges if first_segment.cn == second_segment.cn and (first_segment.kind != 'REF' or second_segment.kind != 'REF'))
    print('\nBase-level PASS profile (only jointly called bases in concordance denominator)')
    print(f'First called bp: {sum(segment.length for segment in first_segments)}\nSecond called bp: {sum(segment.length for segment in second_segments)}')
    print(f'Jointly called bp: {jointly_called_bp}\nFirst only called bp: {sum(segment.length for segment in first_segments) - jointly_called_bp}\nSecond only called bp: {sum(segment.length for segment in second_segments) - jointly_called_bp}')
    print(f'Equal CN bp: {equal_copy_number_bp} ({percent(equal_copy_number_bp, jointly_called_bp)})\nDifferent CN bp: {jointly_called_bp - equal_copy_number_bp}')
    print(f'Jointly called bp variant in either: {joint_variant_bp}\nEqual CN at those bp: {equal_variant_copy_number_bp} ({percent(equal_variant_copy_number_bp, joint_variant_bp)})')
    for kind in ('LOSS', 'GAIN'):
        first_variant_segments, second_variant_segments = [segment for segment in first_segments if segment.kind == kind], [segment for segment in second_segments if segment.kind == kind]
        first_variant_bp, second_variant_bp = sum(segment.length for segment in first_variant_segments), sum(segment.length for segment in second_variant_segments)
        shared_variant_bp = sum(overlap_bp for first_segment, second_segment, overlap_bp in edges if first_segment.kind == second_segment.kind == kind)
        print(f'{kind} bp: {first_variant_bp} / {second_variant_bp}; shared: {shared_variant_bp}; Jaccard: {percent(shared_variant_bp, first_variant_bp+second_variant_bp-shared_variant_bp)}')
    first_segments, second_segments = [segment for segment in first_segments if segment.kind != 'REF'], [segment for segment in second_segments if segment.kind != 'REF']
    edges = list(intersections(first_segments, second_segments))
    print('\nPASS event matching (maximum one-to-one; same direction)')
    print(f'{"Threshold":<10} {"Require same CN":<16} {"Matched":>8} {"First unmatched":>16} {"Second unmatched":>17} {"First matched %":>16} {"Second matched %":>17}')
    for threshold in (.5, .8, .9, 1.):
        for require_same_copy_number in (False, True):
            pairs = matching(edges, threshold, require_same_copy_number)
            matched_count = len(pairs)
            print(
                f'{threshold:<10.0%} {str(require_same_copy_number):<16} {matched_count:>8} '
                f'{len(first_segments)-matched_count:>16} {len(second_segments)-matched_count:>17} '
                f'{percent(matched_count, len(first_segments)):>16} {percent(matched_count, len(second_segments)):>17}'
            )
            if threshold == .5 and not require_same_copy_number:
                for first_segment,second_segment in pairs:
                    overlap_bp = min(first_segment.end,second_segment.end)-max(first_segment.start,second_segment.start)
                    details.append((label,'matched',first_segment.id,second_segment.id,first_segment.cn,second_segment.cn,overlap_bp, f'{overlap_bp/first_segment.length:.6f}',f'{overlap_bp/second_segment.length:.6f}',second_segment.start-first_segment.start,second_segment.end-first_segment.end))
                for segment in first_segments:
                    if segment not in {first_segment for first_segment,second_segment in pairs}:
                        details.append((label,'first_only',segment.id,'',segment.cn,'','','','','',''))
                for segment in second_segments:
                    if segment not in {second_segment for first_segment,second_segment in pairs}:
                        details.append((label,'second_only','',segment.id,'',segment.cn,'','','','',''))
    print('\nBreakdown at 50% reciprocal overlap:')
    pairs = matching(edges, .5, False)

    for kind in ('LOSS', 'GAIN'):
        matched_segments = [(first_segment, second_segment) for first_segment, second_segment in pairs if first_segment.kind == kind]
        equal_copy_number = sum(first_segment.cn == second_segment.cn for first_segment, second_segment in matched_segments)
        print(f'  {kind}: {len(matched_segments)} matched; {equal_copy_number} with equal CN')
    return


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('first', type=Path, help='Canvas output directory or VCF.gz')
    parser.add_argument('second', type=Path, help='Canvas output directory or VCF.gz')
    parser.add_argument('--details', type=Path, help='Write 50%% same-direction matches and unmatched events to TSV')
    args = parser.parse_args()
    try:
        first_records, first_segments, first_contigs = read_vcf(args.first)
        second_records, second_segments, second_contigs = read_vcf(args.second)
        for chrom in {segment.chrom for segment in first_segments+second_segments}:
            if first_contigs.get(chrom) != second_contigs.get(chrom):
                raise ValueError(f'Contig length mismatch: {chrom}')
        print(f'First: {args.first}\nSecond: {args.second}')
        print(f'\nExact VCF data records (header excluded): {sum(first_records.values())} / {sum(second_records.values())}; identical: {sum((first_records & second_records).values())}')
        print(f'Exact data equality: {first_records == second_records}')
        details = []
        autosomes = {f'chr{chromosome_number}' for chromosome_number in range(1,23)}
        for label, chromosomes in [('Autosomes',autosomes),('Sex chromosomes',{'chrX','chrY'})]:
            report([segment for segment in first_segments if segment.chrom in chromosomes], [segment for segment in second_segments if segment.chrom in chromosomes], label, details)
        if args.details:
            with args.details.open('w', newline='') as handle:
                writer = csv.writer(handle, delimiter='\t', lineterminator='\n')
                writer.writerow(('scope','status','first_id','second_id','first_cn','second_cn','overlap_bp','first_fraction','second_fraction','start_delta_bp','end_delta_bp'))
                writer.writerows(details)
        return 0 if first_records == second_records else 1
    except (OSError, ValueError, KeyError) as exc:
        print(f'Error: {exc}', file=sys.stderr)
        return 2


if __name__ == '__main__':
    sys.exit(main())
