#!/usr/bin/env python3
"""Summarise the eight HG002 samtools alignment reports."""

import argparse
import csv
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RESULTS = ROOT / 'results/GIAB_validation'
REPORTS = RESULTS / 'alignment_stats'
OUTPUT = RESULTS / 'HG002_alignment_stats.tsv'
BUILDS = ('hg38', 'hg38_full', 'hg38_hs38d1', 'hg38_kmer')
AUTOSOMES = {f'chr{i}' for i in range(1, 23)}


def summarise(depth, build):
    sample = f'HG002_{depth}_{build}'
    prefix = REPORTS / sample
    stats = {}
    with open(f'{prefix}_stats.txt') as handle:
        for line in handle:
            if line.startswith('SN\t'):
                _, key, value, *_ = line.rstrip('\n').split('\t')
                stats[key.rstrip(':')] = value

    with open(f'{prefix}_idxstats.txt') as handle:
        contigs = {name: int(length) for name, length, _, _ in csv.reader(handle, delimiter='\t') if name != '*'}

    with open(f'{prefix}_coverage.tsv') as handle:
        coverage = {row['#rname']: row for row in csv.DictReader(handle, delimiter='\t') if row['#rname'] in AUTOSOMES}
    if set(coverage) != AUTOSOMES or not AUTOSOMES <= contigs.keys():
        raise ValueError(f'{sample}: missing autosomes')

    length = sum(contigs[chrom] for chrom in AUTOSOMES)
    covered = 0
    weighted_depth = 0.0
    for chrom in sorted(AUTOSOMES):
        row = coverage[chrom]
        if int(row['startpos']) != 1 or int(row['endpos']) != contigs[chrom]:
            raise ValueError(f'{sample}: incomplete coverage interval for {chrom}')
        covered += int(row['covbases'])
        weighted_depth += float(row['meandepth']) * contigs[chrom]

    reads = int(stats['raw total sequences'])
    result = {'sample': sample, 'nominal_depth': depth, 'build': build, 'reference_contigs': len(contigs), 'primary_reads': reads}
    for key, label in [('reads mapped', 'mapped'), ('reads properly paired', 'properly_paired'),
                       ('reads duplicated', 'duplicate'), ('reads MQ0', 'mapq0')]:
        count = int(stats[key])
        result[f'{label}_reads'] = count
        result[f'{label}_pct'] = f'{100 * count / reads:.3f}'
    result.update({
        'coordinate_sorted': stats['is sorted'],
        'mean_read_length': stats['average length'],
        'mean_base_quality': stats['average quality'],
        'mean_insert_size': stats['insert size average'],
        'autosomal_mean_depth': f'{weighted_depth / length:.3f}',
        'autosomal_breadth_pct': f'{100 * covered / length:.3f}',
    })
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.parse_args()
    try:
        rows = [summarise(depth, build) for depth in ('10x', '30x') for build in BUILDS]
        temporary = OUTPUT.with_suffix('.tsv.tmp')
        try:
            with temporary.open('w') as handle:
                writer = csv.DictWriter(handle, fieldnames=list(rows[0]), delimiter='\t', lineterminator='\n')
                writer.writeheader()
                writer.writerows(rows)
            temporary.replace(OUTPUT)
        finally:
            temporary.unlink(missing_ok=True)
    except (OSError, ValueError, KeyError, ZeroDivisionError) as error:
        parser.exit(2, f'ERROR: {error}\n')
    print(f'Alignment summary saved in {OUTPUT.relative_to(ROOT)}')


if __name__ == '__main__':
    main()
