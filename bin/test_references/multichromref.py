from pathlib import Path
import random

rng = random.Random(2026)
complement = str.maketrans("ACGT", "TGCA")

def canonical(kmer):
    rc = kmer.translate(complement)[::-1]
    return min(kmer, rc)

# Generate five distinct canonical 35-mers.
kmers = {}
used = set()

for label in "ABCDE":
    while True:
        kmer = "".join(rng.choices("ACGT", k=35))
        key = canonical(kmer)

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

path = Path("references/TwoChromOverflowTest/genome.fa")
path.parent.mkdir(parents=True, exist_ok=True)

with path.open("w") as handle:
    for name, sequence in chromosomes.items():
        handle.write(f">{name}\n{sequence}\n")

print(f"Created: {path}")

for name, seq in chromosomes.items():
    print(f"{name}: {len(seq)} bases")

print("\nK-mer positions:")
for name, labels in [("chrA", "ABC"), ("chrB", "ADE")]:
    for i, label in enumerate(labels):
        print(f"  {name}:{41 + 45*i}  {label}")

print("\nShared 35-mer:")
print(kmers["A"])