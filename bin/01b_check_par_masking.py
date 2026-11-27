import argparse
import hashlib
import subprocess
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parents[1]
REF_DIR = ROOT_DIR / "references"
PAR_INTERVALS = [("PAR1", 10001, 2649520), ("PAR2", 59034050, 59363566)]


def get_sequence(fasta):
    return b"".join(subprocess.check_output(["samtools", "faidx", str(fasta), "chrY"]).splitlines()[1:]).upper()


def main():
    parser = argparse.ArgumentParser(description='Verify chromosome Y PAR masking against Illumina hg19 without modifying the FASTAs.')
    parser.parse_args()

    reference_sequence = get_sequence(REF_DIR / "illumina_hg19/WholeGenomeFasta/genome.fa")
    generated_sequence = get_sequence(REF_DIR / "igenomes_hg19/genome.fa")
    masked_sequence = bytearray(generated_sequence)

    for name, start, end in PAR_INTERVALS:
        print(f"{name} {start} {end}")
        for label, sequence in [("Illumina", reference_sequence), ("iGenomes", generated_sequence)]:
            region = sequence[start - 1:end]
            known = sum(region.count(bytes([base])) for base in b"ACGT")
            print(f"{label} known: {known} unknown: {len(region) - known}")
        masked_sequence[start - 1:end] = b"N" * (end - start + 1)

    for label, sequence in [("Illumina", reference_sequence), ("iGenomes", generated_sequence), ("Masked", masked_sequence)]:
        print(f"{label} MD5: {hashlib.md5(sequence).hexdigest()}")

    print(f"Exact match after PAR masking: {reference_sequence == masked_sequence}")


if __name__ == "__main__":
    main()
