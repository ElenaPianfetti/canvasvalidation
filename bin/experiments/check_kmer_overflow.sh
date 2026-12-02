#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

# Project directories
REF_DIR="references"
KMER_DIR="results/kmer_creation"
ILLUMINA_DIR="${REF_DIR}/illumina_GRCh38"

usage() {
    cat <<'EOF'
Usage: bash bin/experiments/check_kmer_overflow.sh

Calculate the integer overflow boundary and verify the first discrepant k-mer.

Options:
    -h, --help     Show this help message
EOF
}

if [[ "${1:-}" == --help || "${1:-}" == -h ]]; then
    usage
    exit 0
fi
if (( $# )); then
    usage >&2
    exit 2
fi

source "${ROOT_DIR}/bin/lib/reproduction_helpers.sh"
activate_environment

mkdir -p "${KMER_DIR}/investigation"
ensure_index "${ILLUMINA_DIR}/Sequence/WholeGenomeFasta/genome.fa"
awk -v limit=2147483647 '
    cumulative + $2 > limit {
        printf "Contig: %s\n", $1
        printf "Cumulative offset: %.0f\n", cumulative
        printf "Local position at INT32_MAX (0-based): %.0f\n", limit - cumulative
        printf "First overflowing position (1-based): %.0f\n", limit - cumulative + 2
        exit
    }
    { cumulative += $2 }
' "${ILLUMINA_DIR}/Sequence/WholeGenomeFasta/genome.fa.fai" > "${KMER_DIR}/investigation/overflow_boundary.txt"
compare "${KMER_DIR}/investigation/first_discrepancy_uniqueness.txt" python3 -u bin/03c_check_kmer.py --fasta "${ILLUMINA_DIR}/Sequence/WholeGenomeFasta/genome.fa" --chr chr13 --pos 70441854
