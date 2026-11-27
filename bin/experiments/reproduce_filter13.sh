#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

# Project directories
REF_DIR="references"
FILTER_DIR="results/filter_creation"
ILLUMINA_DIR="${REF_DIR}/illumina_GRCh38"

usage() {
    cat <<'EOF'
Usage: bash bin/experiments/reproduce_filter13.sh [--force]

Generate exclusion filters and compare historical filters with assembly annotations.

Options:
    --force        Regenerate existing outputs
    -h, --help     Show this help message
EOF
}

FORCE=0
case "${1:-}" in
    --force) FORCE=1; shift ;;
    -h|--help) usage; exit 0 ;;
esac
if (( $# )); then
    usage >&2
    exit 2
fi

source "${ROOT_DIR}/bin/lib/reproduction_helpers.sh"
activate_environment

mkdir -p "${FILTER_DIR}/UCSC_hg19" "${FILTER_DIR}/UCSC_hg38"
generate "${FILTER_DIR}/GRC_GRCh38/filter13.bed" bash bin/04a_create_filter13.sh
generate "${FILTER_DIR}/GRC_GRCh38/filter13_extended.bed" bash bin/04a_create_filter13.sh --all-regions
{
    echo 'Illumina GRCh38 vs generated filter'
    if diff -u "${ILLUMINA_DIR}/filter13.bed" "${FILTER_DIR}/GRC_GRCh38/filter13.bed"; then
        echo "MATCH"
    else
        rc=$?
        [[ "${rc}" == 1 ]] || exit "${rc}"
        echo "DIFFERENT"
    fi
} > "${FILTER_DIR}/GRC_GRCh38/comparison.txt"
{
    echo 'Illumina hg19 vs GRCh37 (normalised chromosome names)'
    if diff -u <(sed 's/^chr//' "${REF_DIR}/illumina_hg19/filter13.bed") "${REF_DIR}/illumina_GRCh37/filter13.bed"; then
        echo "MATCH"
    else
        rc=$?
        [[ "${rc}" == 1 ]] || exit "${rc}"
        echo "DIFFERENT"
    fi
} > "${FILTER_DIR}/UCSC_hg19/GRCh37_filter_comparison.txt"
compare "${FILTER_DIR}/UCSC_hg19/centromere_comparison.txt" python3 bin/04b_compare_filter.py "${REF_DIR}/UCSC_hg19/gap.txt" "${REF_DIR}/illumina_hg19/filter13.bed" --category centromere
compare "${FILTER_DIR}/UCSC_hg19/full_comparison.txt" python3 bin/04b_compare_filter.py "${REF_DIR}/UCSC_hg19/gap.txt" "${REF_DIR}/illumina_hg19/filter13.bed"
compare "${FILTER_DIR}/UCSC_hg38/centromere_comparison.txt" python3 bin/04b_compare_filter.py "${REF_DIR}/UCSC_hg38/centromeres.txt" "${ILLUMINA_DIR}/filter13.bed" --format centromeres --category centromere
compare "${FILTER_DIR}/UCSC_hg38/full_comparison.txt" python3 bin/04b_compare_filter.py "${REF_DIR}/UCSC_hg38/gap.txt" "${ILLUMINA_DIR}/filter13.bed"
