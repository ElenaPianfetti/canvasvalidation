#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

# Project directories
REF_DIR="references"
KMER_DIR="results/kmer_creation"
PATCH_DIR="patches/Canvas-1.11"
TWO_CHROM_DIR="${KMER_DIR}/1.11/TwoChromOverflowTest"
MULTIPASS_DIR="${KMER_DIR}/1.11/MultipassOverflowTest"

usage() {
    cat <<'EOF'
Usage: bash bin/experiments/generate_synthetic_masks.sh [--force]

Generate synthetic references and masks and run the multipass timeout experiment.

Options:
    --force        Regenerate existing synthetic references and masks
    -h, --help     Show this help message
EOF
}

FORCE=0
FORCE_ARGS=()
case "${1:-}" in
    --force) FORCE=1; FORCE_ARGS=(--force); shift ;;
    -h|--help) usage; exit 0 ;;
esac
if (( $# )); then
    usage >&2
    exit 2
fi

source "${ROOT_DIR}/bin/lib/reproduction_helpers.sh"
activate_environment

original=/opt/FlagUniqueKmers/FlagUniqueKmers.exe
python3 bin/test_references/create_multichrom_ref.py "${FORCE_ARGS[@]}"
python3 bin/test_references/create_multipass_ref.py "${FORCE_ARGS[@]}"

bash bin/03e_create_legacy_kmer.sh "${REF_DIR}/TwoChromOverflowTest" "${TWO_CHROM_DIR}/control" "${FORCE_ARGS[@]}"
bash bin/03e_create_legacy_kmer.sh "${REF_DIR}/TwoChromOverflowTest" "${TWO_CHROM_DIR}/overflow" --patch "${PATCH_DIR}/overflow_test/FlagUniqueKmers.exe" "${FORCE_ARGS[@]}"
bash bin/03e_create_legacy_kmer.sh "${REF_DIR}/TwoChromOverflowTest" "${TWO_CHROM_DIR}/bookkeeping" --patch "${PATCH_DIR}/overflow_bookkeeping/FlagUniqueKmers.exe" "${FORCE_ARGS[@]}"
bash bin/03e_create_legacy_kmer.sh "${REF_DIR}/MultipassOverflowTest" "${MULTIPASS_DIR}/control" --patch "${PATCH_DIR}/dict2/FlagUniqueKmers.exe" "${FORCE_ARGS[@]}"
bash bin/03e_create_legacy_kmer.sh "${REF_DIR}/MultipassOverflowTest" "${MULTIPASS_DIR}/bookkeeping" --patch "${PATCH_DIR}/dict2_overflow_bookkeeping/FlagUniqueKmers.exe" "${FORCE_ARGS[@]}"


mkdir -p "${MULTIPASS_DIR}/overflow"

rc=0

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "${ROOT_DIR}/${PATCH_DIR}/dict2_overflow/FlagUniqueKmers.exe:${original}:ro" \
    -v "${ROOT_DIR}/${REF_DIR}/MultipassOverflowTest:/reference:ro" \
    -v "${ROOT_DIR}/${MULTIPASS_DIR}/overflow:/output" \
    --entrypoint timeout \
    canvas:1.11.0 \
    2s mono "${original}" /reference/genome.fa /output/kmer.fa \
    > "${MULTIPASS_DIR}/overflow/run.log" 2>&1 || rc=$?

{
    echo "Exit status: ${rc}"
    head -n 15 "${MULTIPASS_DIR}/overflow/run.log"
    echo "..."
    tail -n 10 "${MULTIPASS_DIR}/overflow/run.log"
} | sanitize_output > "${MULTIPASS_DIR}/overflow_summary.txt"

if [[ "${rc}" != 124 ]]; then
    echo "ERROR: Unexpected overflow experiment exit: ${rc}" >&2
    exit 2
fi
