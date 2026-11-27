#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

# Project directories
COMPARISON_DIR="results/reference_comparison"

if [[ "${1:-}" == --help || "${1:-}" == -h ]]; then
    echo "Usage: bash ${BASH_SOURCE[0]}"
    exit 0
fi
if (( $# )); then
    echo "Usage: bash ${BASH_SOURCE[0]}" >&2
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

# Verify chromosome Y PAR masking independently, without modifying either FASTA.
python3 bin/01b_check_par_masking.py > "${COMPARISON_DIR}/igenomes_hg19_PAR_masking.txt"
