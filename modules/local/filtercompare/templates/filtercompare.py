#!/usr/bin/env python3
"""Compare original and generated Canvas exclusion filters."""

import csv
import json
import platform
import sys
from pathlib import Path


def read_bed(path):
    intervals = {}

    with path.open() as handle:
        for line_number, line in enumerate(handle, start=1):
            if not line.strip() or line.startswith(("#", "track ", "browser ")):
                continue

            fields = line.split()

            if len(fields) < 3:
                raise ValueError(f"Invalid BED interval in {path} at line {line_number}: {line.strip()}")

            chromosome = fields[0]

            try:
                start, end = int(fields[1]), int(fields[2])
            except ValueError:
                raise ValueError(f"Invalid BED coordinates in {path} at line {line_number}: {line.strip()}") from None

            if not 0 <= start < end:
                raise ValueError(f"Invalid BED coordinates in {path} at line {line_number}: {line.strip()}")

            coordinates = (chromosome, start, end)
            annotation = " ".join(fields[3:])

            if coordinates in intervals:
                raise ValueError(f"Duplicate BED coordinates in {path} at line {line_number}: {line.strip()}")

            intervals[coordinates] = annotation

    if not intervals:
        raise ValueError(f"No BED intervals found in {path}")

    return intervals


def main():
    prefix = "${prefix}"
    original_path = Path("original.bed")
    generated_path = Path("generated.bed")

    original = read_bed(original_path)
    generated = read_bed(generated_path)

    identical_files = original_path.read_bytes() == generated_path.read_bytes()

    original_coordinates = set(original)
    generated_coordinates = set(generated)

    shared_coordinates = original_coordinates & generated_coordinates
    original_only = original_coordinates - generated_coordinates
    generated_only = generated_coordinates - original_coordinates

    matching = {
        coordinates for coordinates in shared_coordinates
        if original[coordinates] == generated[coordinates]
    }

    annotation_differences = shared_coordinates - matching

    if identical_files:
        status = "IDENTICAL"
    elif not original_only and not generated_only and not annotation_differences:
        status = "EQUIVALENT"
    else:
        status = "DIFFERENT"

    # Write individual interval differences.
    differences = []

    for coordinates in sorted(original_only):
        differences.append([
            *coordinates,
            original[coordinates],
            "",
            "ORIGINAL_ONLY"
        ])

    for coordinates in sorted(generated_only):
        differences.append([
            *coordinates,
            "",
            generated[coordinates],
            "GENERATED_ONLY"
        ])

    for coordinates in sorted(annotation_differences):
        differences.append([
            *coordinates,
            original[coordinates],
            generated[coordinates],
            "ANNOTATION_DIFFERENCE"
        ])

    differences.sort(key=lambda row: (row[0], row[1], row[2]))

    with open(f"{prefix}.filter_differences.tsv", "w", newline="") as handle:
        writer = csv.writer(handle, delimiter="\\t", lineterminator="\\n")
        writer.writerow([
            "contig",
            "start",
            "end",
            "original_annotation",
            "generated_annotation",
            "difference_type"
        ])
        writer.writerows(differences)

    # Collect summary statistics.
    summary = {
        "original_intervals": len(original),
        "generated_intervals": len(generated),
        "shared_coordinates": len(shared_coordinates),
        "matching_intervals": len(matching),
        "original_only": len(original_only),
        "generated_only": len(generated_only),
        "annotation_differences": len(annotation_differences),
        "identical_files": identical_files,
        "status": status
    }

    # Write human-readable comparison report.
    with open(f"{prefix}.filter_comparison.txt", "w") as handle:
        handle.write("=== Canvas exclusion filter comparison ===\\n\\n")
        handle.write("Original filter: ${meta.id}\\n")
        handle.write("Generated filter: ${meta2.id}\\n\\n")
        handle.write("Historical coordinates preserved; chromosome names not normalised.\\n\\n")

        handle.write(f"Original intervals:       {summary['original_intervals']}\\n")
        handle.write(f"Generated intervals:      {summary['generated_intervals']}\\n")
        handle.write(f"Shared coordinates:       {summary['shared_coordinates']}\\n")
        handle.write(f"Matching intervals:       {summary['matching_intervals']}\\n")
        handle.write(f"Original only:            {summary['original_only']}\\n")
        handle.write(f"Generated only:           {summary['generated_only']}\\n")
        handle.write(f"Annotation differences:   {summary['annotation_differences']}\\n")
        handle.write(f"Identical files:          {summary['identical_files']}\\n")
        handle.write(f"Status:                   {status}\\n")

    # Write MultiQC custom content.
    multiqc = {
        "id": "filtercompare_table",
        "section_name": "Exclusion filter comparison",
        "description": "Comparison of original and generated Canvas exclusion filters.",
        "plot_type": "table",
        "pconfig": {
            "id": "filtercompare_table",
            "title": "Exclusion filter comparison"
        },
        "data": {
            prefix: summary
        }
    }

    with open(f"{prefix}.filter_comparison_mqc.json", "w") as handle:
        json.dump(multiqc, handle, indent=4)
        handle.write("\\n")

    with open("versions.yml", "w") as versions:
        versions.write(
            '"${task.process}":\\n'
            f"    python: {platform.python_version()}\\n"
        )

    print(f"Filter comparison completed: {status}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(2)
