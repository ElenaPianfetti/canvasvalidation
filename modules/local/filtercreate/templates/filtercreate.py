#!/usr/bin/env python3
"""Generate a Canvas exclusion filter from GRC modelled regions."""

import platform
import sys
from pathlib import Path


def main():
    all_regions = "${all_regions}" == "true"
    output = Path("${output_name}")

    intervals = []

    with open("modelled_regions.tsv") as handle:
        for line_number, line in enumerate(handle, start=1):
            fields = line.rstrip("\\r\\n").split("\\t")
            region = fields[0]

            if region.startswith("CEN"):
                category = "centromere"
            elif region.startswith("HET") and all_regions:
                category = "heterochromatin"
            else:
                continue

            if len(fields) < 4:
                raise ValueError(f"Invalid modelled region at line {line_number}: {line.strip()}")

            chromosome, start, end = fields[1:4]

            if not chromosome or not start.isdecimal() or not end.isdecimal() or int(start) >= int(end):
                raise ValueError(f"Invalid modelled region at line {line_number}: {line.strip()}")

            # Preserve the historical Illumina coordinate convention.
            # Do not convert the GRC start coordinate to zero-based BED.
            intervals.append(f"chr{chromosome}\\t{start}\\t{end}\\t{category}\\n")

    if not intervals:
        raise ValueError("No filter intervals generated from modelled_regions.tsv")

    temporary_output = output.with_suffix(".bed.part")
    temporary_output.write_text("".join(intervals))
    temporary_output.replace(output)

    print(f"Output written to {output}")
    print(f"Intervals generated: {len(intervals)}")

    with open("versions.yml", "w") as versions:
        versions.write(
            '"${task.process}":\\n'
            f"    python: {platform.python_version()}\\n"
        )


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(2)
