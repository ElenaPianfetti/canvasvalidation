import argparse
import re
import subprocess
import sys
from pathlib import Path

parser = argparse.ArgumentParser(description="Compare Canvas kmer.fa sequences and case annotations")

parser.add_argument("kmer1", help="Downloaded kmer.fa")
parser.add_argument("kmer2", help="Generated kmer.fa")
parser.add_argument("--max-diffs", type=int, default=5, help="Maximum number of differing positions to print per contig (default: 5)")

group = parser.add_mutually_exclusive_group()
group.add_argument("--all-contigs", action="store_true", help="Compare all contigs, including ALT/decoy/random")
group.add_argument("--other-contigs", action="store_true",help="Compare only nonprimary contigs")

args = parser.parse_args()

if args.max_diffs < 0:
    parser.error("--max-diffs must be >= 0")


def get_contigs(fasta):
    """Read contig names and lengths from the FASTA index."""
    contigs = {}

    path = Path(fasta)
    index = Path(fasta + ".fai")
    if not path.is_file():
        raise FileNotFoundError(f"FASTA not found: {fasta}")
    if not index.exists() or index.stat().st_mtime < path.stat().st_mtime:
        print("Fasta index missing, running samtools faidx")
        subprocess.run(["samtools", "faidx", fasta], check=True)
    with index.open() as handle:
        for line in handle:
            fields = line.rstrip("\n").split("\t")
            contigs[fields[0]] = int(fields[1])

    return contigs


def is_primary(name):
    """Identify canonical autosomes, allosomes and mitochondria."""
    canonical = name[3:] if name.startswith("chr") else name

    return (
        canonical in {"X", "Y", "M", "MT"}
        or bool(re.fullmatch(r"(?:[1-9]|1[0-9]|2[0-2])", canonical))
    )


def get_sequence(fasta, chromosome):
    """Extract one contig using samtools faidx."""
    result = subprocess.run(
        ["samtools", "faidx", fasta, chromosome],
        check=True,
        capture_output=True,
        text=True
    )

    return "".join(result.stdout.splitlines()[1:])

def selected(name):
    return args.all_contigs or (not is_primary(name) if args.other_contigs else is_primary(name))


def main():
    # Read FASTA indexes
    contigs1 = get_contigs(args.kmer1)
    contigs2 = get_contigs(args.kmer2)

    # Check contig sets
    missing_in_2 = set(contigs1) - set(contigs2)
    missing_in_1 = set(contigs2) - set(contigs1)

    if missing_in_1 or missing_in_2:
        print("WARNING: Contig sets differ")

        for chrom in sorted(missing_in_1):
            print(f"  Only in second FASTA: {chrom}")

        for chrom in sorted(missing_in_2):
            print(f"  Only in first FASTA: {chrom}")

    # Preserve the order of the first FASTA
    chromosomes = [chrom for chrom in contigs1 if chrom in contigs2]

    # Select chromosome group
    if args.other_contigs:
        chromosomes = [chrom for chrom in chromosomes if not is_primary(chrom)]
    elif not args.all_contigs:
        chromosomes = [chrom for chrom in chromosomes if is_primary(chrom)]

    if not chromosomes:
        raise ValueError("No shared contigs selected for comparison")

    print(f"Comparing {len(chromosomes)} contigs\n")

    # Global counters
    total_base_diffs = 0
    total_downloaded_unique = 0
    total_generated_unique = 0
    matching_contigs = 0

    for chrom in chromosomes:

        # Validate chromosome length
        if contigs1[chrom] != contigs2[chrom]:
            raise ValueError(f"Length mismatch for {chrom}: {contigs1[chrom]} vs {contigs2[chrom]}")

        seq1 = get_sequence(args.kmer1, chrom)
        seq2 = get_sequence(args.kmer2, chrom)

        if len(seq1) != contigs1[chrom] or len(seq2) != contigs2[chrom]:
            raise ValueError(f"Extracted sequence length differs from index for {chrom}")

        base_diffs = 0
        downloaded_unique = 0
        generated_unique = 0
        shown = 0

        if seq1 != seq2 and args.max_diffs:
            print(f"{'Position':<32}  {'Downloaded':^10}  {'Generated':^10}  Difference")

        for i, (a, b) in enumerate(zip(seq1, seq2), start=1):

            if a.upper() != b.upper():
                base_diffs += 1

                if shown < args.max_diffs:
                    print(f"{chrom + ':' + str(i):<32}  {a:^10}  {b:^10}  BASE DIFFERENCE")
                    shown += 1

            elif a.isupper() and b.islower():
                downloaded_unique += 1

                if shown < args.max_diffs:
                    print(f"{chrom + ':' + str(i):<32}  {a:^10}  {b:^10}  CASE DIFFERENCE")
                    shown += 1

            elif a.islower() and b.isupper():
                generated_unique += 1

                if shown < args.max_diffs:
                    print(f"{chrom + ':' + str(i):<32}  {a:^10}  {b:^10}  CASE DIFFERENCE")
                    shown += 1

        total_base_diffs += base_diffs
        total_downloaded_unique += downloaded_unique
        total_generated_unique += generated_unique

        case_diffs = downloaded_unique + generated_unique

        if base_diffs == 0 and case_diffs == 0:
            matching_contigs += 1
            print(f"PASS: {chrom} matches")

        else:
            print(f"\nChromosome: {chrom}")
            print(f"{'Length:':<46}  {len(seq1):,}")
            print(f"{'Nucleotide differences:':<46}  {base_diffs:,}")
            print(f"{'Downloaded unique, generated non-unique:':<46}  {downloaded_unique:,}")
            print(f"{'Downloaded non-unique, generated unique:':<46}  {generated_unique:,}")
            print(f"{'Total case differences:':<46}  {case_diffs:,}")
            print(f"Case disagreement: {case_diffs / len(seq1) * 100 if seq1 else 0:.4f}%")

        print()


    # Overall summary
    print("=" * 60)
    print("FINAL SUMMARY")
    print("=" * 60)

    print(f"{'Contigs compared:':<46}  {len(chromosomes)}")
    print(f"{'Matching contigs:':<46}  {matching_contigs}")
    print(f"{'Contigs with differences:':<46}  {len(chromosomes) - matching_contigs}")
    print(f"{'Total nucleotide differences:':<46}  {total_base_diffs:,}")
    print(f"{'Total downloaded unique, generated non-unique:':<46}  {total_downloaded_unique:,}")
    print(f"{'Total downloaded non-unique, generated unique:':<46}  {total_generated_unique:,}")
    print(f"{'Total case differences:':<46}  {total_downloaded_unique + total_generated_unique:,}")

    return int(bool(total_base_diffs or total_downloaded_unique or total_generated_unique or any(selected(c) for c in missing_in_1 | missing_in_2)))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(2)