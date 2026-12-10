#!/usr/bin/env python3
"""Compare original and generated Canvas reference ploidy VCFs."""

import csv
import json
import platform
import sys
from pathlib import Path


def normalise_contig_name(name, normalize_names):
    """Optionally remove the chr prefix from chromosome names."""
    if normalize_names and name.startswith("chr"):
        return name[3:]

    return name


def read_vcf(path, normalize_names):
    """Read Canvas ploidy records indexed by interval coordinates."""
    records = {}
    header_found = False

    with path.open() as handle:
        for line_number, line in enumerate(handle, start=1):
            line = line.rstrip("\\r\\n")

            if not line:
                continue

            if line.startswith("##"):
                continue

            if line.startswith("#CHROM"):
                fields = line.split("\\t")

                if len(fields) != 10 or fields[:9] != [
                    "#CHROM",
                    "POS",
                    "ID",
                    "REF",
                    "ALT",
                    "QUAL",
                    "FILTER",
                    "INFO",
                    "FORMAT"
                ]:
                    raise ValueError(f"Invalid VCF header in {path}")

                header_found = True
                continue

            if line.startswith("#"):
                continue

            if not header_found:
                raise ValueError(f"Missing VCF column header in {path}")

            fields = line.split("\\t")

            if len(fields) != 10:
                raise ValueError(
                    f"Invalid VCF record in {path} at line {line_number}: {line}"
                )

            chromosome = normalise_contig_name(fields[0], normalize_names)

            if not chromosome:
                raise ValueError(
                    f"Missing chromosome name in {path} at line {line_number}"
                )

            if fields[4] != "<CNV>":
                raise ValueError(
                    f"Unsupported ALT allele in {path} at line {line_number}: {fields[4]}"
                )

            info = {}

            for entry in fields[7].split(";"):
                if "=" in entry:
                    key, value = entry.split("=", 1)

                    if key in info:
                        raise ValueError(
                            f"Duplicate INFO field in {path} at line {line_number}: {key}"
                        )

                    info[key] = value

            if "END" not in info:
                raise ValueError(
                    f"Missing END field in {path} at line {line_number}"
                )

            try:
                start = int(fields[1])
                end = int(info["END"])
            except ValueError:
                raise ValueError(
                    f"Invalid VCF coordinates in {path} at line {line_number}: {line}"
                ) from None

            # Canvas templates deliberately retain POS=0.
            if not 0 <= start < end:
                raise ValueError(
                    f"Invalid VCF coordinates in {path} at line {line_number}: {line}"
                )

            format_fields = fields[8].split(":")
            sample_fields = fields[9].split(":")

            if (
                len(format_fields) != len(sample_fields)
                or len(set(format_fields)) != len(format_fields)
            ):
                raise ValueError(
                    f"Invalid FORMAT or sample fields in {path} at line {line_number}"
                )

            sample = dict(zip(format_fields, sample_fields))

            if "CN" not in sample:
                raise ValueError(
                    f"Missing CN field in {path} at line {line_number}"
                )

            try:
                copy_number = int(sample["CN"])
            except ValueError:
                raise ValueError(
                    f"Invalid copy number in {path} at line {line_number}: {sample['CN']}"
                ) from None

            if copy_number < 0:
                raise ValueError(
                    f"Invalid copy number in {path} at line {line_number}: {copy_number}"
                )

            coordinates = (chromosome, start, end)

            if coordinates in records:
                raise ValueError(
                    f"Duplicate ploidy interval in {path} at line {line_number}: {line}"
                )

            records[coordinates] = copy_number

    if not header_found:
        raise ValueError(f"Missing VCF column header in {path}")

    if not records:
        raise ValueError(f"No ploidy records found in {path}")

    return records


def compare_vcfs(original_path, generated_path, sex, normalize_names):
    """Compare ploidy records for one sex."""
    original = read_vcf(original_path, normalize_names)
    generated = read_vcf(generated_path, normalize_names)

    identical_files = original_path.read_bytes() == generated_path.read_bytes()

    original_coordinates = set(original)
    generated_coordinates = set(generated)

    shared_coordinates = original_coordinates & generated_coordinates
    original_only = original_coordinates - generated_coordinates
    generated_only = generated_coordinates - original_coordinates

    matching = {
        coordinates
        for coordinates in shared_coordinates
        if original[coordinates] == generated[coordinates]
    }

    copy_number_differences = shared_coordinates - matching

    if identical_files:
        status = "IDENTICAL"
    elif not original_only and not generated_only and not copy_number_differences:
        status = "EQUIVALENT"
    else:
        status = "DIFFERENT"

    differences = []

    for coordinates in sorted(original_only):
        differences.append([
            sex,
            *coordinates,
            original[coordinates],
            "",
            "ORIGINAL_ONLY"
        ])

    for coordinates in sorted(generated_only):
        differences.append([
            sex,
            *coordinates,
            "",
            generated[coordinates],
            "GENERATED_ONLY"
        ])

    for coordinates in sorted(copy_number_differences):
        differences.append([
            sex,
            *coordinates,
            original[coordinates],
            generated[coordinates],
            "COPY_NUMBER_DIFFERENCE"
        ])

    differences.sort(
        key=lambda row: (row[1], row[2], row[3])
    )

    summary = {
        "original_records": len(original),
        "generated_records": len(generated),
        "shared_coordinates": len(shared_coordinates),
        "matching_records": len(matching),
        "original_only": len(original_only),
        "generated_only": len(generated_only),
        "copy_number_differences": len(copy_number_differences),
        "identical_files": identical_files,
        "status": status
    }

    return summary, differences


def write_differences(path, differences):
    """Write individual ploidy record differences."""
    with path.open("w", newline="") as handle:
        writer = csv.writer(
            handle,
            delimiter="\\t",
            lineterminator="\\n"
        )

        writer.writerow([
            "sex",
            "contig",
            "start",
            "end",
            "original_cn",
            "generated_cn",
            "difference_type"
        ])

        writer.writerows(differences)


def write_report(path, summaries, normalize_names):
    """Write a human-readable ploidy comparison report."""
    with path.open("w") as handle:
        handle.write("=== Canvas reference ploidy comparison ===\\n\\n")
        handle.write("Original templates: ${meta.id}\\n")
        handle.write("Generated reference: ${meta2.id}\\n")
        handle.write(f"Chromosome name normalisation: {normalize_names}\\n")
        handle.write("Historical Canvas coordinates retained without correction\\n")
        handle.write("Comparison based on explicit interval coordinates and copy numbers\\n\\n")

        for sex, summary in summaries.items():
            handle.write(f"=== {sex.upper()} ===\\n\\n")

            handle.write(
                f"Original records:          {summary['original_records']}\\n"
            )
            handle.write(
                f"Generated records:         {summary['generated_records']}\\n"
            )
            handle.write(
                f"Shared coordinates:        {summary['shared_coordinates']}\\n"
            )
            handle.write(
                f"Matching records:          {summary['matching_records']}\\n"
            )
            handle.write(
                f"Original only:             {summary['original_only']}\\n"
            )
            handle.write(
                f"Generated only:            {summary['generated_only']}\\n"
            )
            handle.write(
                f"Copy number differences:   {summary['copy_number_differences']}\\n"
            )
            handle.write(
                f"Identical files:           {summary['identical_files']}\\n"
            )
            handle.write(
                f"Status:                    {summary['status']}\\n\\n"
            )


def write_multiqc(path, prefix, summaries, normalize_names):
    """Write MultiQC custom content with one row per sex."""
    data = {}

    for sex, summary in summaries.items():
        data[f"{prefix}_{sex}"] = {
            "sex": sex,
            "normalized_names": normalize_names,
            **summary
        }

    multiqc = {
        "id": "ploidycompare_table",
        "section_name": "Reference ploidy comparison",
        "description": (
            "Comparison of generated Canvas reference ploidy VCFs "
            "against nf-core reference templates."
        ),
        "plot_type": "table",
        "pconfig": {
            "id": "ploidycompare_table",
            "title": "Reference ploidy comparison"
        },
        "data": data
    }

    with path.open("w") as handle:
        json.dump(multiqc, handle, indent=4)
        handle.write("\\n")


def main():
    prefix = "${prefix}"
    normalize_names = "${normalize_names}" == "true"

    summaries = {}
    differences = []

    for sex in ("male", "female"):
        original_path = Path(f"original_{sex}.vcf")
        generated_path = Path(f"generated_{sex}.vcf")

        for path in (original_path, generated_path):
            if not path.is_file() or not path.stat().st_size:
                raise ValueError(f"Missing or empty input file: {path}")

        summary, sex_differences = compare_vcfs(
            original_path,
            generated_path,
            sex,
            normalize_names
        )

        summaries[sex] = summary
        differences.extend(sex_differences)

    write_differences(
        Path(f"{prefix}.ploidy_differences.tsv"),
        differences
    )

    write_report(
        Path(f"{prefix}.ploidy_comparison.txt"),
        summaries,
        normalize_names
    )

    write_multiqc(
        Path(f"{prefix}.ploidy_comparison_mqc.json"),
        prefix,
        summaries,
        normalize_names
    )

    with open("versions.yml", "w") as versions:
        versions.write(
            '"${task.process}":\\n'
            f"    python: {platform.python_version()}\\n"
        )

    for sex, summary in summaries.items():
        print(f"{sex}: {summary['status']}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, csv.Error) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(2)
