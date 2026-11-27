import argparse
import sys
import subprocess
from pathlib import Path

CHUNK_SIZE = 1024 * 1024


def main():
    parser = argparse.ArgumentParser(description="Check occurrences of a k-mer and its reverse complement")
    parser.add_argument("--fasta", type=Path, required=True, help="Reference genome FASTA")
    parser.add_argument("--chr", dest="chromosome", required=True, help="Chromosome name")
    parser.add_argument("--pos", dest="position", required=True, type=int, help="1-based start position")
    parser.add_argument("--k", dest="kmer_length", type=int, default=35, help="K-mer length")
    parser.add_argument("--max-hits", type=int, default=20, help="Maximum number of hits to print (default: 20)")
    args = parser.parse_args()

    if args.position < 1 or args.kmer_length < 1:
        parser.error("--pos and --k must be positive")
    if args.max_hits < 0:
        parser.error("--max-hits must be >= 0")

    if not args.fasta.is_file() or not args.fasta.stat().st_size:
        parser.error(f"Missing or empty FASTA: {args.fasta}")

    # Extract the k-mer using samtools faidx
    region = f"{args.chromosome}:{args.position}-{args.position + args.kmer_length - 1}"

    result = subprocess.run(["samtools", "faidx", args.fasta, region], capture_output=True, text=True, check=True)

    kmer = "".join(result.stdout.splitlines()[1:]).upper()

    if len(kmer) != args.kmer_length:
        raise ValueError("Extracted sequence has incorrect length")

    if any(base not in "ACGT" for base in kmer):
        raise ValueError("K-mer contains ambiguous bases")

    # Reverse complement
    complement = str.maketrans("ACGT", "TGCA")
    reverse_complement = kmer.translate(complement)[::-1]

    print(f"Region:             {region}")
    print(f"K-mer:              {kmer}")
    print(f"Reverse complement: {reverse_complement}")
    print()

    # Search the full FASTA in chunks (bounded memory)
    total_hits = 0
    forward_hits = 0
    reverse_hits = 0


    def search_chunk(sequence, chromosome, offset, max_start):
        nonlocal total_hits, forward_hits, reverse_hits

        queries = [(kmer, "+")]
        # A self-reverse-complementary k-mer represents one hit per position.
        if reverse_complement != kmer:
            queries.append((reverse_complement, "-"))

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
                    print(f"Hit {total_hits}: {chromosome}:{offset + index + 1} ({strand})")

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
                while len(buffer) >= CHUNK_SIZE + args.kmer_length - 1:
                    search_chunk(buffer[:CHUNK_SIZE + args.kmer_length - 1], chromosome, offset, CHUNK_SIZE)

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
    if kmer == reverse_complement:
        print("Self-reverse-complementary k-mer: each position counted once as forward.")

    if total_hits == 1:
        print(f"RESULT: Unique {args.kmer_length}-mer")
    elif total_hits > 1:
        print(f"RESULT: Non-unique {args.kmer_length}-mer")
    else:
        raise ValueError("No occurrences found (unexpected)")


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(2)
