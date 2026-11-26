#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

OUTPUT_BASE="$PROJECT_DIR/results/genome_size"
IMAGE="create-genome-size:5.2.10.49"

usage() {
    echo "Usage: $0 <reference.fa> <output_name> <GRCh37|GRCh38> [--force]"
    echo "  --force  Remove existing GenomeSize.xml and regenerate it"
    echo "Example: $0 references/illumina_GRCh38/WholeGenomeFasta/genome.fa illumina_GRCh38 GRCh38"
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

# Validate reference
if [[ ! -f "$REF" ]]; then
    echo "ERROR: Reference FASTA not found: $REF" >&2
    exit 1
fi

if [[ "$BUILD" != "GRCh37" && "$BUILD" != "GRCh38" ]]; then
    echo "ERROR: Build must be GRCh37 or GRCh38" >&2
    exit 2
fi

if [[ ! "$OUTPUT_NAME" =~ ^[A-Za-z0-9_-]+$ ]]; then
    echo "ERROR: Invalid output directory name" >&2
    exit 2
fi

REF="$(realpath "$REF")"

OUT_DIR="$OUTPUT_BASE/$OUTPUT_NAME"
mkdir -p "$OUT_DIR"

echo "Reference: $REF"
echo "Output:    $OUT_DIR"
echo "Build:     $BUILD"
echo

XML="$OUT_DIR/GenomeSize.xml"

if [[ "$FORCE" == false && -s "$XML" ]]; then
    echo "Reusing existing: $XML"
    exit 0
fi

# Remove an existing output only when forced or empty.
rm -f -- "$XML"

# Generate GenomeSize.xml
docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$REF:/reference/$(basename "$REF"):ro" \
    -v "$OUT_DIR:/output" \
    "$IMAGE" \
    -s "Homo sapiens (NCBI $BUILD)" \
    -g /reference \
    -out /output

if [[ ! -s "$XML" ]]; then
    echo "ERROR: GenomeSize.xml was not generated or is empty" >&2
    exit 1
fi

echo "Generated: $XML"
