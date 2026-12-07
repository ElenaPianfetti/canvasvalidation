#!/usr/bin/env python3

import csv
import json
import platform
import xml.etree.ElementTree as ET
from pathlib import Path


SEQUENCE_FIELDS = {
    "contigName",
    "totalBases",
    "knownBases",
    "md5",
    "fileName",
}


def normalize_contig_name(name):
    canonical = name.removeprefix("chr")

    if canonical in {"M", "MT"}:
        return "MT"

    if canonical in {"X", "Y"}:
        return canonical

    if canonical in {str(i) for i in range(1, 23)}:
        return canonical

    return name


def load_chromosomes(path, normalize_names=False):
    if not path.is_file() or not path.stat().st_size:
        raise FileNotFoundError(f"Missing or empty XML file: {path}")

    root = ET.parse(path).getroot()
    chromosomes = {}

    for chromosome in root.iter("chromosome"):
        name = chromosome.get("contigName")

        if not name:
            raise ValueError(f"Chromosome without contigName in {path}")

        if name in chromosomes:
            raise ValueError(f"Duplicate contigName '{name}' in {path}")

        attrs = dict(chromosome.attrib)

        if normalize_names:
            name = normalize_contig_name(name)
            attrs["contigName"] = name

            if name in chromosomes:
                raise ValueError(
                    f"Duplicate normalized contigName '{name}' in {path}"
                )

        chromosomes[name] = attrs

    if not chromosomes:
        raise ValueError(f"No chromosome entries found in {path}")

    return chromosomes


def compare_xml(reference, generated):
    reference_names = set(reference)
    generated_names = set(generated)

    missing = sorted(reference_names - generated_names)
    extra = sorted(generated_names - reference_names)
    common = sorted(reference_names & generated_names)

    sequence_diffs = []
    annotation_diffs = []
    matching = 0

    for name in common:
        reference_attrs = reference[name]
        generated_attrs = generated[name]

        fields = sorted(set(reference_attrs) | set(generated_attrs))
        contig_different = False

        for field in fields:
            reference_value = reference_attrs.get(field, "<missing>")
            generated_value = generated_attrs.get(field, "<missing>")

            if reference_value == generated_value:
                continue

            contig_different = True

            difference = (
                name,
                field,
                reference_value,
                generated_value
            )

            if field in SEQUENCE_FIELDS:
                sequence_diffs.append(difference)
            else:
                annotation_diffs.append(difference)

        if not contig_different:
            matching += 1

    return {
        "missing": missing,
        "extra": extra,
        "matching": matching,
        "sequence_diffs": sequence_diffs,
        "annotation_diffs": annotation_diffs,
    }


def main():
    prefix = "${prefix}"
    normalize_names = ${normalize_names}

    reference = load_chromosomes(
        Path("original.xml"), normalize_names
    )

    generated = load_chromosomes(
        Path("candidate.xml"), normalize_names
    )

    results = compare_xml(reference, generated)

    has_differences = bool(
        results["missing"]
        or results["extra"]
        or results["sequence_diffs"]
        or results["annotation_diffs"]
    )

    if has_differences:
        status = "DIFFERENT"
    elif normalize_names:
        status = "MATCH AFTER NAME NORMALIZATION"
    else:
        status = "EXACT MATCH"

    summary = {
        "original_contigs": len(reference),
        "candidate_contigs": len(generated),
        "shared_contigs": len(set(reference) & set(generated)),
        "matching_contigs": results["matching"],
        "missing_contigs": len(results["missing"]),
        "extra_contigs": len(results["extra"]),
        "sequence_differences": len(results["sequence_diffs"]),
        "annotation_differences": len(results["annotation_diffs"]),
        "status": status,
    }

    report = {
        "id": "genomesizecompare_table",
        "section_name": "GenomeSize.xml comparison",
        "description": (
            "Comparison of sequence metadata and chromosome annotations "
            "against the original Illumina GenomeSize.xml. "
            "Difference counts refer to individual attributes."
        ),
        "plot_type": "table",
        "pconfig": {
            "id": "genomesizecompare_table",
            "title": "GenomeSize.xml comparison",
        },
        "headers": {
            "original_contigs": {"title": "Original contigs"},
            "candidate_contigs": {"title": "Candidate contigs"},
            "shared_contigs": {"title": "Shared contigs"},
            "matching_contigs": {"title": "Matching contigs"},
            "missing_contigs": {"title": "Missing contigs"},
            "extra_contigs": {"title": "Extra contigs"},
            "sequence_differences": {"title": "Sequence differences"},
            "annotation_differences": {"title": "Annotation differences"},
            "status": {"title": "Status"},
        },
        "data": {
            prefix: summary
        },
    }

    with open(f"{prefix}.genomesize_mqc.json", "w") as handle:
        json.dump(report, handle, indent=4)

    with open(
        f"{prefix}.genomesize_differences.tsv",
        "w",
        newline=""
    ) as handle:

        writer = csv.writer(
            handle,
            delimiter="\\t",
            lineterminator="\\n"
        )

        writer.writerow([
            "contig",
            "attribute",
            "original",
            "candidate",
            "difference_type"
        ])

        for name in results["missing"]:
            writer.writerow([
                name, "contigName", name, "<missing>", "MISSING_CONTIG"
            ])

        for name in results["extra"]:
            writer.writerow([
                name, "contigName", "<missing>", name, "EXTRA_CONTIG"
            ])

        for difference in results["sequence_diffs"]:
            writer.writerow([*difference, "SEQUENCE_DIFFERENCE"])

        for difference in results["annotation_diffs"]:
            writer.writerow([*difference, "ANNOTATION_DIFFERENCE"])

    with open("versions.yml", "w") as versions:
        versions.write(
            '"${task.process}":\\n'
            f"    python: {platform.python_version()}\\n"
        )


if __name__ == "__main__":
    main()
