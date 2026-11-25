import argparse
import csv
from pathlib import Path


HEADER = """##fileformat=VCFv4.1
##INFO=<ID=END,Number=1,Type=Integer,Description="End position of the variant described in this record">
##FORMAT=<ID=CN,Number=1,Type=Integer,Description="Copy number genotype for imprecise events">
#CHROM\tPOS\tID\tREF\tALT\tQUAL\tFILTER\tINFO\tFORMAT\tSAMPLE
"""


def read_fai(path):
    lengths = {}

    with open(path) as handle:
        for line in handle:
            fields = line.rstrip("\n").split("\t")
            lengths[fields[0]] = int(fields[1])

    return lengths


def find_chromosome(lengths, chromosome):
    for name in (chromosome, f"chr{chromosome}"):
        if name in lengths:
            return name

    raise ValueError(f"Chromosome {chromosome} not found in FASTA index")


def read_par(path, chromosome):
    intervals = []

    with open(path) as handle:
        reader = csv.DictReader(handle, delimiter="\t")

        for row in reader:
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
            handle.write(
                f"{chromosome}\t{start}\t.\tN\t<CNV>\t."
                f"\tPASS\tEND={end}\tCN\t{cn}\n"
            )


def main():
    parser = argparse.ArgumentParser(description="Generate Canvas male and female ploidy VCFs")

    parser.add_argument("fai", type=Path)
    parser.add_argument("par", type=Path)
    parser.add_argument("output_name")

    args = parser.parse_args()

    lengths = read_fai(args.fai)

    chr_x = find_chromosome(lengths, "X")
    chr_y = find_chromosome(lengths, "Y")

    par_x = read_par(args.par, "X")

    if not par_x:
        raise ValueError("No chromosome X PAR intervals found")

    male_records = [
        (chr_x, start, end, 1)
        for start, end in non_par_intervals(par_x, lengths[chr_x])
    ]

    male_records.append((chr_y, 0, lengths[chr_y], 1))

    female_records = [(chr_y, 0, lengths[chr_y], 0)]

    outdir = Path("results/ploidy_creation") / args.output_name
    outdir.mkdir(parents=True, exist_ok=True)

    write_vcf(outdir / "ploidy_male.vcf", male_records)
    write_vcf(outdir / "ploidy_female.vcf", female_records)

    print(f"Chromosome X length: {lengths[chr_x]}")
    print(f"Chromosome Y length: {lengths[chr_y]}")
    print(f"Chromosome X PAR intervals: {len(par_x)}")
    print(f"Male VCF records: {len(male_records)}")
    print(f"Female VCF records: {len(female_records)}")
    print(f"Output directory: {outdir}")


if __name__ == "__main__":
    main()