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
    parser = argparse.ArgumentParser(description='Generate the deterministic multipass overflow test reference.')
    parser.add_argument("--force", action="store_true", help="Regenerate existing reference")
    args = parser.parse_args()

    output_path = REF_DIR / "MultipassOverflowTest/genome.fa"
    if not args.force and output_path.is_file() and output_path.stat().st_size:
        print(f"Reusing existing: {output_path}")
        return 0

    rng = random.Random(2026)
    kmers = []
    used = set()

    while len(kmers) < 4:
        kmer = "".join(rng.choices("ACGT", k=35))
        key = canonical_kmer(kmer)
        if key not in used:
            used.add(key)
            kmers.append(kmer)

    # 40 initial Ns ensure all valid 35-mers start
    # after the artificially forced 32-bit overflow.
    sequence = "N" * 40
    sequence += ("N" * 10).join(kmers)
    sequence += "N" * 40

    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(f">chrTest\n{sequence}\n")

    print(f"Created: {output_path}")
    print(f"Length: {len(sequence)} bases")
    print(f"Number of valid 35-mers: {len(kmers)}")

    for i, kmer in enumerate(kmers):
        position = 41 + i * 45
        print(f"chrTest:{position}  {kmer}")


if __name__ == "__main__":
    main()
