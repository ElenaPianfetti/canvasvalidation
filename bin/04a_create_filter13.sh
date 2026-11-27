#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Project directories
REF_DIR="${ROOT_DIR}/references"
RESULTS_DIR="${ROOT_DIR}/results"

INPUT="${REF_DIR}/GRC_GRCh38/Modeled_regions_for_GRCh38.tsv"
OUT_DIR="${RESULTS_DIR}/filter_creation/GRC_GRCh38"

usage() {
    cat <<'EOF'
Usage: bash bin/04a_create_filter13.sh [--all-regions] [--force]

Generate the GRCh38 exclusion filter from GRC modelled regions.

Options:
    --all-regions  Include heterochromatic regions as well as centromeres
    --force        Regenerate existing filter
    -h, --help     Show this help message

Output: results/filter_creation/GRC_GRCh38/filter13.bed
        or filter13_extended.bed with --all-regions
EOF
}

if [[ "${1:-}" == --help || "${1:-}" == -h ]]; then
    usage
    exit 0
fi

ALL_REGIONS=0
FORCE=0
while (( $# )); do
    case "$1" in
        --all-regions) ALL_REGIONS=1 ;;
        --force) FORCE=1 ;;
        *) usage >&2; exit 2 ;;
    esac
    shift
done

OUTPUT="${OUT_DIR}/filter13.bed"
if (( ALL_REGIONS )); then
    OUTPUT="${OUT_DIR}/filter13_extended.bed"
fi

# Activate project environment
if [[ "${CONDA_DEFAULT_ENV:-}" != "canvas-input-files" ]]; then
    set +u
    CONDA_BASE="$(conda info --base)" || exit 2
    source "${CONDA_BASE}/etc/profile.d/conda.sh" || exit 2
    conda activate canvas-input-files || exit 2
    set -u
fi

if [[ ! -f "${INPUT}" || ! -s "${INPUT}" ]]; then
    echo "ERROR: Missing or empty TSV: ${INPUT}" >&2
    exit 2
fi

if (( !FORCE )) && [[ -f "${OUTPUT}" && -s "${OUTPUT}" ]]; then
    echo "Reusing existing: ${OUTPUT}"
    exit 0
fi

mkdir -p "${OUT_DIR}"

awk -F '\t' -v all_regions="${ALL_REGIONS}" '
BEGIN { OFS = "\t" }

$1 ~ /^CEN/ || ($1 ~ /^HET/ && all_regions) {
    if (NF < 4 || $2 == "" || $3 !~ /^[0-9]+$/ || $4 !~ /^[0-9]+$/ || $3 >= $4) {
        print "ERROR: Invalid modelled region: " $0 > "/dev/stderr"
        exit 2
    }
}

$1 ~ /^CEN/ {
    print "chr" $2, $3, $4, "centromere"
}

$1 ~ /^HET/ && all_regions {
    print "chr" $2, $3, $4, "heterochromatin"
}
' "${INPUT}" > "${OUTPUT}.part" || exit 2

if [[ ! -s "${OUTPUT}.part" ]]; then
    echo "ERROR: No filter intervals generated from ${INPUT}" >&2
    rm -f -- "${OUTPUT}.part"
    exit 2
fi
mv "${OUTPUT}.part" "${OUTPUT}"

echo "Output written to ${OUTPUT}"
echo "Intervals generated: $(wc -l < "${OUTPUT}")"
