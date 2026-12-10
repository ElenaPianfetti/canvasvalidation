#!/usr/bin/env python3

import platform
import xml.etree.ElementTree as ET


SPECIES = "Homo_sapiens"
AUTOSOMES = {str(i) for i in range(1, 23)}
ALLOSOMES = {"X", "Y"}
MITOCHONDRIA = {"M", "MT"}


def main():
    tree = ET.parse("input.xml")
    root = tree.getroot()

    reference_types = {}

    for chromosome in ET.parse("reference.xml").getroot().iter("chromosome"):
        name = chromosome.get("contigName")
        length = chromosome.get("totalBases")
        chromosome_type = chromosome.get("type")

        if not name or not length or not chromosome_type:
            raise ValueError(
                "Missing contigName, totalBases or type in reference.xml"
            )

        key = (name, int(length))

        if key in reference_types:
            raise ValueError(
                f"Duplicate reference contig: {name} ({length} bases)"
            )

        reference_types[key] = chromosome_type

    if not reference_types:
        raise ValueError("No chromosome entries found in reference.xml")

    counts = {}

    for chromosome in root.iter("chromosome"):
        name = chromosome.get("contigName", "")

        if not name:
            raise ValueError("Chromosome without contigName in input.xml")

        # Normalize primary chromosome names.
        canonical = name[3:] if name.startswith("chr") else name

        if canonical in AUTOSOMES:
            chromosome_type = "Autosome"

        elif canonical in ALLOSOMES:
            chromosome_type = "Allosome"

        elif canonical in MITOCHONDRIA:
            chromosome_type = "Mitochondria"

        else:
            length = chromosome.get("totalBases")

            if length is None:
                raise ValueError(f"Missing totalBases for {name}")

            chromosome_type = reference_types.get(
                (name, int(length)), "Unknown"
            )

        chromosome.set("build", "${meta.assembly}")
        chromosome.set("species", SPECIES)
        chromosome.set("type", chromosome_type)

        counts[chromosome_type] = counts.get(chromosome_type, 0) + 1

    if not counts:
        raise ValueError("No chromosome entries found in input.xml")

    tree.write(
        "GenomeSize.xml",
        encoding="utf-8",
        xml_declaration=True
    )

    print("Annotated: GenomeSize.xml")

    for chromosome_type, count in sorted(counts.items()):
        print(f"  {chromosome_type}: {count}")

    with open("versions.yml", "w") as versions:
        versions.write(
            '"${task.process}":\\n'
            f"    python: {platform.python_version()}\\n"
        )


if __name__ == "__main__":
    main()
