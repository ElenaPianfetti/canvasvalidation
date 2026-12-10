#!/usr/bin/env python3
"""Generate Canvas male and female reference ploidy VCFs."""

import csv
import platform
import sys
from pathlib import Path


HEADER = """##fileformat=VCFv4.1
##INFO=<ID=END,Number=1,Type=Integer,Description="End position of the variant described in this record">
##FORMAT=<ID=CN,Number=1,Type=Integer,Description="Copy number genotype for imprecise events">
#CHROM\\tPOS\\tID\\tREF\\tALT\\tQUAL\\tFILTER\\tINFO\\tFORMAT\\tSAMPLE
"""


def read_fai(path):
    """Read contig names and lengths from a FASTA index."""
    contig_lengths = {}

    with path.open() as handle:
        for line in handle:
            fields = line.rstrip("\\n").split("\\t")

            if (
                len(fields) < 2
                or not fields[0]
                or fields[0] in contig_lengths
                or not fields[1].isdigit()
            ):
                raise ValueError(
                    f"Invalid or duplicate FASTA index entry in {path}: {line.strip()}"
                )

            contig_lengths[fields[0]] = int(fields[1])

    return contig_lengths


def find_chromosome(contig_lengths, chromosome):
    """Identify a chromosome with or without the chr prefix."""
    for name in (chromosome, f"chr{chromosome}"):
        if name in contig_lengths:
            return name

    raise ValueError(f"Chromosome {chromosome} not found in FASTA index")


def read_par(path, chromosome):
    """Read and sort PAR intervals for the requested chromosome."""
    intervals = []

    with path.open() as handle:
        reader = csv.DictReader(handle, delimiter="\\t")

        if not {"Chromosome", "Start", "Stop"}.issubset(reader.fieldnames or []):
            raise ValueError(f"Missing PAR columns in {path}")

        for row in reader:
            if any(row[field] is None for field in ("Chromosome", "Start", "Stop")):
                raise ValueError(f"Incomplete PAR row in {path}: {row}")

            if row["Chromosome"].removeprefix("chr") == chromosome:
                intervals.append(
                    (int(row["Start"]), int(row["Stop"]))
                )

    return sorted(intervals)


def non_par_intervals(par_intervals, chromosome_length):
    """Generate complementary intervals using historical Canvas coordinates."""
    previous_end = 0

    for start, end in par_intervals:
        if not previous_end < start < end <= chromosome_length:
            raise ValueError(f"Invalid PAR interval: {start}-{end}")

        yield previous_end, start
        previous_end = end

    if previous_end < chromosome_length:
        yield previous_end, chromosome_length


def write_vcf(path, records):
    """Write a Canvas-specific reference ploidy VCF."""
    with path.open("w") as handle:
        handle.write(HEADER)

        for chromosome, start, end, cn in records:
            handle.write(
                f"{chromosome}\\t{start}\\t.\\tN\\t<CNV>\\t.\\tPASS\\tEND={end}\\tCN\\t{cn}\\n"
            )


def main():
    fai_path = Path("genome.fa.fai")
    par_path = Path("par.tsv")

    for path in (fai_path, par_path):
        if not path.is_file() or not path.stat().st_size:
            raise ValueError(f"Missing or empty input file: {path}")

    contig_lengths = read_fai(fai_path)

    chr_x = find_chromosome(contig_lengths, "X")
    chr_y = find_chromosome(contig_lengths, "Y")

    if min(contig_lengths[chr_x], contig_lengths[chr_y]) <= 0:
        raise ValueError("Chromosome X and Y lengths must be positive")

    par_x = read_par(par_path, "X")

    if not par_x:
        raise ValueError("No chromosome X PAR intervals found")

    # Preserve the original Canvas template coordinate convention.
    # Do not convert POS 0 or adjust PAR boundaries.
    male_records = [
        (chr_x, start, end, 1)
        for start, end in non_par_intervals(
            par_x, contig_lengths[chr_x]
        )
    ]

    male_records.append(
        (chr_y, 0, contig_lengths[chr_y], 1)
    )

    female_records = [
        (chr_y, 0, contig_lengths[chr_y], 0)
    ]

    write_vcf(Path("ploidy_male.vcf"), male_records)
    write_vcf(Path("ploidy_female.vcf"), female_records)

    print(f"Chromosome X: {chr_x}")
    print(f"Chromosome X length: {contig_lengths[chr_x]}")
    print(f"Chromosome Y: {chr_y}")
    print(f"Chromosome Y length: {contig_lengths[chr_y]}")
    print(f"Chromosome X PAR intervals: {len(par_x)}")
    print(f"Male VCF records: {len(male_records)}")
    print(f"Female VCF records: {len(female_records)}")

    with open("versions.yml", "w") as versions:
        versions.write(
            '"${task.process}":\\n'
            f"    python: {platform.python_version()}\\n"
        )


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, csv.Error) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(2)
