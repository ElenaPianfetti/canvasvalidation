#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Project directories
RESULTS_DIR="${ROOT_DIR}/results/kmer_creation"

VERSION="1.40"
IMAGE="canvas:1.40.0.1613"

usage() {
    cat <<'EOF'
Usage: bash bin/03a_create_kmer.sh <reference.fa> <output_name> [--force]

Generate a k-mer uniqueness mask using Canvas 1.40.

Arguments:
    reference.fa   Reference genome FASTA
    output_name    Output directory name

Options:
    --force        Regenerate existing mask
    -h, --help     Show this help message

Output:
    results/kmer_creation/1.40/<output_name>/kmer.fa
    results/kmer_creation/1.40/<output_name>/run.log
EOF
}

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    usage
    exit 0
fi

FORCE=0
if [[ $# -eq 3 && "$3" == --force ]]; then
    FORCE=1
    set -- "$1" "$2"
fi

if [[ $# -ne 2 ]]; then
    usage >&2
    exit 2
fi

REF="$1"
OUTPUT_NAME="$2"

# Validate output name
if [[ ! "${OUTPUT_NAME}" =~ ^[A-Za-z0-9_-]+$ ]]; then
    echo "ERROR: Invalid output name: ${OUTPUT_NAME}" >&2
    exit 2
fi

OUT_DIR="${RESULTS_DIR}/${VERSION}/${OUTPUT_NAME}"
mkdir -p "${OUT_DIR}"

# Append each invocation to preserve generation provenance and failed attempts.
# pipefail propagates failures from generation or logging.
(
    trap 'status=$?; printf "Finished: %s (exit %s)\n" "$(date -Is)" "${status}"' EXIT
    echo
    echo "=== Canvas k-mer generation ==="
    echo "Started:   $(date -Is)"
    echo "Version:   ${VERSION}"
    echo "Reference: ${REF}"
    echo "Image:     ${IMAGE}"
    echo "Output:    ${OUT_DIR}/kmer.fa"
    echo "Force:     ${FORCE}"
    echo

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

    REF="$(realpath "${REF}")"

    if (( !FORCE )) && [[ -f "${OUT_DIR}/kmer.fa" && -s "${OUT_DIR}/kmer.fa" ]]; then
        echo "Reusing existing: ${OUT_DIR}/kmer.fa"
        exit 0
    fi

    # Check required Docker image
    docker image inspect "${IMAGE}" >/dev/null 2>&1 || {
        echo "ERROR: Docker image not found: ${IMAGE}" >&2
        exit 2
    }

    stage="$(mktemp -d "${OUT_DIR}/.run.XXXXXX")"


    # Generate kmer.fa
    docker run --rm \
        --user "$(id -u):$(id -g)" \
        -v "${REF}:/reference/$(basename "${REF}"):ro" \
        -v "${stage}:/output" \
        "${IMAGE}" \
        "/reference/$(basename "${REF}")" \
        /output/kmer.fa || { echo "ERROR: K-mer generation failed; see ${stage}" >&2; exit 2; }

    if [[ ! -s "${stage}/kmer.fa" ]]; then
        echo "ERROR: kmer.fa was not generated or is empty" >&2
        exit 2
    fi

    mv "${stage}/kmer.fa" "${OUT_DIR}/kmer.fa"
    rmdir "${stage}"

    echo
    echo "SUCCESS: Generated kmer.fa"
    ls -lh "${OUT_DIR}/kmer.fa"
) 2>&1 | tee -a "${OUT_DIR}/run.log"
