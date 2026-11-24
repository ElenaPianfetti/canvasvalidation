#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

VERSION="1.40"
IMAGE="canvas:1.40.0.1613"
OUTPUT_BASE="$PROJECT_DIR/results/kmer_creation"

usage() {
    cat <<EOF
Usage:
  bash bin/03a_createkmer.sh <reference.fa> <output_name>

Output:
  results/kmer_creation/$VERSION/<output_name>/kmer.fa
EOF
}

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    usage
    exit 0
fi

if [[ $# -ne 2 ]]; then
    usage >&2
    exit 2
fi

REF="$1"
OUTPUT_NAME="$2"

# Validate output name
if [[ ! "$OUTPUT_NAME" =~ ^[A-Za-z0-9_-]+$ ]]; then
    echo "ERROR: Invalid output name: $OUTPUT_NAME" >&2
    exit 2
fi

# Validate reference
if [[ ! -f "$REF" ]]; then
    echo "ERROR: Reference FASTA not found: $REF" >&2
    exit 1
fi

REF="$(realpath "$REF")"

# Check Docker
command -v docker >/dev/null || {
    echo "ERROR: Docker is not installed" >&2
    exit 1
}

docker image inspect "$IMAGE" >/dev/null 2>&1 || {
    echo "ERROR: Docker image not found: $IMAGE" >&2
    exit 1
}

# Resolve output directory
OUT_DIR="$OUTPUT_BASE/$VERSION/$OUTPUT_NAME"

# Avoid overwriting previous results
if [[ -e "$OUT_DIR/kmer.fa" ]]; then
    echo "ERROR: Output already exists: $OUT_DIR/kmer.fa" >&2
    exit 1
fi

mkdir -p "$OUT_DIR"

echo "=== Canvas k-mer generation ==="
echo "Version:   $VERSION"
echo "Reference: $REF"
echo "Image:     $IMAGE"
echo "Output:    $OUT_DIR/kmer.fa"
echo

# Generate kmer.fa
docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$REF:/reference/$(basename "$REF"):ro" \
    -v "$OUT_DIR:/output" \
    "$IMAGE" \
    "/reference/$(basename "$REF")" \
    /output/kmer.fa

if [[ ! -s "$OUT_DIR/kmer.fa" ]]; then
    echo "ERROR: kmer.fa was not generated or is empty" >&2
    exit 1
fi

echo
echo "SUCCESS: Generated kmer.fa"
ls -lh "$OUT_DIR/kmer.fa"
