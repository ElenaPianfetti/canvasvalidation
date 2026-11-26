#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Project directories
REF_DIR="${ROOT_DIR}/references"
RESULTS_DIR="${ROOT_DIR}/results"

INPUT="${REF_DIR}/GRC_GRCh38/Modeled_regions_for_GRCh38.tsv"
OUT_DIR="${RESULTS_DIR}/filter_creation/GRC_GRCh38"

ALL_REGIONS=0

case "${1:-}" in
    "")
        OUTPUT="${OUT_DIR}/filter13.bed"
        ;;
    --all-regions)
        ALL_REGIONS=1
        OUTPUT="${OUT_DIR}/filter13_extended.bed"
        ;;
    *)
        echo "Usage: $0 [--all-regions]" >&2
        exit 1
        ;;
esac

# Activate project environment
if [[ "${CONDA_DEFAULT_ENV:-}" != "canvas-input-files" ]]; then
    set +u
    CONDA_BASE="$(conda info --base)" || exit 2
    source "${CONDA_BASE}/etc/profile.d/conda.sh" || exit 2
    conda activate canvas-input-files || exit 2
    set -u
fi

mkdir -p "${OUT_DIR}"

awk -F '\t' -v all_regions="${ALL_REGIONS}" '
BEGIN { OFS = "\t" }

$1 ~ /^CEN/ {
    print "chr" $2, $3, $4, "centromere"
}

$1 ~ /^HET/ && all_regions {
    print "chr" $2, $3, $4, "heterochromatin"
}
' "${INPUT}" > "${OUTPUT}"

echo "Output written to ${OUTPUT}"
echo "Intervals generated: $(wc -l < "${OUTPUT}")"
