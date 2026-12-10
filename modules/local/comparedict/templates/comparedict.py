
#!/usr/bin/env python3

import csv
import json
import platform
import re
from pathlib import Path


def canonical_name(name):
    bare = name.removeprefix("chr")

    if bare in {str(i) for i in range(1, 23)} | {"X", "Y"}:
        return bare
    if bare in {"M", "MT"}:
        return "MT"

    return name


def load_dict(path, normalize_names=False):
    checksums = {}

    with path.open() as handle:
        for line in handle:
            fields = line.rstrip("\\n").split("\\t")

            if fields[0] != "@SQ":
                continue

            name = None
            checksum = None

            for field in fields[1:]:
                if field.startswith("SN:"):
                    name = field[3:]
                elif field.startswith("M5:"):
                    checksum = field[3:]

            if not name or not checksum:
                raise ValueError(f"Missing SN or M5 field in {path}: {name}")

            if not re.fullmatch("[0-9a-fA-F]{32}", checksum):
                raise ValueError(f"Invalid MD5 checksum in {path}: {name}")

            key = canonical_name(name) if normalize_names else name

            if key in checksums:
                raise ValueError(f"Duplicate contig key {key} in {path}")

            checksums[key] = checksum

    if not checksums:
        raise ValueError(f"No sequence entries in {path}")

    return checksums


def compare_dict(original, candidate):
    original_shared = [key for key in original if key in candidate]
    candidate_shared = [key for key in candidate if key in original]

    original_only = [key for key in original if key not in candidate]
    candidate_only = [key for key in candidate if key not in original]

    md5_mismatches = [
        key for key in original_shared
        if original[key] != candidate[key]
    ]

    original_positions = {
        key: i for i, key in enumerate(original_shared, start=1)
    }
    candidate_positions = {
        key: i for i, key in enumerate(candidate_shared, start=1)
    }

    order_mismatches = [
        key for key in original_shared
        if original_positions[key] != candidate_positions[key]
    ]

    order_match = original_shared == candidate_shared

    match = (
        not original_only
        and not candidate_only
        and not md5_mismatches
        and order_match
    )

    summary = {
        "original_contigs": len(original),
        "candidate_contigs": len(candidate),
        "shared_contigs": len(original_shared),
        "original_only": len(original_only),
        "candidate_only": len(candidate_only),
        "matching_md5": len(original_shared) - len(md5_mismatches),
        "different_md5": len(md5_mismatches),
        "shared_order_matches": "Yes" if order_match else "No",
        "status": "MATCH" if match else "DIFFERENT",
        "shared_sequences_match": (
            "NA" if not original_shared
            else "No" if md5_mismatches
            else "Yes"
        ),
    }

    differences = []

    for key in original_only:
        differences.append([
            key, original[key], "NA",
            "NA", "NA", "ORIGINAL_ONLY"
        ])

    for key in candidate_only:
        differences.append([
            key, "NA", candidate[key],
            "NA", "NA", "CANDIDATE_ONLY"
        ])

    for key in md5_mismatches:
        differences.append([
            key, original[key], candidate[key],
            original_positions[key], candidate_positions[key],
            "MD5_MISMATCH"
        ])

    for key in order_mismatches:
        differences.append([
            key, original[key], candidate[key],
            original_positions[key], candidate_positions[key],
            "ORDER_MISMATCH"
        ])

    return summary, differences


def main():
    normalize_names = ${normalize_names}

    original = load_dict(Path("${original_dict}"), normalize_names)
    candidate = load_dict(Path("${candidate_dict}"), normalize_names)

    summary, differences = compare_dict(original, candidate)

    report = {
        "id": "comparedict",
        "section_name": "Sequence dictionary comparison",
        "description": "Comparison of reference genome per-contig MD5 checksums.",
        "plot_type": "table",
        "pconfig": {
            "id": "comparedict_table",
            "col1_header": "Comparison",
        },
        "data": {
            "${prefix}": summary,
        },
    }

    with open("${prefix}.dict_mqc.json", "w") as handle:
        json.dump(report, handle, indent=4)
        handle.write("\\n")

    with open("${prefix}.dict_differences.tsv", "w", newline="") as handle:
        writer = csv.writer(
            handle, delimiter="\\t", lineterminator="\\n"
        )

        writer.writerow([
            "contig",
            "original_md5",
            "candidate_md5",
            "original_shared_position",
            "candidate_shared_position",
            "difference",
        ])

        writer.writerows(differences)

    with open("versions.yml", "w") as handle:
        handle.write(
            '"${task.process}":\\n'
            f'    python: {platform.python_version()}\\n'
        )


if __name__ == "__main__":
    main()
