#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# Project directories
REF_DIR="${ROOT_DIR}/references"

REFERENCE="${REF_DIR}/illumina_GRCh38/Sequence/WholeGenomeFasta/genome.fa"
OUTPUT="${REF_DIR}/Chr1Reference/genome.fa"

usage() {
    cat <<'EOF'
Usage: bash bin/test_references/create_chr1_ref.sh [--force]

Extract chromosome 1 from the Illumina GRCh38 reference.

Options:
    --force        Regenerate existing reference
    -h, --help     Show this help message
EOF
}

if [[ "${1:-}" == --help || "${1:-}" == -h ]]; then
    usage
    exit 0
fi

FORCE=0
if [[ "${1:-}" == --force ]]; then
    FORCE=1
    shift
fi

if (( $# )); then
    usage >&2
    exit 2
fi

# Activate project environment
if [[ "${CONDA_DEFAULT_ENV:-}" != "canvas-input-files" ]]; then
    set +u
    CONDA_BASE="$(conda info --base)" || exit 2
    source "${CONDA_BASE}/etc/profile.d/conda.sh" || exit 2
    conda activate canvas-input-files || exit 2
    set -u
fi

if [[ ! -f "${REFERENCE}" || ! -s "${REFERENCE}" ]]; then
    echo "ERROR: Missing or empty FASTA: ${REFERENCE}" >&2
    exit 2
fi

if (( !FORCE )) && [[ -f "${OUTPUT}" && -s "${OUTPUT}" ]]; then
    echo "Reusing existing: ${OUTPUT}"
    exit 0
fi

mkdir -p "$(dirname "${OUTPUT}")"

if [[ ! -s "${REFERENCE}.fai" || "${REFERENCE}" -nt "${REFERENCE}.fai" ]]; then
    samtools faidx "${REFERENCE}" || exit 2
fi

samtools faidx "${REFERENCE}" chr1 > "${OUTPUT}.part" || exit 2
if [[ ! -s "${OUTPUT}.part" ]]; then
    echo "ERROR: No chromosome 1 sequence generated" >&2
    exit 2
fi
mv "${OUTPUT}.part" "${OUTPUT}"

echo "Created: ${OUTPUT}"
