#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

usage() {
    cat <<'EOF'
Usage: bash bin/03e_create_legacy_kmer.sh <reference_directory> <output_directory> [patch.exe] [--force]

Generate a historical k-mer mask using Canvas 1.11.

Arguments:
    reference_directory  Directory containing genome.fa
    output_directory     Directory for kmer.fa and logs
    patch.exe            Optional patched executable (positional)

Options:
    --force        Regenerate existing mask
    -h, --help     Show this help message
EOF
}
if [[ "${1:-}" == --help || "${1:-}" == -h ]]; then
    usage
    exit 0
fi
FORCE=0
if (( $# )) && [[ "${!#}" == --force ]]; then
    FORCE=1
    set -- "${@:1:$#-1}"
fi
if (( $# < 2 || $# > 3 )); then
    usage >&2
    exit 2
fi

source "${ROOT_DIR}/bin/lib/reproduction_helpers.sh"
activate_environment

# Resolve paths relative to the repository root.
REF_DIR="$1"
OUT_DIR="$2"
PATCH_EXE="${3:-}"
mounts=()
if [[ ! -s "${REF_DIR}/genome.fa" ]]; then
    echo "ERROR: Missing or empty FASTA: $(realpath -m "${REF_DIR}/genome.fa")" >&2
    exit 2
fi
if [[ -n "${PATCH_EXE}" && ! -s "${PATCH_EXE}" ]]; then
    echo "ERROR: Missing patch: $(realpath -m "${PATCH_EXE}")" >&2
    exit 2
fi
mkdir -p "${OUT_DIR}"
if (( !FORCE )) && [[ -s "${OUT_DIR}/kmer.fa" ]]; then
    echo "Reusing ${OUT_DIR}/kmer.fa"
    exit 0
fi
ensure_image canvas:1.11.0 containers/canvas-1.11
REF_DIR="$(realpath "${REF_DIR}")"
OUT_DIR="$(realpath "${OUT_DIR}")"

if [[ -n "${PATCH_EXE}" ]]; then
    mounts=(-v "$(realpath "${PATCH_EXE}"):/opt/FlagUniqueKmers/FlagUniqueKmers.exe:ro")
fi
stage="$(mktemp -d "${OUT_DIR}/.run.XXXXXX")"
echo "Generating mask: ${OUT_DIR}"
status=0

docker run --rm \
    --user "$(id -u):$(id -g)" \
    "${mounts[@]}" \
    -v "${REF_DIR}:/reference:ro" \
    -v "${stage}:/output" \
    canvas:1.11.0 \
    /reference/genome.fa /output/kmer.fa \
    > "${OUT_DIR}/run.log" 2>&1 || status=$?

if [[ "${status}" -eq 0 && -s "${stage}/kmer.fa" ]]; then
    mv "${stage}/kmer.fa" "${OUT_DIR}/kmer.fa"
    rmdir "${stage}"
    sanitize_output < "${OUT_DIR}/run.log" > "${OUT_DIR}/run_sanitized.log"
else
    echo "Mask generation failed; see ${OUT_DIR}/run.log and ${stage}" >&2
    exit 2
fi