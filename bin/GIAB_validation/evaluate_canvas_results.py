#!/usr/bin/env python3
"""Evaluate Canvas autosomal deletion recall against the prepared HG002 benchmark."""

import argparse
import sys
import csv
from pathlib import Path

from compare_canvas_results import Segment, read_vcf, intersections, matching, percent
from prepare_hg002_cnv_benchmark import read_benchmark_regions, fully_contained

ROOT = Path(__file__).resolve().parents[2]
BENCHMARK_DIR = ROOT / 'GIAB/benchmark/v5.0q'
AUTOSOMES = {f'chr{number}' for number in range(1, 23)}


def read_truth(path, regions, contigs):
    segments = []
    with path.open() as handle:
        for line in handle:
            if not line.strip() or line.startswith('#'):
                continue
            chrom, start, end, copy_number = line.split()
            start, end, copy_number = int(start), int(end), int(copy_number)
            if chrom not in AUTOSOMES or not 0 <= start < end <= contigs[chrom] or copy_number not in (0, 1):
                raise ValueError(f'Invalid truth deletion: {line.strip()}')
            if not fully_contained(chrom, start, end, regions):
                raise ValueError(f'Truth deletion outside benchmark regions: {line.strip()}')
            segments.append(Segment(chrom, start, end, 'LOSS', copy_number, True, f'{chrom}:{start}-{end}'))
    segments.sort(key=lambda segment: (segment.chrom, segment.start, segment.end))
    for previous, current in zip(segments, segments[1:]):
        if previous.chrom == current.chrom and previous.end > current.start:
            raise ValueError(f'Overlapping truth deletions: {previous.id}, {current.id}')
    if not segments:
        raise ValueError('Empty benchmark')
    return segments


def evaluate(truth_segments, canvas_segments, minimum_size, details):
    # Size thresholds apply to truth only: a shorter Canvas call may still match.
    eligible_truth = [segment for segment in truth_segments if segment.length >= minimum_size]
    passing_segments = [segment for segment in canvas_segments if segment.passed]
    passing_losses = [segment for segment in passing_segments if segment.kind == 'LOSS']
    edges = list(intersections(eligible_truth, passing_losses))
    print(f'\nTruth deletions >= {minimum_size:,} bp: {len(eligible_truth)}')
    print(f'{"Overlap":<10} {"Same CN":<10} {"Matched":>10} {"Missed":>10} {"Recall":>12}')
    for threshold in (0.5, 0.8, 0.9):
        for require_same_copy_number in (False, True):
            pairs = matching(edges, threshold, require_same_copy_number)
            matched_count = len(pairs)
            print(f'{threshold:<10.0%} {str(require_same_copy_number):<10} {matched_count:>10} '
                  f'{len(eligible_truth) - matched_count:>10} {percent(matched_count, len(eligible_truth)):>12}')
            if threshold == 0.5 and not require_same_copy_number:
                matched_by_truth = dict(pairs)
                for truth in eligible_truth:
                    call = matched_by_truth.get(truth)
                    overlap_bp = min(truth.end, call.end) - max(truth.start, call.start) if call else 0
                    details.append((minimum_size, truth.chrom, truth.start, truth.end, truth.cn,
                                    call.id if call else '', call.cn if call else '', overlap_bp,
                                    percent(overlap_bp, truth.length), percent(overlap_bp, call.length) if call else 'NA',
                                    'same_CN' if call and call.cn == truth.cn else 'different_CN' if call else 'unmatched'))
    profile_edges = list(intersections(eligible_truth, passing_segments))
    truth_bp = sum(segment.length for segment in eligible_truth)
    called_bp = sum(overlap_bp for _, _, overlap_bp in profile_edges)
    loss_bp = sum(overlap_bp for _, call, overlap_bp in profile_edges if call.kind == 'LOSS')
    equal_cn_bp = sum(overlap_bp for truth, call, overlap_bp in profile_edges if truth.cn == call.cn)
    print(f'\n{"Truth base-level metric":<34} {"Bases":>14} {"% of truth":>12}')
    for label, count in [('Truth deletion bases', truth_bp), ('PASS loss bases', loss_bp),
                         ('PASS equal CN bases', equal_cn_bp), ('PASS different CN bases', called_bp - equal_cn_bp),
                         ('No PASS call bases', truth_bp - called_bp)]:
        print(f'{label:<34} {count:>14,} {percent(count, truth_bp):>12}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('canvas', type=Path, help='Canvas output directory or CNV.vcf.gz')
    parser.add_argument('--truth', type=Path, default=BENCHMARK_DIR / 'HG002_GRCh38_v5.0q_deletions.bed')
    parser.add_argument('--regions', type=Path, default=BENCHMARK_DIR / 'HG002_GRCh38_v5.0q_stvar.benchmark.bed')
    parser.add_argument('--details', type=Path, help='Write 50%% reciprocal-overlap matches and missed truth events')
    args = parser.parse_args()
    regions = read_benchmark_regions(args.regions)
    _, canvas_segments, contigs = read_vcf(args.canvas)
    truth_segments = read_truth(args.truth, regions, contigs)
    canvas_segments = [segment for segment in canvas_segments if segment.chrom in AUTOSOMES]
    passing_losses = [segment for segment in canvas_segments if segment.passed and segment.kind == 'LOSS']
    contained_losses = [segment for segment in passing_losses if fully_contained(segment.chrom, segment.start, segment.end, regions)]
    print(f'Canvas: {args.canvas}\nTruth: {args.truth}\nRegions: {args.regions}')
    print(f'Autosomal PASS losses: {len(passing_losses)}')
    print(f'PASS losses fully contained in benchmark regions: {len(contained_losses)}')
    print('Recall only: unmatched Canvas calls are not classified as false positives.')
    details = []
    for minimum_size in (1000, 10000, 100000):
        evaluate(truth_segments, canvas_segments, minimum_size, details)
    if args.details:
        with args.details.open('w', newline='') as handle:
            writer = csv.writer(handle, delimiter='\t', lineterminator='\n')
            writer.writerow(('minimum_truth_size', 'chrom', 'start', 'end', 'truth_cn', 'canvas_id', 'canvas_cn',
                             'overlap_bp', 'truth_overlap', 'canvas_overlap', 'status'))
            writer.writerows(details)


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, EOFError) as error:
        print(f'ERROR: {error}', file=sys.stderr)
        sys.exit(2)
