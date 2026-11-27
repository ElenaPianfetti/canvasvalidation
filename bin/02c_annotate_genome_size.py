import argparse
import sys
import os
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path


SPECIES = "Homo_sapiens"
AUTOSOMES = {str(i) for i in range(1, 23)}
ALLOSOMES = {"X", "Y"}
MITOCHONDRIA = {"M", "MT"}


def main():
    parser = argparse.ArgumentParser(description="Annotate Canvas GenomeSize.xml")
    parser.add_argument("--input", type=Path, help="Path to original GenomeSize.xml", required=True)
    parser.add_argument("--output", type=Path, help="Path to annotated XML", required=True)
    parser.add_argument("--reference", type=Path, help="Reference GenomeSize.xml for non-primary contig classifications")
    parser.add_argument("--build", choices=["GRCh37", "GRCh38"], help="Assembly build; required unless --no-build is specified")
    parser.add_argument("--no-build", action="store_true", help="Do not add the build attribute")
    parser.add_argument("--no-species", action="store_true", help="Do not add the species attribute")

    parser.add_argument("--force", action="store_true", help="Regenerate existing output")
    args = parser.parse_args()

    if not args.no_build and args.build is None:
        parser.error("--build is required unless --no-build is specified")

    if args.no_build and args.build is not None:
        parser.error("--build and --no-build are mutually exclusive")

    if args.input.resolve() == args.output.resolve():
        parser.error("Input and output must be different files")

    if not args.input.is_file() or not args.input.stat().st_size:
        parser.error(f"Missing or empty XML file: {args.input}")

    input_mtime = args.input.stat().st_mtime_ns
    if args.reference is not None:
        if args.reference.resolve() == args.output.resolve():
            parser.error("Reference and output must be different files")
        if not args.reference.is_file() or not args.reference.stat().st_size:
            parser.error(f"Missing or empty reference XML file: {args.reference}")
        input_mtime = max(input_mtime, args.reference.stat().st_mtime_ns)

    if not args.force and args.output.is_file() and args.output.stat().st_size and args.output.stat().st_mtime_ns >= input_mtime:
        print(f"Reusing existing: {args.output}")
        return 0

    tree = ET.parse(args.input)
    root = tree.getroot()

    reference_types = {}
    if args.reference is not None:
        for chromosome in ET.parse(args.reference).getroot().iter("chromosome"):
            name = chromosome.get("contigName")
            length = chromosome.get("totalBases")
            chromosome_type = chromosome.get("type")
            if not name or not length or not chromosome_type:
                raise ValueError(f"Missing contigName, totalBases or type in {args.reference}")
            key = (name, int(length))
            if key in reference_types:
                raise ValueError(f"Duplicate reference contig: {name} ({length} bases)")
            reference_types[key] = chromosome_type
        if not reference_types:
            raise ValueError(f"No chromosome entries found in {args.reference}")

    counts = {}

    for chromosome in root.iter("chromosome"):
        name = chromosome.get("contigName", "")
        if not name:
            raise ValueError(f"Chromosome without contigName in {args.input}")

        # Normalize names: chr1 -> 1, chrX -> X, chrMT -> MT
        canonical = name[3:] if name.startswith("chr") else name

        if canonical in AUTOSOMES:
            chromosome_type = "Autosome"
        elif canonical in ALLOSOMES:
            chromosome_type = "Allosome"
        elif canonical in MITOCHONDRIA:
            chromosome_type = "Mitochondria"
        else:
            length = chromosome.get("totalBases")
            if args.reference is not None and length is None:
                raise ValueError(f"Missing totalBases for {name} in {args.input}")
            chromosome_type = reference_types.get((name, int(length)), "Unknown") if args.reference is not None else "Unknown"

        if not args.no_build:
            chromosome.set("build", args.build)

        if not args.no_species:
            chromosome.set("species", SPECIES)
        chromosome.set("type", chromosome_type)

        counts[chromosome_type] = counts.get(chromosome_type, 0) + 1

    if not counts:
        raise ValueError(f"No chromosome entries found in {args.input}")

    # Write atomically to avoid leaving a partially written XML
    output_dir = args.output.resolve().parent

    fd, temp_path = tempfile.mkstemp(suffix=".xml", dir=output_dir)
    os.close(fd)

    try:
        tree.write(temp_path, encoding="utf-8", xml_declaration=True)
        os.replace(temp_path, args.output)
    finally:
        Path(temp_path).unlink(missing_ok=True)

    print(f"Annotated: {args.output}")

    for chromosome_type, count in sorted(counts.items()):
        print(f"  {chromosome_type}: {count}")


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, ET.ParseError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(2)
