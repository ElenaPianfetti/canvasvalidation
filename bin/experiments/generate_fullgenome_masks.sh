#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

# Project directories
REF_DIR="references"
KMER_DIR="results/kmer_creation"
ILLUMINA_DIR="${REF_DIR}/illumina_GRCh38"
PATCH_DIR="patches/Canvas-1.11"

usage() {
    cat <<'EOF'
Usage: bash bin/experiments/generate_fullgenome_masks.sh [--force]

Generate modern and historical full-genome k-mer masks.

Options:
    --force        Regenerate existing outputs
    -h, --help     Show this help message
EOF
}

FORCE_ARGS=()
case "${1:-}" in
    --force) FORCE_ARGS=(--force); shift ;;
    -h|--help) usage; exit 0 ;;
esac
if (( $# )); then
    usage >&2
    exit 2
fi

source "${ROOT_DIR}/bin/lib/reproduction_helpers.sh"
activate_environment

ensure_image canvas:1.40.0.1613 containers/canvas-1.40
bash bin/03a_create_kmer.sh "${ILLUMINA_DIR}/Sequence/WholeGenomeFasta/genome.fa" illumina_GRCh38 "${FORCE_ARGS[@]}"

out="${KMER_DIR}/1.11/dict85M_bookkeeping/illumina_GRCh38"
bash bin/03e_create_legacy_kmer.sh "${ILLUMINA_DIR}/Sequence/WholeGenomeFasta" "${out}" --patch "${PATCH_DIR}/dict85M_bookkeeping/FlagUniqueKmers.exe" "${FORCE_ARGS[@]}"
