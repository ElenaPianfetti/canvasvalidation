#!/usr/bin/env python3
"""Compare Canvas intermediate intervals and allele-count outputs."""

import argparse
import gzip
import hashlib
import math
import re
import sys
from collections import defaultdict
from pathlib import Path
from statistics import median


INTERVAL_FILES = (
    ('Raw bins', 'TempCNV/HG002_0.binned', 5),
    ('Cleaned bins', 'TempCNV_HG002/HG002.cleaned', 4),
    ('Partitioned bins', 'TempCNV_HG002/HG002.partitioned', 5),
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


def chromosome_key(chrom):
    canonical = chrom.removeprefix('chr')
    if re.fullmatch(r'[0-9]+', canonical):
        return (0, int(canonical), chrom)
    if canonical in ('X', 'Y', 'M', 'MT'):
        return (1, ('X', 'Y', 'M', 'MT').index(canonical), chrom)
    return (2, 0, chrom)


def sorted_intervals(bins):
    intervals = sorted(bins)
    previous_end = 0
    for start, end in intervals:
        if start < previous_end:
            raise ValueError(f'Overlapping intervals within one input at {start}-{end}')
        previous_end = end
    return intervals


def overlap_statistics(first_bins, second_bins):
    first_intervals = sorted_intervals(first_bins)
    second_intervals = sorted_intervals(second_bins)
    first_bp = sum(end - start for start, end in first_intervals)
    second_bp = sum(end - start for start, end in second_intervals)
    shared_bp = equal_bp = 0
    weighted_difference = 0.0
    first_index = second_index = 0
    while first_index < len(first_intervals) and second_index < len(second_intervals):
        first_start, first_end = first_intervals[first_index]
        second_start, second_end = second_intervals[second_index]
        overlap_bp = min(first_end, second_end) - max(first_start, second_start)
        if overlap_bp > 0:
            first_value = first_bins[first_start, first_end][0]
            second_value = second_bins[second_start, second_end][0]
            difference = abs(first_value - second_value)
            shared_bp += overlap_bp
            weighted_difference += difference * overlap_bp
            if difference == 0:
                equal_bp += overlap_bp
        if first_end <= second_end:
            first_index += 1
        if second_end <= first_end:
            second_index += 1
    return first_bp, second_bp, shared_bp, equal_bp, weighted_difference


def print_overlap_row(chrom, first_bp, second_bp, shared_bp, equal_bp, weighted_difference):
    mean_difference = f'{weighted_difference / shared_bp:.6f}' if shared_bp else 'NA'
    print(f'{chrom:<16} {first_bp:>14,} {second_bp:>14,} {shared_bp:>14,} {equal_bp:>14,} {mean_difference:>14}')


def reconstruct_segments(bins_by_chromosome):
    """Collapse successive bins with the same segment ID, retaining internal gaps."""
    segments = defaultdict(dict)
    for chrom, bins in bins_by_chromosome.items():
        previous_id = None
        seen = set()
        counts = []
        for start, end in sorted_intervals(bins):
            coverage, segment_id = bins[start, end]
            if segment_id != previous_id:
                if counts:
                    segments[chrom][segment_start, segment_end] = (median(counts),)
                if segment_id in seen:
                    raise ValueError(f'{chrom}: non-contiguous segment ID {segment_id}')
                seen.add(segment_id)
                previous_id = segment_id
                segment_start = start
                counts = []
            segment_end = end
            counts.append(coverage)
        if counts:
            segments[chrom][segment_start, segment_end] = (median(counts),)
    return segments


def compare_intervals(first_path, second_path, columns):
    first = read_intervals(first_path, columns)
    second = read_intervals(second_path, columns)
    compare_interval_maps(first, second)
    identical = content_digest(first_path, True) == content_digest(second_path, True)
    print(f'Decompressed content identical: {"YES" if identical else "NO"}')
    if columns == 5 and first_path.name == 'HG002.partitioned':
        print('\nReconstructed partition segments (HG002.partitioned)\n')
        print('Values = median column-4 bin coverage per segment, without caller normalization.')
        print('Segment IDs are used only for grouping; spans include internal gaps.')
        first_segments = reconstruct_segments(first)
        second_segments = reconstruct_segments(second)
        compare_interval_maps(first_segments, second_segments)
        print(f'Reconstructed intervals and median values identical: {"YES" if first_segments == second_segments else "NO"}')
    return identical


def compare_interval_maps(first, second):
    print(f'{"Chromosome":<16} {"First":>10} {"Second":>10} {"Same bounds":>12} {"Same values":>12} '
          f'{"Median bp 1":>12} {"Median bp 2":>12} {"Mean abs diff":>14}')
    total_first = total_second = total_shared = total_equal = 0
    total_difference = 0.0
    first_lengths, second_lengths = [], []
    chromosomes = sorted(first.keys() | second.keys(), key=chromosome_key)
    for chrom in chromosomes:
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
    print('\nOverlap-based value comparison (jointly covered interval spans)')
    print(f'{"Chromosome":<16} {"First bp":>14} {"Second bp":>14} {"Shared bp":>14} {"Equal value bp":>14} {"Weighted MAE":>14}')
    total_first_bp = total_second_bp = total_shared_bp = total_equal_bp = 0
    total_weighted_difference = 0.0
    for chrom in chromosomes:
        first_bp, second_bp, shared_bp, equal_bp, weighted_difference = overlap_statistics(first.get(chrom, {}), second.get(chrom, {}))
        print_overlap_row(chrom, first_bp, second_bp, shared_bp, equal_bp, weighted_difference)
        total_first_bp += first_bp
        total_second_bp += second_bp
        total_shared_bp += shared_bp
        total_equal_bp += equal_bp
        total_weighted_difference += weighted_difference
    print_overlap_row('TOTAL', total_first_bp, total_second_bp, total_shared_bp, total_equal_bp, total_weighted_difference)
    print(f'First-only covered bp: {total_first_bp - total_shared_bp:,}; second-only covered bp: {total_second_bp - total_shared_bp:,}')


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
        print('Column 5 is compared literally; annotation identifier changes do not establish changed segmentation.')
        print('Weighted MAE = sum of absolute column-4 differences times overlap length, divided by jointly covered bases.')
        print('Column-4 values are treated as constant within each interval; raw bin counts are not converted to read density.')
        print('Raw bin value differences across unequal lengths are descriptive, not coverage-density estimates.')
        print('Segment boundaries and median bin coverage are reconstructed from HG002.partitioned, not partition.bedgraph.gz.')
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
