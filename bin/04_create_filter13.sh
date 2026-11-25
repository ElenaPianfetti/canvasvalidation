#!/usr/bin/env bash

set -euo pipefail

INPUT="references/GRC_GRCh38/Modeled_regions_for_GRCh38.tsv"
OUTDIR="results/filter_creation/GRC_GRCh38"

ALL_REGIONS=0

case "${1:-}" in
    "")
        OUTPUT="$OUTDIR/filter13.bed"
        ;;
    --all-regions)
        ALL_REGIONS=1
        OUTPUT="$OUTDIR/filter13_extended.bed"
        ;;
    *)
        echo "Usage: $0 [--all-regions]" >&2
        exit 1
        ;;
esac

mkdir -p "$OUTDIR"

awk -F '\t' -v all_regions="$ALL_REGIONS" '
BEGIN { OFS = "\t" }

$1 ~ /^CEN/ {
    print "chr" $2, $3, $4, "centromere"
}

$1 ~ /^HET/ && all_regions {
    print "chr" $2, $3, $4, "heterochromatin"
}
' "$INPUT" > "$OUTPUT"

echo "Output written to $OUTPUT"
echo "Intervals generated: $(wc -l < "$OUTPUT")"