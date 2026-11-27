import argparse
import sys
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
                raise ValueError(f"Duplicate normalized contigName '{name}' in {path}")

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

            difference = (name, field, reference_value, generated_value)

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


def print_differences(title, differences):
    print(f"\n=== {title} ({len(differences)}) ===")

    if not differences:
        print("None")
        return

    headers = ("Contig", "Attribute", "Reference", "Generated")
    rows = [headers, *differences]

    widths = [
        max(len(str(value)) for value in column)
        for column in zip(*rows)
    ]

    for row in rows:
        print(f"{'  '.join(f'{str(value):<{width}}' for value, width in zip(row, widths))}")

def main():
    parser = argparse.ArgumentParser(description="Compare two Canvas GenomeSize.xml files.")
    parser.add_argument("--reference", type=Path, required=True, help="Reference XML file")
    parser.add_argument("--generated", type=Path, required=True, help="Generated XML file")
    parser.add_argument(
        "--normalize-contig-names",
        action="store_true",
        help="Normalize canonical chromosome names across UCSC and GRCh reference conventions"
    )
    args = parser.parse_args()

    try:
        if args.normalize_contig_names:
            print("Chromosome name normalization enabled")
        normalize_names = args.normalize_contig_names
        reference = load_chromosomes(args.reference, normalize_names)
        generated = load_chromosomes(args.generated, normalize_names)
    except (OSError, ET.ParseError, ValueError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2

    results = compare_xml(reference, generated)

    print(f"Reference XML: {args.reference}")
    print(f"Generated XML: {args.generated}")
    print()

    print("=== SUMMARY ===")
    print(f"Reference contigs:      {len(reference)}")
    print(f"Generated contigs:      {len(generated)}")
    print(f"Matching contigs:       {results['matching']}")
    print(f"Missing contigs:        {len(results['missing'])}")
    print(f"Extra contigs:          {len(results['extra'])}")
    print(f"Sequence differences:   {len(results['sequence_diffs'])}")
    print(f"Annotation differences: {len(results['annotation_diffs'])}")

    if results["missing"]:
        print("\n=== MISSING CONTIGS ===")
        for name in results["missing"]:
            print(f"{name}")

    if results["extra"]:
        print("\n=== EXTRA CONTIGS ===")
        for name in results["extra"]:
            print(f"{name}")

    print_differences("SEQUENCE METADATA DIFFERENCES", results["sequence_diffs"])

    print_differences("ANNOTATION DIFFERENCES", results["annotation_diffs"])

    has_differences = (
        results["missing"]
        or results["extra"]
        or results["sequence_diffs"]
        or results["annotation_diffs"]
    )

    if has_differences:
        print("\nRESULT: DIFFERENT")
        return 1

    if args.normalize_contig_names:
        print("\nRESULT: MATCH AFTER NAME NORMALIZATION")
    else:
        print("\nRESULT: EXACT MATCH")
    return 0


if __name__ == "__main__":
    sys.exit(main())
