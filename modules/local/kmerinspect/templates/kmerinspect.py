#!/usr/bin/env python3
"""Inspect selected nucleotide and case differences between k-mer masks."""

import csv
import subprocess
import sys
from pathlib import Path


PREFIX = "${prefix}"

ORIGINAL = Path("original.fa")
GENERATED = Path("generated.fa")
DIFFERENCES = Path("differences.tsv")

DIFFERENCE_FIELDS = [
    "contig",
    "position",
    "original_base",
    "generated_base",
    "difference_type",
]


def index_fasta(fasta):
    """Validate and index a FASTA file."""

    if not fasta.is_file() or not fasta.stat().st_size:
        raise ValueError(f"Missing or empty FASTA: {fasta}")

    subprocess.run(["samtools", "faidx", str(fasta)], check=True)


def get_sequence(fasta, region):
    """Extract a single nucleotide while preserving its case."""

    result = subprocess.run(
        ["samtools", "faidx", str(fasta), region],
        check=True,
        capture_output=True,
        text=True,
    )

    sequence = "".join(result.stdout.splitlines()[1:])

    if len(sequence) != 1:
        raise ValueError(f"Expected one nucleotide from {fasta} at {region}, found {len(sequence)}")

    return sequence


def classify_difference(original_base, generated_base):
    """Distinguish nucleotide differences from directional case differences."""

    if original_base == generated_base:
        return "MATCH", None

    if original_base.upper() != generated_base.upper():
        return "NUCLEOTIDE DIFFERENCE", "NUCLEOTIDE_DIFFERENCE"

    if original_base.isupper() and generated_base.islower():
        return "CASE DIFFERENCE", "ORIGINAL_UNIQUE_ONLY"

    if original_base.islower() and generated_base.isupper():
        return "CASE DIFFERENCE", "GENERATED_UNIQUE_ONLY"

    raise ValueError(f"Unexpected base comparison: {original_base} vs {generated_base}")


def write_report(report):
    """Inspect positions reported by KMERCOMPARE."""

    with DIFFERENCES.open() as handle:
        reader = csv.DictReader(handle, delimiter="\\t")

        if reader.fieldnames != DIFFERENCE_FIELDS:
            raise ValueError(f"Invalid differences TSV header: {DIFFERENCES}")

        print(f"FASTA 1: {ORIGINAL}", file=report)
        print(f"FASTA 2: {GENERATED}", file=report)
        print(file=report)

        for row in reader:
            if None in row or any(value is None for value in row.values()):
                raise ValueError(f"Malformed differences TSV at line {reader.line_num}")

            contig = row["contig"]
            position = int(row["position"])

            if not contig or position < 1:
                raise ValueError(f"Invalid genomic position at line {reader.line_num}")

            region = f"{contig}:{position}-{position}"

            original_base = get_sequence(ORIGINAL, region)
            generated_base = get_sequence(GENERATED, region)

            status, difference_type = classify_difference(original_base, generated_base)

            if (
                original_base != row["original_base"]
                or generated_base != row["generated_base"]
                or difference_type != row["difference_type"]
            ):
                raise ValueError(f"Differences TSV does not match the masks at {region}")

            print(f"=== {region} ===", file=report)
            print(f"FASTA 1: {original_base}", file=report)
            print(f"FASTA 2: {generated_base}", file=report)
            print(status, file=report)
            print(file=report)


def write_versions():
    """Record the software versions used for inspection."""

    samtools_version = subprocess.check_output(
        ["samtools", "--version"],
        text=True,
    ).splitlines()[0].split()[1]

    with open("versions.yml", "w") as handle:
        handle.write(
            '"${task.process}":\\n'
            f"    python: {sys.version.split()[0]}\\n"
            f"    samtools: {samtools_version}\\n"
        )


def main():

    index_fasta(ORIGINAL)
    index_fasta(GENERATED)

    output = Path(f"{PREFIX}.kmer_inspection.txt")
    temporary = Path(f"{output}.part")

    try:
        with temporary.open("w") as report:
            write_report(report)

        write_versions()
        temporary.replace(output)

    finally:
        temporary.unlink(missing_ok=True)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(2)
