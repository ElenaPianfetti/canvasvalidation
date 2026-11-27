#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Project directories
RESULTS_DIR="${ROOT_DIR}/results/genome_size"
IMAGE="create-genome-size:5.2.10.49"

usage() {
    cat <<'EOF'
Usage: bash bin/02a_create_genome_size.sh <reference.fa> <output_name> <GRCh37|GRCh38> [--force]

Generate GenomeSize.xml using Pisces.

Arguments:
    reference.fa   Reference genome FASTA
    output_name    Output directory name
    build          GRCh37 or GRCh38

Options:
    --force        Regenerate existing GenomeSize.xml
    -h, --help     Show this help message

Output: results/genome_size/<output_name>/GenomeSize.xml
EOF
}

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    usage
    exit 0
fi

FORCE=false

if [[ $# -eq 4 && "$4" == "--force" ]]; then
    FORCE=true
    set -- "$1" "$2" "$3"
fi

if [[ $# -ne 3 ]]; then
    usage >&2
    exit 2
fi

REF="$1"
OUTPUT_NAME="$2"
BUILD="$3"

# Activate project environment
if [[ "${CONDA_DEFAULT_ENV:-}" != "canvas-input-files" ]]; then
    set +u
    CONDA_BASE="$(conda info --base)" || exit 2
    source "${CONDA_BASE}/etc/profile.d/conda.sh" || exit 2
    conda activate canvas-input-files || exit 2
    set -u
fi

# Validate reference
if [[ ! -f "${REF}" || ! -s "${REF}" ]]; then
    echo "ERROR: Missing or empty reference FASTA: ${REF}" >&2
    exit 2
fi

if [[ "${BUILD}" != "GRCh37" && "${BUILD}" != "GRCh38" ]]; then
    echo "ERROR: Build must be GRCh37 or GRCh38" >&2
    exit 2
fi

if [[ ! "${OUTPUT_NAME}" =~ ^[A-Za-z0-9_-]+$ ]]; then
    echo "ERROR: Invalid output directory name" >&2
    exit 2
fi

REF="$(realpath "${REF}")"

OUT_DIR="${RESULTS_DIR}/${OUTPUT_NAME}"
mkdir -p "${OUT_DIR}"

echo "Reference: ${REF}"
echo "Output:    ${OUT_DIR}"
echo "Build:     ${BUILD}"
echo

XML="${OUT_DIR}/GenomeSize.xml"

if [[ "${FORCE}" == false && -s "${XML}" ]]; then
    echo "Reusing existing: ${XML}"
    exit 0
fi

# Remove an existing output only when forced or empty.
rm -f -- "${XML}"

# Generate GenomeSize.xml
docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "${REF}:/reference/$(basename "${REF}"):ro" \
    -v "${OUT_DIR}:/output" \
    "${IMAGE}" \
    -s "Homo sapiens (NCBI ${BUILD})" \
    -g /reference \
    -out /output || { echo "ERROR: GenomeSize generation failed" >&2; exit 2; }

if [[ ! -s "${XML}" ]]; then
    echo "ERROR: GenomeSize.xml was not generated or is empty" >&2
    exit 2
fi

echo "Generated: ${XML}"
