#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

# Project directories
KMER_DIR="results/kmer_creation"
PATCH_DIR="patches/Canvas-1.11"

usage() {
    cat <<'EOF'
Usage: bash bin/experiments/inspect_canvas_versions.sh

Inspect historical Canvas source, release binaries and patched IL.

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

ensure_image canvas:1.11.0 containers/canvas-1.11
mkdir -p "${KMER_DIR}/investigation"
# Inspect original binaries with Mono from the historical container.
for binary in releases/Canvas-1.11/1.11.0/Tools/FlagUniqueKmers/FlagUniqueKmers.exe releases/Canvas-1.29/Tools/FlagUniqueKmers/FlagUniqueKmers.dll; do
    [[ -s "$binary" ]] || { echo "Missing release binary: $binary" >&2; exit 2; }
    echo "${binary}"
    docker run --rm -v "${ROOT_DIR}/releases:/releases:ro" --entrypoint monodis canvas:1.11.0 --fields "/${binary}" | grep GenomePosition
    docker run --rm -v "${ROOT_DIR}/releases:/releases:ro" --entrypoint monodis canvas:1.11.0 --assembly "/${binary}"
done > "${KMER_DIR}/investigation/genome_position_binary_versions.txt"

# Inspect the same field declaration across source tags (not equivalent to binary inspection).
[[ -d references/canvas_source/.git ]] || { echo "Missing Canvas source: run bin/00_download_refs.sh" >&2; exit 2; }
{
    echo 'Source checkout: references/canvas_source'
    git -C references/canvas_source rev-parse HEAD
    while IFS= read -r tag; do
        declaration=$(git -C references/canvas_source grep -h -E 'private (int|long) GenomePosition;' "$tag" -- '*KmerChecker.cs' 2>/dev/null || true)
        printf '%-30s %s\n' "$tag" "$declaration"
    done < <(git -C references/canvas_source tag | sort -V)
} > "${KMER_DIR}/investigation/genome_position_source_versions.txt"

# Targeted IL verification (avoid committing complete disassembly dumps).
{
    echo 'Dictionary limit patch (85M bookkeeping):'
    docker run --rm -e MONO_PATH=/opt/FlagUniqueKmers -v "${ROOT_DIR}/patches:/patches:ro" --entrypoint monodis canvas:1.11.0 "/${PATCH_DIR}/dict85M_bookkeeping/FlagUniqueKmers.exe" | grep -B 2 'stsfld.*MaxDictEntries'
    echo 'GenomePosition initialization patch:'
    docker run --rm -e MONO_PATH=/opt/FlagUniqueKmers -v "${ROOT_DIR}/patches:/patches:ro" --entrypoint monodis canvas:1.11.0 "/${PATCH_DIR}/overflow_test/FlagUniqueKmers.exe" | grep -B 3 'stfld.*GenomePosition'
} > "${KMER_DIR}/investigation/patch_verification.txt"
