import argparse
import random
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parents[2]
REF_DIR = ROOT_DIR / "references"

COMPLEMENT = str.maketrans("ACGT", "TGCA")

def canonical_kmer(kmer):
    reverse_complement = kmer.translate(COMPLEMENT)[::-1]
    return min(kmer, reverse_complement)


def main():
    parser = argparse.ArgumentParser(description='Generate the deterministic two-chromosome overflow test reference.')
    parser.add_argument("--force", action="store_true", help="Regenerate existing reference")
    args = parser.parse_args()

    output_path = REF_DIR / "TwoChromOverflowTest/genome.fa"
    if not args.force and output_path.is_file() and output_path.stat().st_size:
        print(f"Reusing existing: {output_path}")
        return 0

    rng = random.Random(2026)
    # Generate five distinct canonical 35-mers.
    kmers = {}
    used = set()

    for label in "ABCDE":
        while True:
            kmer = "".join(rng.choices("ACGT", k=35))
            key = canonical_kmer(kmer)

            if key not in used:
                kmers[label] = kmer
                used.add(key)
                break

    def make_chromosome(labels):
        return (
            "N" * 40
            + ("N" * 10).join(kmers[label] for label in labels)
            + "N" * 40
        )

    chromosomes = {
        "chrA": make_chromosome("ABC"),
        "chrB": make_chromosome("ADE"),
    }

    output_path.parent.mkdir(parents=True, exist_ok=True)

    with output_path.open("w") as handle:
        for name, sequence in chromosomes.items():
            handle.write(f">{name}\n{sequence}\n")

    print(f"Created: {output_path}")

    for name, sequence in chromosomes.items():
        print(f"{name}: {len(sequence)} bases")

    print("\nK-mer positions:")
    for name, labels in [("chrA", "ABC"), ("chrB", "ADE")]:
        for i, label in enumerate(labels):
            print(f"  {name}:{41 + 45 * i}  {label}")

    print("\nShared 35-mer:")
    print(f'{kmers["A"]}')


if __name__ == "__main__":
    main()
