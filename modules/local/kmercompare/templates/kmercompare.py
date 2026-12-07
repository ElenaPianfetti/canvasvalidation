
#!/usr/bin/env python

import csv
import json
import re
import subprocess
import sys
from pathlib import Path


PREFIX = "${prefix}"
SCOPE = "${scope}"
MAX_DIFFS = int("${max_diffs}")

ORIGINAL = Path("original.fa")
GENERATED = Path("generated.fa")


def get_contigs(fasta):
    """Generate a FASTA index and read contig names and lengths."""

    if not fasta.is_file() or not fasta.stat().st_size:
        raise ValueError(f"Missing or empty FASTA: {fasta}")

    subprocess.run(["samtools", "faidx", str(fasta)], check=True)

    index = Path(f"{fasta}.fai")
    contigs = {}

    with index.open() as handle:
        for line in handle:
            fields = line.rstrip("\\n").split("\\t")

            if (
                len(fields) < 2
                or not fields[0]
                or fields[0] in contigs
                or not fields[1].isdigit()
            ):
                raise ValueError(
                    f"Invalid or duplicate FASTA index entry: {line.strip()}"
                )

            contigs[fields[0]] = int(fields[1])

    if not contigs:
        raise ValueError(f"No contigs found in {index}")

    return contigs


def is_primary(name):
    """Identify canonical autosomes, allosomes and mitochondria."""

    canonical = name[3:] if name.startswith("chr") else name

    return (
        canonical in {"X", "Y", "M", "MT"}
        or bool(re.fullmatch(r"(?:[1-9]|1[0-9]|2[0-2])", canonical))
    )


def selected(name):
    """Determine whether a contig belongs to the selected scope."""

    return (
        SCOPE == "all"
        or (SCOPE == "primary" and is_primary(name))
        or (SCOPE == "other" and not is_primary(name))
    )


def get_sequence(fasta, chromosome):
    """Extract one contig while preserving nucleotide case."""

    result = subprocess.run(
        ["samtools", "faidx", str(fasta), chromosome],
        check=True,
        capture_output=True,
        text=True,
    )

    return "".join(result.stdout.splitlines()[1:])


def compare_contig(chromosome, original_sequence, generated_sequence, writer):
    """Compare nucleotide identity and directional case disagreements."""

    nucleotide_differences = 0
    original_unique_only = 0
    generated_unique_only = 0
    shown = 0

    length = len(original_sequence)

    if original_sequence != generated_sequence:

        for position, (original_base, generated_base) in enumerate(
            zip(original_sequence, generated_sequence), start=1
        ):
            difference_type = None

            if original_base.upper() != generated_base.upper():
                nucleotide_differences += 1
                difference_type = "NUCLEOTIDE_DIFFERENCE"

            elif original_base.isupper() and generated_base.islower():
                original_unique_only += 1
                difference_type = "ORIGINAL_UNIQUE_ONLY"

            elif original_base.islower() and generated_base.isupper():
                generated_unique_only += 1
                difference_type = "GENERATED_UNIQUE_ONLY"

            if difference_type and shown < MAX_DIFFS:
                writer.writerow([
                    chromosome,
                    position,
                    original_base,
                    generated_base,
                    difference_type,
                ])

                shown += 1

    case_differences = original_unique_only + generated_unique_only

    return {
        "contig": chromosome,
        "length": length,
        "nucleotide_differences": nucleotide_differences,
        "original_unique_only": original_unique_only,
        "generated_unique_only": generated_unique_only,
        "case_differences": case_differences,
        "case_disagreement_pct": round(
            100 * case_differences / length if length else 0,
            6,
        ),
        "status": (
            "DIFFERENT"
            if nucleotide_differences or case_differences
            else "MATCH"
        ),
    }


def write_multiqc(summary):
    """Write the overall comparison as MultiQC custom content."""

    report = {
        "id": "kmercompare_table",
        "section_name": "K-mer mask comparison",
        "description": (
            "Comparison of original and generated Canvas k-mer masks."
        ),
        "plot_type": "table",
        "pconfig": {
            "id": "kmercompare_table",
            "title": "K-mer mask comparison",
        },
        "data": {
            PREFIX: summary,
        },
    }

    with open(f"{PREFIX}.kmer_mqc.json", "w") as handle:
        json.dump(report, handle, indent=4)
        handle.write("\\n")


def write_versions():
    """Record the software versions used for comparison."""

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

    if SCOPE not in {"primary", "other", "all"}:
        raise ValueError(f"Unsupported comparison scope: {SCOPE}")

    if MAX_DIFFS < 0:
        raise ValueError("Maximum differences must be >= 0")

    original_contigs = get_contigs(ORIGINAL)
    generated_contigs = get_contigs(GENERATED)

    missing = sorted(set(original_contigs) - set(generated_contigs))
    extra = sorted(set(generated_contigs) - set(original_contigs))

    chromosomes = [
        chromosome
        for chromosome in original_contigs
        if chromosome in generated_contigs and selected(chromosome)
    ]

    if not chromosomes:
        raise ValueError("No shared contigs selected for comparison")

    # Validate selected shared contig lengths before comparison.
    for chromosome in chromosomes:
        if original_contigs[chromosome] != generated_contigs[chromosome]:
            raise ValueError(
                f"Length mismatch for {chromosome}: "
                f"{original_contigs[chromosome]} vs "
                f"{generated_contigs[chromosome]}"
            )

    # Report all unmatched contigs and indicate whether they belong
    # to the selected comparison scope.
    with open(f"{PREFIX}.kmer_unmatched_contigs.tsv", "w") as handle:
        writer = csv.writer(handle, delimiter="\\t", lineterminator="\\n")

        writer.writerow([
            "contig",
            "length",
            "status",
            "selected",
        ])

        for chromosome in missing:
            writer.writerow([
                chromosome,
                original_contigs[chromosome],
                "MISSING",
                selected(chromosome),
            ])

        for chromosome in extra:
            writer.writerow([
                chromosome,
                generated_contigs[chromosome],
                "EXTRA",
                selected(chromosome),
            ])

    summary = {
        "mode": "${mode}",
        "scope": SCOPE,
        "compared_contigs": len(chromosomes),
        "matching_contigs": 0,
        "different_contigs": 0,
        "compared_bases": 0,
        "missing_contigs": sum(selected(c) for c in missing),
        "extra_contigs": sum(selected(c) for c in extra),
        "nucleotide_differences": 0,
        "original_unique_only": 0,
        "generated_unique_only": 0,
        "case_differences": 0,
    }

    contig_fields = [
        "contig",
        "length",
        "nucleotide_differences",
        "original_unique_only",
        "generated_unique_only",
        "case_differences",
        "case_disagreement_pct",
        "status",
    ]

    with (
        open(f"{PREFIX}.kmer_contigs.tsv", "w") as contig_handle,
        open(f"{PREFIX}.kmer_differences.tsv", "w") as differences_handle,
    ):

        contig_writer = csv.DictWriter(
            contig_handle,
            fieldnames=contig_fields,
            delimiter="\\t",
            lineterminator="\\n",
        )

        differences_writer = csv.writer(
            differences_handle,
            delimiter="\\t",
            lineterminator="\\n",
        )

        contig_writer.writeheader()

        differences_writer.writerow([
            "contig",
            "position",
            "original_base",
            "generated_base",
            "difference_type",
        ])

        for chromosome in chromosomes:

            original_sequence = get_sequence(ORIGINAL, chromosome)
            generated_sequence = get_sequence(GENERATED, chromosome)

            if (
                len(original_sequence) != original_contigs[chromosome]
                or len(generated_sequence) != generated_contigs[chromosome]
            ):
                raise ValueError(
                    f"Extracted sequence length differs from index "
                    f"for {chromosome}"
                )

            result = compare_contig(
                chromosome,
                original_sequence,
                generated_sequence,
                differences_writer,
            )

            contig_writer.writerow(result)

            summary["compared_bases"] += result["length"]

            for key in (
                "nucleotide_differences",
                "original_unique_only",
                "generated_unique_only",
                "case_differences",
            ):
                summary[key] += result[key]

            if result["status"] == "MATCH":
                summary["matching_contigs"] += 1
            else:
                summary["different_contigs"] += 1

    summary["case_disagreement_pct"] = round(
        100 * summary["case_differences"] / summary["compared_bases"]
        if summary["compared_bases"]
        else 0,
        6,
    )

    summary["status"] = (
        "DIFFERENT"
        if (
            summary["different_contigs"]
            or summary["missing_contigs"]
            or summary["extra_contigs"]
        )
        else "MATCH"
    )

    write_multiqc(summary)
    write_versions()


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(2)
