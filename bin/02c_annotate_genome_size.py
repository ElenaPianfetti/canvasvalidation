import argparse
import os
import tempfile
import xml.etree.ElementTree as ET

parser = argparse.ArgumentParser(description="Annotate Canvas GenomeSize.xml")
parser.add_argument("--input", help="Path to original GenomeSize.xml", required=True)
parser.add_argument("--output", help="Path to annotated XML", required=True)
parser.add_argument("--build", choices=["GRCh37", "GRCh38"])
parser.add_argument("--no-build", action="store_true", help="Do not add the build attribute")
parser.add_argument("--no-species", action="store_true", help="Do not add the species attribute")

args = parser.parse_args()

if not args.no_build and args.build is None:
    parser.error("--build is required unless --no-build is specified")

if args.no_build and args.build is not None:
    parser.error("--build and --no-build are mutually exclusive")
args = parser.parse_args()

if os.path.realpath(args.input) == os.path.realpath(args.output):
    parser.error("Input and output must be different files")

SPECIES = "Homo_sapiens"

autosomes = {str(i) for i in range(1, 23)}
allosomes = {"X", "Y"}
mitochondria = {"M", "MT"}

tree = ET.parse(args.input)
root = tree.getroot()

counts = {}

for chromosome in root.iter("chromosome"):
    name = chromosome.get("contigName", "")

    # Normalize names: chr1 -> 1, chrX -> X, chrMT -> MT
    canonical = name[3:] if name.startswith("chr") else name

    if canonical in autosomes:
        chrom_type = "Autosome"
    elif canonical in allosomes:
        chrom_type = "Allosome"
    elif canonical in mitochondria:
        chrom_type = "Mitochondria"
    else:
        chrom_type = "Unknown"

    if not args.no_build:
        chromosome.set("build", args.build)

    if not args.no_species:
        chromosome.set("species", SPECIES)
    chromosome.set("type", chrom_type)

    counts[chrom_type] = counts.get(chrom_type, 0) + 1

# Write atomically to avoid leaving a partially written XML
output_dir = os.path.dirname(os.path.abspath(args.output))

fd, temp_path = tempfile.mkstemp(suffix=".xml", dir=output_dir)
os.close(fd)

try:
    tree.write(temp_path, encoding="utf-8", xml_declaration=True)
    os.replace(temp_path, args.output)
finally:
    if os.path.exists(temp_path):
        os.unlink(temp_path)

print(f"Annotated: {args.output}")

for chrom_type, count in sorted(counts.items()):
    print(f"  {chrom_type}: {count}")