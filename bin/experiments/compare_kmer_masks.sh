#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

# Project directories
REF_DIR="references"
KMER_DIR="results/kmer_creation"
ILLUMINA_DIR="${REF_DIR}/illumina_GRCh38"
TWO_CHROM_DIR="${KMER_DIR}/1.11/TwoChromOverflowTest"
MULTIPASS_DIR="${KMER_DIR}/1.11/MultipassOverflowTest"

usage() {
    cat <<'EOF'
Usage: bash bin/experiments/compare_kmer_masks.sh

Compare existing full-genome and synthetic masks; retain reports when inputs are missing.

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
modern="${KMER_DIR}/1.40/illumina_GRCh38/kmer.fa"
if check_masks "${ILLUMINA_DIR}/kmer.fa" "$modern"; then
    compare "${KMER_DIR}/1.40/illumina_GRCh38/comparison.txt" python3 -u bin/03b_compare_kmer.py "${ILLUMINA_DIR}/kmer.fa" "$modern" --all-contigs
    compare "${KMER_DIR}/investigation/first_discrepancy_annotations.txt" bash bin/03d_inspect_kmer.sh "${ILLUMINA_DIR}/kmer.fa" "$modern" chr13:70441854-70441854 chrX:34774759-34774759
fi
source_out="${KMER_DIR}/1.11/dict60M_source_bookkeeping/illumina_GRCh38"
if check_masks "${ILLUMINA_DIR}/kmer.fa" "$source_out/kmer.fa"; then
    compare "$source_out/comparison.txt" python3 -u bin/03b_compare_kmer.py "${ILLUMINA_DIR}/kmer.fa" "$source_out/kmer.fa" --all-contigs
fi

# Compare only when both masks exist; retain previous reports otherwise.
compare_masks() {
    local report="$1" first="$2" second="$3"; shift 3
    if check_masks "$first" "$second"; then
        compare "$report" python3 bin/03b_compare_kmer.py "$first" "$second" "$@"
    fi
}
compare_masks "${TWO_CHROM_DIR}/comparison.txt" "${TWO_CHROM_DIR}/control/kmer.fa" "${TWO_CHROM_DIR}/overflow/kmer.fa" --all-contigs
compare_masks "${TWO_CHROM_DIR}/comparison_control_bookkeeping.txt" "${TWO_CHROM_DIR}/control/kmer.fa" "${TWO_CHROM_DIR}/bookkeeping/kmer.fa" --all-contigs
compare_masks "${TWO_CHROM_DIR}/comparison_overflow_bookkeeping.txt" "${TWO_CHROM_DIR}/overflow/kmer.fa" "${TWO_CHROM_DIR}/bookkeeping/kmer.fa" --all-contigs
compare_masks "${MULTIPASS_DIR}/comparison_bookkeeping.txt" "${MULTIPASS_DIR}/control/kmer.fa" "${MULTIPASS_DIR}/bookkeeping/kmer.fa" --all-contigs

out="${KMER_DIR}/1.11/dict80M_bookkeeping/illumina_GRCh38"
if check_masks "${ILLUMINA_DIR}/kmer.fa" "$out/kmer.fa"; then
    compare "$out/comparison.txt" python3 -u bin/03b_compare_kmer.py "${ILLUMINA_DIR}/kmer.fa" "$out/kmer.fa" --all-contigs
fi
