#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

# Project directories
COMPARISON_DIR="results/reference_comparison"

usage() {
    cat <<'EOF'
Usage: bash bin/experiments/reproduce_reference_comparison.sh

Run GRCh38 and hg19/GRCh37 compatibility checks and chromosome Y PAR masking analysis.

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

mkdir -p "${COMPARISON_DIR}"
compare "${COMPARISON_DIR}/igenomes_hg38_all.txt" bash bin/01a_check_reference.sh igenomes_hg38 all
for name in ncbi_GRCh38 1000genomes_GRCh38; do
    compare "${COMPARISON_DIR}/${name}_fai.txt" bash bin/01a_check_reference.sh "$name" fai
    compare "${COMPARISON_DIR}/${name}_shared.txt" bash bin/01a_check_reference.sh "$name" shared
done

# Compare hg19 and GRCh37 references using canonical chromosome names.
compare "${COMPARISON_DIR}/igenomes_hg19_vs_illumina_hg19_all.txt" \
    bash bin/01a_check_reference.sh igenomes_hg19 all --baseline illumina_hg19 --normalize-contig-names
compare "${COMPARISON_DIR}/illumina_GRCh37_vs_illumina_hg19_all.txt" \
    bash bin/01a_check_reference.sh illumina_GRCh37 all --baseline illumina_hg19 --normalize-contig-names
compare "${COMPARISON_DIR}/igenomes_hg19_vs_illumina_GRCh37_all.txt" \
    bash bin/01a_check_reference.sh igenomes_hg19 all --baseline illumina_GRCh37 --normalize-contig-names

# Verify chromosome Y PAR masking independently, without modifying either FASTA.
compare "${COMPARISON_DIR}/igenomes_hg19_PAR_masking.txt" python3 bin/01b_check_par_masking.py
