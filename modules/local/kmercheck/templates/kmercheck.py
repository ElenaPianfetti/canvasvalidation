#!/usr/bin/env python3
"""Check exact k-mer occurrences at selected uniqueness disagreements."""

import csv
import subprocess
import sys
from pathlib import Path


PREFIX = "${prefix}"
KMER_LENGTH = int("${kmer_length}")
MAX_HITS = int("${max_hits}")
CHUNK_SIZE = 1024 * 1024

FASTA = Path("genome.fa")
DIFFERENCES = Path("differences.tsv")
COMPLEMENT = str.maketrans("ACGT", "TGCA")
CASE_DIFFERENCES = {"ORIGINAL_UNIQUE_ONLY", "GENERATED_UNIQUE_ONLY"}
DIFFERENCE_FIELDS = ["contig", "position", "original_base", "generated_base", "difference_type"]
RESULT_FIELDS = ["contig", "position", "difference_type", "kmer", "reverse_complement", "forward_hits", "reverse_hits", "total_hits", "unique"]


def read_differences():
    """Select positions with disagreements about uniqueness."""

    positions = []
    with DIFFERENCES.open() as handle:
        reader = csv.DictReader(handle, delimiter="\\t")
        if reader.fieldnames != DIFFERENCE_FIELDS:
            raise ValueError(f"Invalid differences TSV header: {DIFFERENCES}")

        for row in reader:
            if None in row or any(value is None for value in row.values()):
                raise ValueError(f"Malformed differences TSV at line {reader.line_num}")

            contig = row["contig"]
            position = int(row["position"])
            difference_type = row["difference_type"]
            if not contig or position < 1:
                raise ValueError(f"Invalid genomic position at line {reader.line_num}")
            if difference_type == "NUCLEOTIDE_DIFFERENCE":
                continue
            if difference_type not in CASE_DIFFERENCES:
                raise ValueError(f"Unknown difference type at line {reader.line_num}: {difference_type}")

            positions.append((contig, position, difference_type))

    return positions


def extract_kmers(positions):
    """Extract each distinct genomic region and calculate its reverse complement."""

    subprocess.run(["samtools", "faidx", str(FASTA)], check=True)
    extracted = {}
    for contig, position, _ in positions:
        if (contig, position) in extracted:
            continue
        region = f"{contig}:{position}-{position + KMER_LENGTH - 1}"
        result = subprocess.run(["samtools", "faidx", str(FASTA), region], capture_output=True, text=True, check=True)
        kmer = "".join(result.stdout.splitlines()[1:]).upper()

        if len(kmer) != KMER_LENGTH:
            raise ValueError(f"Extracted sequence has incorrect length at {region}")
        if any(base not in "ACGT" for base in kmer):
            raise ValueError(f"K-mer contains ambiguous bases at {region}")

        extracted[(contig, position)] = (kmer, kmer.translate(COMPLEMENT)[::-1])

    return extracted


def search_chunk(sequence, chromosome, contig_index, offset, max_start, counts, hits):
    """Count overlapping matches for each distinct search sequence."""

    for query in counts:
        start = 0
        while True:
            index = sequence.find(query, start)
            if index == -1 or index >= max_start:
                break

            counts[query] += 1
            if len(hits[query]) < MAX_HITS:
                hits[query].append((contig_index, offset + index + 1, chromosome))
            start = index + 1


def scan_fasta(queries):
    """Search all queries in one streaming pass over the reference."""

    counts = dict.fromkeys(sorted(queries), 0)
    hits = {query: [] for query in counts}
    chromosome = None
    contig_index = -1
    buffer = ""
    offset = 0

    with FASTA.open() as handle:
        for line in handle:
            if line.startswith(">"):
                if chromosome is not None:
                    search_chunk(buffer, chromosome, contig_index, offset, len(buffer), counts, hits)

                chromosome = line[1:].split()[0]
                contig_index += 1
                buffer = ""
                offset = 0
                continue

            buffer += line.strip().upper()

            # Retain k-1 bases so matches spanning chunk boundaries are counted once.
            while len(buffer) >= CHUNK_SIZE + KMER_LENGTH - 1:
                search_chunk(buffer[:CHUNK_SIZE + KMER_LENGTH - 1], chromosome, contig_index, offset, CHUNK_SIZE, counts, hits)
                buffer = buffer[CHUNK_SIZE:]
                offset += CHUNK_SIZE

        if chromosome is not None:
            search_chunk(buffer, chromosome, contig_index, offset, len(buffer), counts, hits)

    return counts, hits


def write_reports(report, results, positions, extracted, counts, hits):
    """Report occurrence counts and locations relative to each original query."""

    writer = csv.writer(results, delimiter="\\t", lineterminator="\\n")
    writer.writerow(RESULT_FIELDS)

    if not positions:
        print("No uniqueness disagreements to investigate.", file=report)
        return

    for contig, position, difference_type in positions:
        kmer, reverse_complement = extracted[(contig, position)]
        forward_hits = counts[kmer]
        reverse_hits = counts[reverse_complement] if reverse_complement != kmer else 0
        total_hits = forward_hits + reverse_hits
        if total_hits == 0:
            raise ValueError(f"No occurrences found at {contig}:{position} (unexpected)")

        unique = total_hits == 1
        region = f"{contig}:{position}-{position + KMER_LENGTH - 1}"
        print(f"Region:             {region}", file=report)
        print(f"Difference type:    {difference_type}", file=report)
        print(f"K-mer:              {kmer}", file=report)
        print(f"Reverse complement: {reverse_complement}", file=report)
        print(file=report)

        locations = [(*hit, "+") for hit in hits[kmer]]
        if reverse_complement != kmer:
            locations.extend((*hit, "-") for hit in hits[reverse_complement])

        for hit_number, (_, hit_position, chromosome, strand) in enumerate(sorted(locations)[:MAX_HITS], start=1):
            print(f"Hit {hit_number}: {chromosome}:{hit_position} ({strand})", file=report)

        print(file=report)
        print("=== Results ===", file=report)
        print(f"{'Forward occurrences:':<32}{forward_hits:>10,}", file=report)
        print(f"{'Reverse-complement occurrences:':<32}{reverse_hits:>10,}", file=report)
        print(f"{'Total occurrences:':<32}{total_hits:>10,}", file=report)
        if kmer == reverse_complement:
            print("Self-reverse-complementary k-mer: each position counted once as forward.", file=report)

        classification = "Unique" if unique else "Non-unique"
        print(f"RESULT: {classification} {KMER_LENGTH}-mer", file=report)
        print(file=report)
        writer.writerow([contig, position, difference_type, kmer, reverse_complement, forward_hits, reverse_hits, total_hits, str(unique).lower()])


def write_versions():
    """Record software versions."""

    samtools_version = subprocess.check_output(["samtools", "--version"], text=True).splitlines()[0].split()[1]
    with open("versions.yml", "w") as handle:
        handle.write('"${task.process}":\\n' f"    python: {sys.version.split()[0]}\\n" f"    samtools: {samtools_version}\\n")


def main():
    if KMER_LENGTH < 1 or MAX_HITS < 0:
        raise ValueError("K-mer length must be positive and maximum hits must be non-negative")
    if not FASTA.is_file() or not FASTA.stat().st_size:
        raise ValueError(f"Missing or empty FASTA: {FASTA}")

    positions = read_differences()
    extracted = {}
    counts = {}
    hits = {}
    if positions:
        extracted = extract_kmers(positions)
        queries = {query for pair in extracted.values() for query in pair}
        counts, hits = scan_fasta(queries)

    report_path = Path(f"{PREFIX}.kmer_check.txt")
    results_path = Path(f"{PREFIX}.kmer_check.tsv")
    temporary_report = Path(f"{report_path}.part")
    temporary_results = Path(f"{results_path}.part")

    try:
        with temporary_report.open("w") as report, temporary_results.open("w") as results:
            write_reports(report, results, positions, extracted, counts, hits)
        write_versions()
        temporary_report.replace(report_path)
        temporary_results.replace(results_path)
    finally:
        temporary_report.unlink(missing_ok=True)
        temporary_results.unlink(missing_ok=True)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(2)
