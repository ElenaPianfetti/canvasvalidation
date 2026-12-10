#!/usr/bin/env python3
"""Compare UCSC genomic annotations against a Canvas exclusion filter."""

import csv
import json
import platform
import sys
from collections import Counter, defaultdict
from pathlib import Path


PRIMARY_CHROMOSOMES = {str(i) for i in range(1, 23)} | {"X", "Y"}
STATUSES = ("EXACT", "COVERED", "PARTIAL", "NOT_COVERED")


def normalise_contig_name(name):
    """Remove the chr prefix from chromosome names."""
    return name[3:] if name.startswith("chr") else name


def merge_intervals(intervals):
    """Merge overlapping and adjacent intervals."""
    merged = []

    for start, end in sorted(intervals):
        if merged and start <= merged[-1][1]:
            merged[-1] = (merged[-1][0], max(end, merged[-1][1]))
        else:
            merged.append((start, end))

    return merged


def read_filter(path):
    """Read Canvas exclusion intervals grouped by chromosome."""
    intervals = defaultdict(list)

    with path.open() as handle:
        for line_number, line in enumerate(handle, start=1):
            if not line.strip() or line.startswith(("#", "track ", "browser ")):
                continue

            fields = line.split()

            if len(fields) < 3:
                raise ValueError(f"Invalid BED interval at line {line_number}: {line.strip()}")

            chromosome = normalise_contig_name(fields[0])

            try:
                start, end = int(fields[1]), int(fields[2])
            except ValueError:
                raise ValueError(f"Invalid BED coordinates at line {line_number}: {line.strip()}") from None

            if not 0 <= start < end:
                raise ValueError(f"Invalid BED coordinates at line {line_number}: {line.strip()}")

            intervals[chromosome].append((start, end))

    if not intervals:
        raise ValueError(f"No BED intervals found in {path}")

    return intervals


def read_annotations(path, annotation_format, categories):
    """Read selected UCSC annotations on primary nuclear chromosomes."""
    annotations = []

    if annotation_format not in ("gap", "centromeres"):
        raise ValueError(f"Unsupported annotation format: {annotation_format}")

    minimum_fields = 8 if annotation_format == "gap" else 4

    with path.open() as handle:
        for line_number, line in enumerate(handle, start=1):
            if not line.strip() or line.startswith("#"):
                continue

            fields = line.split()

            if len(fields) < minimum_fields:
                raise ValueError(f"Invalid annotation row at line {line_number}: {line.strip()}")

            chromosome = normalise_contig_name(fields[1])

            try:
                start, end = int(fields[2]), int(fields[3])
            except ValueError:
                raise ValueError(f"Invalid annotation coordinates at line {line_number}: {line.strip()}") from None

            category = fields[7] if annotation_format == "gap" else "centromere"

            if chromosome not in PRIMARY_CHROMOSOMES:
                continue

            if categories and category not in categories:
                continue

            if not 0 <= start < end:
                raise ValueError(f"Invalid annotation coordinates at line {line_number}: {line.strip()}")

            annotations.append((chromosome, start, end, category))

    if not annotations:
        raise ValueError("No matching annotations found")

    return annotations


def compare_annotations(annotations, filter_intervals):
    """Calculate annotation coverage without counting overlapping bases twice."""
    merged_intervals = {
        chromosome: merge_intervals(intervals)
        for chromosome, intervals in filter_intervals.items()
    }

    results = []
    counts = defaultdict(Counter)

    for chromosome, start, end, category in annotations:
        hits = [
            (filter_start, filter_end)
            for filter_start, filter_end in filter_intervals.get(chromosome, [])
            if filter_start < end and filter_end > start
        ]

        covered_bases = sum(
            max(0, min(end, filter_end) - max(start, filter_start))
            for filter_start, filter_end in merged_intervals.get(chromosome, [])
        )

        interval_length = end - start

        if (start, end) in hits:
            status = "EXACT"
        elif covered_bases == interval_length:
            status = "COVERED"
        elif covered_bases:
            status = "PARTIAL"
        else:
            status = "NOT_COVERED"

        counts[category][status] += 1

        overlapping = ", ".join(
            f"{filter_start}-{filter_end}"
            for filter_start, filter_end in hits
        ) or "-"

        results.append({
            "contig": chromosome,
            "start": start,
            "end": end,
            "category": category,
            "length": interval_length,
            "covered_bases": covered_bases,
            "uncovered_bases": interval_length - covered_bases,
            "coverage_pct": round(100 * covered_bases / interval_length, 6),
            "status": status,
            "overlapping_filter_intervals": overlapping
        })

    return results, counts


def write_intervals(path, results):
    """Write individual annotation coverage results."""
    fields = [
        "contig",
        "start",
        "end",
        "category",
        "length",
        "covered_bases",
        "uncovered_bases",
        "coverage_pct",
        "status",
        "overlapping_filter_intervals"
    ]

    with path.open("w", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields, delimiter="\\t", lineterminator="\\n")
        writer.writeheader()
        writer.writerows(results)


def create_summary(counts):
    """Summarise coverage classifications by annotation category."""
    summary = []
    total = Counter()

    for category, counter in sorted(counts.items()):
        total.update(counter)

        summary.append({
            "category": category,
            "total": sum(counter.values()),
            "exact": counter["EXACT"],
            "covered": counter["COVERED"],
            "partial": counter["PARTIAL"],
            "not_covered": counter["NOT_COVERED"]
        })

    summary.append({
        "category": "TOTAL",
        "total": sum(total.values()),
        "exact": total["EXACT"],
        "covered": total["COVERED"],
        "partial": total["PARTIAL"],
        "not_covered": total["NOT_COVERED"]
    })

    return summary


def write_summary(path, summary):
    """Write category-level coverage statistics."""
    fields = [
        "category",
        "total",
        "exact",
        "covered",
        "partial",
        "not_covered"
    ]

    with path.open("w", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields, delimiter="\\t", lineterminator="\\n")
        writer.writeheader()
        writer.writerows(summary)


def write_report(path, annotation_format, categories, results, summary):
    """Write a human-readable annotation coverage report."""
    with path.open("w") as handle:
        handle.write("=== Canvas exclusion filter annotation ===\\n\\n")
        handle.write("Reference: ${meta.id}\\n")
        handle.write(f"Annotation format: {annotation_format}\\n")
        handle.write(f"Selected categories: {', '.join(categories) if categories else 'all'}\\n")
        handle.write("Scope: primary nuclear chromosomes\\n")
        handle.write("Chromosome names normalised; BED half-open coordinates\\n")
        handle.write("Historical filter coordinates retained without correction\\n\\n")

        handle.write("=== ANNOTATION INTERVALS ===\\n\\n")

        handle.write(
            f"{'Chromosome':<12}"
            f"{'Start':>12}"
            f"{'End':>12}  "
            f"{'Category':<16}"
            f"{'Status':<14}"
            f"{'Covered bases':>16}  "
            "Overlapping filter intervals\\n"
        )

        for row in results:
            handle.write(
                f"{row['contig']:<12}"
                f"{row['start']:>12}"
                f"{row['end']:>12}  "
                f"{row['category']:<16}"
                f"{row['status']:<14}"
                f"{row['covered_bases']:>16}  "
                f"{row['overlapping_filter_intervals']}\\n"
            )

        handle.write("\\n=== SUMMARY ===\\n\\n")

        handle.write(
            f"{'Category':<16}"
            f"{'Total':>10}"
            f"{'Exact':>10}"
            f"{'Covered':>10}"
            f"{'Partial':>10}"
            f"{'Not covered':>14}\\n"
        )

        for row in summary:
            handle.write(
                f"{row['category']:<16}"
                f"{row['total']:>10}"
                f"{row['exact']:>10}"
                f"{row['covered']:>10}"
                f"{row['partial']:>10}"
                f"{row['not_covered']:>14}\\n"
            )


def write_multiqc(path, prefix, annotation_format, summary):
    """Write MultiQC custom content with one row per annotation category."""
    data = {}

    for row in summary:
        category = row["category"]

        data[f"{prefix}_{category}"] = {
            "annotation_format": annotation_format,
            "category": category,
            "total": row["total"],
            "exact": row["exact"],
            "covered": row["covered"],
            "partial": row["partial"],
            "not_covered": row["not_covered"]
        }

    multiqc = {
        "id": "filterannotate_table",
        "section_name": "Exclusion filter annotation",
        "description": "Coverage of UCSC genomic annotations by Canvas exclusion filters.",
        "plot_type": "table",
        "pconfig": {
            "id": "filterannotate_table",
            "title": "Exclusion filter annotation"
        },
        "data": data
    }

    with path.open("w") as handle:
        json.dump(multiqc, handle, indent=4)
        handle.write("\\n")


def main():
    prefix = "${prefix}"
    annotation_format = "${format}"
    categories = json.loads(r'''${categories_json}''')

    if not isinstance(categories, list) or not all(isinstance(category, str) for category in categories):
        raise ValueError("Categories must be a list of strings")

    filter_path = Path("filter.bed")
    annotation_path = Path("annotation.tsv")

    for path in (filter_path, annotation_path):
        if not path.is_file() or not path.stat().st_size:
            raise ValueError(f"Missing or empty input file: {path}")

    filter_intervals = read_filter(filter_path)
    annotations = read_annotations(annotation_path, annotation_format, categories)

    results, counts = compare_annotations(annotations, filter_intervals)
    summary = create_summary(counts)

    write_intervals(Path(f"{prefix}.filter_annotation_intervals.tsv"), results)
    write_summary(Path(f"{prefix}.filter_annotation_summary.tsv"), summary)
    write_report(Path(f"{prefix}.filter_annotation.txt"), annotation_format, categories, results, summary)
    write_multiqc(Path(f"{prefix}.filter_annotation_mqc.json"), prefix, annotation_format, summary)

    with open("versions.yml", "w") as versions:
        versions.write(
            '"${task.process}":\\n'
            f"    python: {platform.python_version()}\\n"
        )

    print(f"Annotation format: {annotation_format}")
    print(f"Annotation intervals analysed: {len(results)}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(2)
