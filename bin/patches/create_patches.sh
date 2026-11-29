#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

# Project directories
PATCH_DIR="patches/Canvas-1.11"

usage() {
    cat <<'EOF'
Usage: bash bin/patches/create_patches.sh

Compile patch tools and create the six historical Canvas patches.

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

patch() {
    local tool="$1" input="$2" output="$3" value="$4"
    mkdir -p "$(dirname "$output")"
    docker run --rm --user "$(id -u):$(id -g)" -v "$PATCH_TOOLS:/patching:ro" -v "${ROOT_DIR}/patches:/patches" --entrypoint mono canvas:1.11.0 "/patching/$tool.exe" "$input" "/$output" "$value"
    if [[ ! -s "${output}" ]]; then
        echo "ERROR: Missing or empty patch: ${output}" >&2
        exit 2
    fi
}

ensure_image canvas:1.11.0 containers/canvas-1.11
mkdir -p "${PATCH_DIR}"
PATCH_TOOLS=$(mktemp -d "${ROOT_DIR}/patches/.tools.XXXXXX")
trap 'rm -rf -- "$PATCH_TOOLS"' EXIT
original=/opt/FlagUniqueKmers/FlagUniqueKmers.exe
for tool in patchKmerLimit patchGenomePosition patchBookkeeping; do
    docker run --rm --user "$(id -u):$(id -g)" -v "${ROOT_DIR}/bin/patches:/source:ro" -v "$PATCH_TOOLS:/patching" --entrypoint mcs canvas:1.11.0 -r:/usr/lib/mono/gac/Mono.Cecil/0.11.1.0__0738eb9f132ed756/Mono.Cecil.dll "-out:/patching/$tool.exe" "/source/$tool.cs"
done
# Keep the dictionary-only intermediate in the temporary directory.
limit_patch="patches/$(basename "${PATCH_TOOLS}")/FlagUniqueKmers.exe"
patch patchKmerLimit "${original}" "${limit_patch}" 85000000
patch patchBookkeeping "/${limit_patch}" "${PATCH_DIR}/dict85M_bookkeeping/FlagUniqueKmers.exe" 0
patch patchGenomePosition "$original" "${PATCH_DIR}/overflow_test/FlagUniqueKmers.exe" 2147483627
patch patchKmerLimit "$original" "${PATCH_DIR}/dict2/FlagUniqueKmers.exe" 2
patch patchGenomePosition "/${PATCH_DIR}/dict2/FlagUniqueKmers.exe" "${PATCH_DIR}/dict2_overflow/FlagUniqueKmers.exe" 2147483627
patch patchBookkeeping "/${PATCH_DIR}/dict2_overflow/FlagUniqueKmers.exe" "${PATCH_DIR}/dict2_overflow_bookkeeping/FlagUniqueKmers.exe" 2147483627
patch patchBookkeeping "/${PATCH_DIR}/overflow_test/FlagUniqueKmers.exe" "${PATCH_DIR}/overflow_bookkeeping/FlagUniqueKmers.exe" 2147483627
