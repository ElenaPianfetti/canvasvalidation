from pathlib import Path
import random

rng = random.Random(2026)
complement = str.maketrans("ACGT", "TGCA")

def canonical(kmer):
    rc = kmer.translate(complement)[::-1]
    return min(kmer, rc)

kmers = []
seen = set()

while len(kmers) < 4:
    kmer = "".join(rng.choices("ACGT", k=35))
    key = canonical(kmer)
    if key not in seen:
        seen.add(key)
        kmers.append(kmer)

# 40 initial Ns ensure all valid 35-mers start
# after the artificially forced 32-bit overflow.
sequence = "N" * 40
sequence += ("N" * 10).join(kmers)
sequence += "N" * 40

path = Path("references/MultipassOverflowTest/genome.fa")
path.parent.mkdir(parents=True, exist_ok=True)
path.write_text(">chrTest\n" + sequence + "\n")

print(f"Created: {path}")
print(f"Length: {len(sequence)} bases")
print(f"Number of valid 35-mers: {len(kmers)}")

for i, kmer in enumerate(kmers):
    position = 41 + i * 45
    print(f"chrTest:{position}  {kmer}")