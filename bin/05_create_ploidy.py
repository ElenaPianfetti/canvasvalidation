import argparse
import sys
import csv
import re
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parents[1]
RESULTS_DIR = ROOT_DIR / "results"


HEADER = """##fileformat=VCFv4.1
##INFO=<ID=END,Number=1,Type=Integer,Description="End position of the variant described in this record">
##FORMAT=<ID=CN,Number=1,Type=Integer,Description="Copy number genotype for imprecise events">
#CHROM\tPOS\tID\tREF\tALT\tQUAL\tFILTER\tINFO\tFORMAT\tSAMPLE
"""


def read_fai(path):
    contig_lengths = {}

    with open(path) as handle:
        for line in handle:
            fields = line.rstrip("\n").split("\t")
            if len(fields) < 2 or not fields[0] or fields[0] in contig_lengths or not fields[1].isdigit():
                raise ValueError(f"Invalid or duplicate FASTA index entry in {path}: {line.strip()}")
            contig_lengths[fields[0]] = int(fields[1])

    return contig_lengths


def find_chromosome(contig_lengths, chromosome):
    for name in (chromosome, f"chr{chromosome}"):
        if name in contig_lengths:
            return name

    raise ValueError(f"Chromosome {chromosome} not found in FASTA index")


def read_par(path, chromosome):
    intervals = []

    with open(path) as handle:
        reader = csv.DictReader(handle, delimiter="\t")

        if not {"Chromosome", "Start", "Stop"}.issubset(reader.fieldnames or []):
            raise ValueError(f"Missing PAR columns in {path}")
        for row in reader:
            if any(row[field] is None for field in ("Chromosome", "Start", "Stop")):
                raise ValueError(f"Incomplete PAR row in {path}: {row}")
            if row["Chromosome"].removeprefix("chr") == chromosome:
                intervals.append((int(row["Start"]), int(row["Stop"])))

    return sorted(intervals)


def non_par_intervals(par_intervals, chromosome_length):
    previous_end = 0

    for start, end in par_intervals:
        if not previous_end < start < end <= chromosome_length:
            raise ValueError(f"Invalid PAR interval: {start}-{end}")

        yield previous_end, start
        previous_end = end

    if previous_end < chromosome_length:
        yield previous_end, chromosome_length


def write_vcf(path, records):
    with open(path, "w") as handle:
        handle.write(HEADER)

        for chromosome, start, end, cn in records:
            handle.write(f"{chromosome}\t{start}\t.\tN\t<CNV>\t.\tPASS\tEND={end}\tCN\t{cn}\n")


def main():
    parser = argparse.ArgumentParser(description="Generate Canvas male and female ploidy VCFs")

    parser.add_argument("fai", type=Path, help="Reference genome FASTA index")
    parser.add_argument("par", type=Path, help="PAR coordinates TSV")
    parser.add_argument("output_name", help="Output directory name under results/ploidy_creation")

    parser.add_argument("--force", action="store_true", help="Regenerate existing output")
    args = parser.parse_args()

    for path in (args.fai, args.par):
        if not path.is_file() or not path.stat().st_size:
            parser.error(f"Missing or empty input file: {path}")
    if not re.fullmatch(r"[A-Za-z0-9_-]+", args.output_name):
        parser.error(f"Invalid output directory name: {args.output_name}")

    out_dir = RESULTS_DIR / "ploidy_creation" / args.output_name
    outputs = [out_dir / "ploidy_male.vcf", out_dir / "ploidy_female.vcf"]
    if not args.force and all(path.is_file() and path.stat().st_size for path in outputs):
        print(f"Reusing existing ploidy VCFs: {out_dir}")
        return 0

    contig_lengths = read_fai(args.fai)

    chr_x = find_chromosome(contig_lengths, "X")
    chr_y = find_chromosome(contig_lengths, "Y")

    if min(contig_lengths[chr_x], contig_lengths[chr_y]) <= 0:
        raise ValueError("Chromosome X and Y lengths must be positive")

    par_x = read_par(args.par, "X")

    if not par_x:
        raise ValueError("No chromosome X PAR intervals found")

    male_records = [
        (chr_x, start, end, 1)
        for start, end in non_par_intervals(par_x, contig_lengths[chr_x])
    ]

    male_records.append((chr_y, 0, contig_lengths[chr_y], 1))

    female_records = [(chr_y, 0, contig_lengths[chr_y], 0)]

    out_dir.mkdir(parents=True, exist_ok=True)

    write_vcf(out_dir / "ploidy_male.vcf", male_records)
    write_vcf(out_dir / "ploidy_female.vcf", female_records)

    print(f"Chromosome X length: {contig_lengths[chr_x]}")
    print(f"Chromosome Y length: {contig_lengths[chr_y]}")
    print(f"Chromosome X PAR intervals: {len(par_x)}")
    print(f"Male VCF records: {len(male_records)}")
    print(f"Female VCF records: {len(female_records)}")
    print(f"Output directory: {out_dir}")


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, csv.Error) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(2)
