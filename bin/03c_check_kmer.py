#!/usr/bin/env python3

import argparse
import subprocess

parser = argparse.ArgumentParser(description="Check occurrences of a k-mer and its reverse complement")
parser.add_argument("--fasta", required=True, help="Reference genome FASTA")
parser.add_argument("--chr", required=True, help="Chromosome name")
parser.add_argument("--pos", required=True, type=int, help="1-based start position")
parser.add_argument("--k", type=int, default=35, help="K-mer length")
parser.add_argument("--max-hits", type=int, default=20)
args = parser.parse_args()

if args.pos < 1 or args.k < 1:
    parser.error("--pos and --k must be positive")
if args.max_hits < 0:
    parser.error("--max-hits must be >= 0")

# Extract the k-mer using samtools faidx
region = f"{args.chr}:{args.pos}-{args.pos + args.k - 1}"

result = subprocess.run(
    ["samtools", "faidx", args.fasta, region],
    capture_output=True,
    text=True,
    check=True
)

kmer = "".join(result.stdout.splitlines()[1:]).upper()

if len(kmer) != args.k:
    raise SystemExit("ERROR: Extracted sequence has incorrect length")

if any(base not in "ACGT" for base in kmer):
    raise SystemExit("ERROR: K-mer contains ambiguous bases")

# Reverse complement
complement = str.maketrans("ACGT", "TGCA")
revcomp = kmer.translate(complement)[::-1]

print(f"Region:             {region}")
print(f"K-mer:              {kmer}")
print(f"Reverse complement: {revcomp}")
print()

# Search the full FASTA in chunks (bounded memory)
CHUNK_SIZE = 1024 * 1024

total_hits = 0
forward_hits = 0
reverse_hits = 0


def search_chunk(sequence, chromosome, offset, max_start):
    global total_hits, forward_hits, reverse_hits

    queries = [(kmer, "+")]
    # A self-reverse-complementary k-mer represents one hit per position.
    if revcomp != kmer:
        queries.append((revcomp, "-"))

    for query, strand in queries:
        start = 0

        while True:
            index = sequence.find(query, start)

            if index == -1 or index >= max_start:
                break

            total_hits += 1

            if strand == "+":
                forward_hits += 1
            else:
                reverse_hits += 1

            if total_hits <= args.max_hits:
                print(
                    f"Hit {total_hits}: "
                    f"{chromosome}:{offset + index + 1} ({strand})"
                )

            start = index + 1


def scan_fasta(fasta):
    chromosome = None
    buffer = ""
    offset = 0

    with open(fasta, "r") as handle:
        for line in handle:
            if line.startswith(">"):
                # Finish previous chromosome
                if chromosome is not None:
                    search_chunk(buffer, chromosome, offset, len(buffer))

                chromosome = line[1:].split()[0]
                buffer = ""
                offset = 0
                continue

            buffer += line.strip().upper()

            # Keep k-1 overlapping bases between chunks
            while len(buffer) >= CHUNK_SIZE + args.k - 1:
                search_chunk(
                    buffer[:CHUNK_SIZE + args.k - 1],
                    chromosome,
                    offset,
                    CHUNK_SIZE
                )

                buffer = buffer[CHUNK_SIZE:]
                offset += CHUNK_SIZE

        # Finish last chromosome
        if chromosome is not None:
            search_chunk(buffer, chromosome, offset, len(buffer))


scan_fasta(args.fasta)

print()
print("=== Results ===")
print(f"{'Forward occurrences:':<32}{forward_hits:>10,}")
print(f"{'Reverse-complement occurrences:':<32}{reverse_hits:>10,}")
print(f"{'Total occurrences:':<32}{total_hits:>10,}")
if kmer == revcomp:
    print("Self-reverse-complementary k-mer: each position counted once as forward.")

if total_hits == 1:
    print(f"RESULT: Unique {args.k}-mer")
elif total_hits > 1:
    print(f"RESULT: Non-unique {args.k}-mer")
else:
    print("RESULT: No occurrences found (unexpected)")
