#!/usr/bin/env python3
"""Generate read-only diagnostics for the 1000 Genomes crossed-mask experiment."""

import argparse
import csv
import gzip
import hashlib
import math
import re
import statistics
from collections import defaultdict
from pathlib import Path

from create_hybrid_kmer import PRIMARY_CONTIGS

ROOT = Path(__file__).resolve().parents[2]
EXPERIMENTS = ('combined_corrections', '1000genomes',
               '1000genomes_illumina_kmer', 'illumina_1000genomes_kmer')
DEPTHS = ('10x', '30x')
AUTOSOMES = tuple(f'chr{i}' for i in range(1, 23))
STAGES = {'raw': 'TempCNV/HG002_0.binned',
          'cleaned': 'TempCNV_HG002/HG002.cleaned',
          'partitioned': 'TempCNV_HG002/HG002.partitioned'}


def fasta_stats(path):
    records = {}
    name = None
    with path.open('rb') as handle:
        for line in handle:
            if line.startswith(b'>'):
                if name is not None:
                    records[name] = (length, uppercase, digest.hexdigest())
                name = line[1:].split()[0].decode()
                if name in records:
                    raise ValueError(f'Duplicate contig {name}: {path}')
                length = uppercase = 0
                digest = hashlib.sha256()
            elif line.strip():
                if name is None:
                    raise ValueError(f'Sequence before header: {path}')
                seq = line.strip()
                digest.update(seq)
                length += len(seq)
                uppercase += sum(seq.count(base) for base in (b'A', b'C', b'G', b'T'))
    if name is not None:
        records[name] = (length, uppercase, digest.hexdigest())
    if not records:
        raise ValueError(f'Empty FASTA: {path}')
    return records


def mask_report(root, handle):
    writer = csv.writer(handle, delimiter='\t', lineterminator='\n')
    writer.writerow(['contig', 'expected_source', 'illumina_length', '1000genomes_length',
                     'hybrid_length', 'illumina_upper_acgt', '1000genomes_upper_acgt',
                     'hybrid_upper_acgt', 'illumina_sha256', '1000genomes_sha256',
                     'hybrid_sha256', 'status'])
    illumina = fasta_stats(root / 'results/kmer_creation/1.40/illumina_GRCh38/kmer.fa')
    genomes = fasta_stats(root / 'results/kmer_creation/1.40/1000genomes_GRCh38/kmer.fa')
    hybrid = fasta_stats(root / 'GIAB/canvas/resources/hybrid_kmers/1000genomes_illumina_kmer/kmer.fa')
    valid = list(hybrid) == list(genomes) and PRIMARY_CONTIGS <= illumina.keys() and PRIMARY_CONTIGS <= genomes.keys()
    print(f'Illumina contigs: {len(illumina)}; 1000G: {len(genomes)}; hybrid: {len(hybrid)}; order matches: {list(hybrid) == list(genomes)}')
    for chrom in dict.fromkeys([*genomes, *hybrid, *sorted(PRIMARY_CONTIGS)]):
        i, g, h = (d.get(chrom, ('', '', '')) for d in (illumina, genomes, hybrid))
        donor = chrom in PRIMARY_CONTIGS
        ok = chrom in genomes and chrom in hybrid and h == (i if donor else g)
        valid &= ok
        writer.writerow([chrom, 'illumina' if donor else '1000genomes',
                         i[0], g[0], h[0], i[1], g[1], h[1], i[2], g[2], h[2],
                         'OK' if ok else 'MISMATCH'])
    return valid


def log_report(root, handle):
    pattern = re.compile(r'kmer\.fa|marked\.bam|filter13|genome\.fa')
    for experiment in EXPERIMENTS:
        for depth in DEPTHS:
            directory = root / 'GIAB/canvas' / experiment / depth / 'Logging'
            handle.write(f'========== {experiment} {depth} ==========\n')
            logs = sorted(directory.glob('*.stdout'))
            if not logs:
                raise ValueError(f'No stdout logs: {directory}')
            for path in logs:
                with path.open() as source:
                    for line in source:
                        if pattern.search(line):
                            handle.write(f'{path.relative_to(root)}:{line.rstrip()}\n')


def coverage_report(root, handle):
    writer = csv.writer(handle, delimiter='\t', lineterminator='\n')
    writer.writerow(['depth', 'stage', 'configuration', 'chromosome', 'bins',
                     'median_length', 'median_cov', 'mean_cov', 'zero_pct', 'cv'])
    for depth in DEPTHS:
        for stage, filename in STAGES.items():
            for experiment in EXPERIMENTS:
                path = root / 'GIAB/canvas' / experiment / depth / filename
                data = defaultdict(list)
                with gzip.open(path, 'rt') as source:
                    for number, line in enumerate(source, 1):
                        fields = line.split()
                        if not fields:
                            continue
                        if len(fields) < 4:
                            raise ValueError(f'Malformed row: {path}:{number}')
                        length = int(fields[2]) - int(fields[1])
                        count = float(fields[3])
                        if length <= 0 or not math.isfinite(count):
                            raise ValueError(f'Invalid bin: {path}:{number}')
                        data[fields[0]].append((length, count))
                if not set(AUTOSOMES) <= data.keys():
                    raise ValueError(f'Missing autosomes: {path}')
                groups = {'AUTOSOMES': [row for chrom in AUTOSOMES for row in data[chrom]], **data}
                for chrom, rows in groups.items():
                    lengths, counts = zip(*rows)
                    mean = statistics.mean(counts)
                    cv = statistics.pstdev(counts) / mean if mean else 0
                    zeros = 100 * sum(c == 0 for c in counts) / len(counts)
                    writer.writerow([depth, stage, experiment, chrom, len(rows),
                                     f'{statistics.median(lengths):.1f}',
                                     f'{statistics.median(counts):.4f}', f'{mean:.4f}',
                                     f'{zeros:.4f}', f'{cv:.4f}'])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    args = parser.parse_args()
    root = args.root.resolve()
    output = root / 'results/GIAB_validation/canvas/C_alignment_and_kmer_effects/1000genomes_hybrid_diagnostic'
    output.mkdir(parents=True, exist_ok=True)
    reports = [('runtime_inputs.txt', log_report), ('hybrid_mask.tsv', mask_report),
               ('coverage.tsv', coverage_report)]
    valid = True
    for name, function in reports:
        path = output / name
        partial = path.with_suffix(path.suffix + '.part')
        try:
            with partial.open('w', newline='') as handle:
                result = function(root, handle)
            partial.replace(path)
            valid &= result is not False
            print(path.relative_to(root))
        finally:
            partial.unlink(missing_ok=True)
    return 0 if valid else 2


if __name__ == '__main__':
    raise SystemExit(main())
