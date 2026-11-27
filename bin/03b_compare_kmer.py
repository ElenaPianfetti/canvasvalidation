import argparse
import re
import subprocess
import sys
from pathlib import Path

def get_contigs(fasta):
    """Read contig names and lengths from the FASTA index."""
    contigs = {}

    path = Path(fasta)
    index = Path(f"{fasta}.fai")
    if not path.is_file() or not path.stat().st_size:
        raise FileNotFoundError(f"Missing or empty FASTA: {fasta}")
    if not index.is_file() or not index.stat().st_size or index.stat().st_mtime < path.stat().st_mtime:
        print("Fasta index missing, running samtools faidx", file=sys.stderr)
        subprocess.run(["samtools", "faidx", fasta], check=True)
    with index.open() as handle:
        for line in handle:
            fields = line.rstrip("\n").split("\t")
            if len(fields) < 2 or not fields[0] or fields[0] in contigs or not fields[1].isdigit():
                raise ValueError(f"Invalid or duplicate FASTA index entry in {index}: {line.strip()}")
            contigs[fields[0]] = int(fields[1])

    if not contigs:
        raise ValueError(f"No contigs found in {index}")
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
    result = subprocess.run(["samtools", "faidx", fasta, chromosome], check=True, capture_output=True, text=True)

    return "".join(result.stdout.splitlines()[1:])

def selected(name, args):
    return args.all_contigs or (not is_primary(name) if args.other_contigs else is_primary(name))


def main():
    parser = argparse.ArgumentParser(description="Compare Canvas kmer.fa sequences and case annotations (primary contigs by default)")

    parser.add_argument("reference", type=Path, help="Reference k-mer FASTA")
    parser.add_argument("generated", type=Path, help="Generated kmer.fa")
    parser.add_argument("--max-diffs", type=int, default=5, help="Maximum number of differing positions to print per contig (default: 5)")

    group = parser.add_mutually_exclusive_group()
    group.add_argument("--all-contigs", action="store_true", help="Compare all contigs, including ALT/decoy/random")
    group.add_argument("--other-contigs", action="store_true", help="Compare only nonprimary contigs")

    args = parser.parse_args()

    if args.max_diffs < 0:
        parser.error("--max-diffs must be >= 0")

    # Read FASTA indexes
    reference_contigs = get_contigs(args.reference)
    generated_contigs = get_contigs(args.generated)

    # Check contig sets
    missing_in_2 = set(reference_contigs) - set(generated_contigs)
    missing_in_1 = set(generated_contigs) - set(reference_contigs)

    if missing_in_1 or missing_in_2:
        print("WARNING: Contig sets differ")

        for chromosome in sorted(missing_in_1):
            print(f"  Only in second FASTA: {chromosome}")

        for chromosome in sorted(missing_in_2):
            print(f"  Only in first FASTA: {chromosome}")

    # Preserve the order of the first FASTA
    chromosomes = [chromosome for chromosome in reference_contigs if chromosome in generated_contigs]

    # Select chromosome group
    if args.other_contigs:
        chromosomes = [chromosome for chromosome in chromosomes if not is_primary(chromosome)]
    elif not args.all_contigs:
        chromosomes = [chromosome for chromosome in chromosomes if is_primary(chromosome)]

    if not chromosomes:
        raise ValueError("No shared contigs selected for comparison")

    print(f"Comparing {len(chromosomes)} contigs\n")

    # Global counters
    total_base_diffs = 0
    total_downloaded_unique = 0
    total_generated_unique = 0
    matching_contigs = 0

    for chromosome in chromosomes:

        # Validate chromosome length
        if reference_contigs[chromosome] != generated_contigs[chromosome]:
            raise ValueError(f"Length mismatch for {chromosome}: {reference_contigs[chromosome]} vs {generated_contigs[chromosome]}")

        reference_sequence = get_sequence(args.reference, chromosome)
        generated_sequence = get_sequence(args.generated, chromosome)

        if len(reference_sequence) != reference_contigs[chromosome] or len(generated_sequence) != generated_contigs[chromosome]:
            raise ValueError(f"Extracted sequence length differs from index for {chromosome}")

        base_diffs = 0
        downloaded_unique = 0
        generated_unique = 0
        shown = 0

        if reference_sequence != generated_sequence and args.max_diffs:
            print(f"{'Position':<32}  {'Downloaded':^10}  {'Generated':^10}  Difference")

        for position, (reference_base, generated_base) in enumerate(zip(reference_sequence, generated_sequence), start=1):

            if reference_base.upper() != generated_base.upper():
                base_diffs += 1

                if shown < args.max_diffs:
                    print(f"{f'{chromosome}:{position}':<32}  {reference_base:^10}  {generated_base:^10}  BASE DIFFERENCE")
                    shown += 1

            elif reference_base.isupper() and generated_base.islower():
                downloaded_unique += 1

                if shown < args.max_diffs:
                    print(f"{f'{chromosome}:{position}':<32}  {reference_base:^10}  {generated_base:^10}  CASE DIFFERENCE")
                    shown += 1

            elif reference_base.islower() and generated_base.isupper():
                generated_unique += 1

                if shown < args.max_diffs:
                    print(f"{f'{chromosome}:{position}':<32}  {reference_base:^10}  {generated_base:^10}  CASE DIFFERENCE")
                    shown += 1

        total_base_diffs += base_diffs
        total_downloaded_unique += downloaded_unique
        total_generated_unique += generated_unique

        case_diffs = downloaded_unique + generated_unique

        if base_diffs == 0 and case_diffs == 0:
            matching_contigs += 1
            print(f"PASS: {chromosome} matches")

        else:
            print(f"\nChromosome: {chromosome}")
            print(f"{'Length:':<46}  {len(reference_sequence):,}")
            print(f"{'Nucleotide differences:':<46}  {base_diffs:,}")
            print(f"{'Downloaded unique, generated non-unique:':<46}  {downloaded_unique:,}")
            print(f"{'Downloaded non-unique, generated unique:':<46}  {generated_unique:,}")
            print(f"{'Total case differences:':<46}  {case_diffs:,}")
            print(f"Case disagreement: {case_diffs / len(reference_sequence) * 100 if reference_sequence else 0:.4f}%")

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

    return int(bool(total_base_diffs or total_downloaded_unique or total_generated_unique or any(selected(c, args) for c in missing_in_1 | missing_in_2)))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(2)
