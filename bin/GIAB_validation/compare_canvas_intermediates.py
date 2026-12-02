#!/usr/bin/env python3
"""Compare Canvas intermediate intervals and allele-count outputs."""

import argparse
import gzip
import hashlib
import math
import sys
from collections import defaultdict
from pathlib import Path
from statistics import median


INTERVAL_FILES = (
    ('Raw bins', 'TempCNV/HG002_0.binned', 5),
    ('Cleaned bins', 'TempCNV_HG002/HG002.cleaned', 4),
    ('Partitioned bins', 'TempCNV_HG002/HG002.partitioned', 5),
    ('Partition bedGraph', 'TempCNV_HG002/partition.bedgraph.gz', 4),
)
OTHER_FILES = (
    ('SNV allele counts', 'TempCNV_HG002/VFResultsHG002.txt.gz', True),
    ('BAF', 'TempCNV_HG002/VFResultsHG002.txt.gz.baf', False),
    ('B-allele bedGraph', 'TempCNV_HG002/ballele.bedgraph.gz', True),
    ('Local SD', 'TempCNV_HG002/LocalSdMetric.txt', False),
)


def content_digest(path, compressed):
    digest = hashlib.sha256()
    opener = gzip.open if compressed else open
    with opener(path, 'rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.digest()


def read_intervals(path, columns):
    intervals = defaultdict(dict)
    with gzip.open(path, 'rt') as handle:
        for line_number, line in enumerate(handle, 1):
            fields = line.split()
            if not fields or line.startswith(('#', 'track ', 'browser ')):
                continue
            if len(fields) != columns:
                raise ValueError(f'{path}:{line_number}: expected {columns} columns')
            chrom = fields[0]
            start, end = map(int, fields[1:3])
            coverage = float(fields[3])
            if start < 0 or end <= start or not math.isfinite(coverage):
                raise ValueError(f'{path}:{line_number}: invalid interval or coverage')
            if (start, end) in intervals[chrom]:
                raise ValueError(f'{path}:{line_number}: duplicate interval')
            intervals[chrom][start, end] = (coverage, *fields[4:])
    if not intervals:
        raise ValueError(f'{path}: no intervals')
    return intervals


def compare_intervals(first_path, second_path, columns):
    first = read_intervals(first_path, columns)
    second = read_intervals(second_path, columns)
    print(f'{"Chromosome":<16} {"First":>10} {"Second":>10} {"Same bounds":>12} {"Same values":>12} '
          f'{"Median bp 1":>12} {"Median bp 2":>12} {"Mean abs diff":>14}')
    total_first = total_second = total_shared = total_equal = 0
    total_difference = 0.0
    first_lengths, second_lengths = [], []
    for chrom in sorted(first.keys() | second.keys()):
        first_bins, second_bins = first.get(chrom, {}), second.get(chrom, {})
        shared = first_bins.keys() & second_bins.keys()
        equal = sum(first_bins[key] == second_bins[key] for key in shared)
        difference = math.fsum(abs(first_bins[key][0] - second_bins[key][0]) for key in shared)
        lengths_first = [end - start for start, end in first_bins]
        lengths_second = [end - start for start, end in second_bins]
        print_row(chrom, len(first_bins), len(second_bins), len(shared), equal, lengths_first, lengths_second, difference)
        total_first += len(first_bins)
        total_second += len(second_bins)
        total_shared += len(shared)
        total_equal += equal
        total_difference += difference
        first_lengths.extend(lengths_first)
        second_lengths.extend(lengths_second)
    print_row('TOTAL', total_first, total_second, total_shared, total_equal, first_lengths, second_lengths, total_difference)
    print(f'First-only boundaries: {total_first - total_shared:,}; second-only boundaries: {total_second - total_shared:,}')
    identical = content_digest(first_path, True) == content_digest(second_path, True)
    print(f'Decompressed content identical: {"YES" if identical else "NO"}')
    return identical


def print_row(chrom, first_count, second_count, shared_count, equal_count, first_lengths, second_lengths, difference):
    first_median = f'{median(first_lengths):.1f}' if first_lengths else 'NA'
    second_median = f'{median(second_lengths):.1f}' if second_lengths else 'NA'
    mean_difference = f'{difference / shared_count:.6f}' if shared_count else 'NA'
    print(f'{chrom:<16} {first_count:>10} {second_count:>10} {shared_count:>12} {equal_count:>12} '
          f'{first_median:>12} {second_median:>12} {mean_difference:>14}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('first', type=Path, help='First Canvas output directory')
    parser.add_argument('second', type=Path, help='Second Canvas output directory')
    args = parser.parse_args()
    try:
        for directory in (args.first, args.second):
            for _, relative_path, _ in (*INTERVAL_FILES, *OTHER_FILES):
                path = directory / relative_path
                if not path.is_file() or path.stat().st_size == 0:
                    raise ValueError(f'Missing or empty input: {path}')
        print(f'First:  {args.first}\nSecond: {args.second}')
        print('Same values = all fields after coordinates equal (coverage compared numerically).')
        print('Mean abs diff = absolute column-4 difference over exactly matching boundaries only.')
        print('Column 5 is compared literally; no biological interpretation is assumed.')
        identical = True
        for label, relative_path, columns in INTERVAL_FILES:
            print(f'\n{label}\n')
            if not compare_intervals(args.first / relative_path, args.second / relative_path, columns):
                identical = False
        print('\nAllele counts and supplementary metrics (uncompressed content where applicable)\n')
        for label, relative_path, compressed in OTHER_FILES:
            equal = content_digest(args.first / relative_path, compressed) == content_digest(args.second / relative_path, compressed)
            print(f'{label:<25} {"IDENTICAL" if equal else "DIFFERENT"}')
            if not equal:
                identical = False
        for directory in (args.first, args.second):
            print(f'Local SD ({directory}): {(directory / OTHER_FILES[-1][1]).read_text().strip()}')
        return 0 if identical else 1
    except (OSError, EOFError, ValueError) as error:
        print(f'ERROR: {error}', file=sys.stderr)
        return 2


if __name__ == '__main__':
    sys.exit(main())
