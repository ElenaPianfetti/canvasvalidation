#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

export LC_ALL=C
source "$SCRIPT_DIR/lib/reference_checks.sh"

usage() {
    cat <<EOF
Usage: bash bin/01_check.sh <igenomes_hg38|1000genomes_GRCh38|ncbi_GRCh38> <test>

Tests:
  fai          Compare contig names, lengths, order
  dict         Compare original dictionary MD5 checksums
  chr1         Compare uppercase-normalized chr1 sequence
  normalized   Compare all contigs after IUPAC-to-N normalization
  shared       Compare normalized sequences of shared contigs
  knownbases   Compare chr1 A/C/G/T base counts
  all          Run every test

Examples:
  bash bin/01_check.sh igenomes_hg38 fai
  bash bin/01_check.sh igenomes_hg38 normalized
  bash bin/01_check.sh igenomes_hg38 all
  bash bin/01_check.sh ncbi_GRCh38 shared
EOF
}

if [[ $# -eq 1 && "$1" == "--help" ]]; then
    usage
    exit 0
fi

if [[ $# -ne 2 ]]; then
    usage
    exit 2
fi

REFERENCE="$1"
TEST="$2"
REF_DIR="${PROJECT_DIR}/references"
ILLUMINA_REF="$REF_DIR/illumina_GRCh38/WholeGenomeFasta/genome.fa"

case "$REFERENCE" in
    igenomes_hg38|1000genomes_GRCh38|ncbi_GRCh38)
        REF="$REF_DIR/$REFERENCE/genome.fa" ;;
    *) usage; exit 2 ;;
esac

case "$TEST" in
    fai|dict|chr1|normalized|shared|knownbases|all) ;;
    *)
        usage
        exit 2
        ;;
esac

command -v samtools >/dev/null || {
    echo "ERROR: samtools is not installed" >&2
    exit 2
}


# Generate missing or outdated metadata from the downloaded FASTAs.
for fasta in "$ILLUMINA_REF" "$REF"; do
    if [[ ! -s "$fasta" ]]; then
        echo "ERROR: Missing or empty FASTA: $fasta" >&2
        exit 2
    fi
    if [[ ! -s "${fasta}.fai" || "$fasta" -nt "${fasta}.fai" ]]; then
        echo "Fasta index is missing, running samtools faidx"
        samtools faidx "$fasta" || exit 2
    fi
    if [[ "$TEST" == dict || "$TEST" == all ]]; then
        dict="$(dirname "$fasta")/genome.dict"
        if [[ ! -s "$dict" || "$fasta" -nt "$dict" ]]; then
            echo "Fasta dict is missing, running samtools dict"
            samtools dict "$fasta" > "$dict.part" || exit 2
            mv "$dict.part" "$dict"
        fi
    fi
done

echo "Reference: $REFERENCE"
echo "Input:     $REF"
echo "Illumina:  $ILLUMINA_REF"
echo



run_test() {
    case "$1" in
        fai)        check_fai ;;
        dict)       check_dict ;;
        chr1)       check_chr1 ;;
        normalized) check_normalized ;;
        shared)     check_shared ;;
        knownbases) check_knownbases ;;
    esac
}


if [[ "$TEST" == "all" ]]; then
    failures=0
    errors=0
    for test_name in fai dict chr1 normalized shared knownbases; do
        if run_test "$test_name"; then
            :
        else
            rc=$?
            echo "Test $test_name returned status $rc"
            ((failures += 1))
            if (( rc != 1 )); then
                ((errors += 1))
            fi
        fi
        echo
    done

    echo "Tests with differences or errors: $failures"
    if (( errors > 0 )); then exit 2; fi
    (( failures == 0 ))
else
    run_test "$TEST"
fi
