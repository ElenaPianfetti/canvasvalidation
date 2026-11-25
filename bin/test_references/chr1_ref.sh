#!/usr/bin/env bash

set -euo pipefail

REFERENCE="references/illumina_GRCh38/WholeGenomeFasta/genome.fa"
OUTPUT="references/Chr1Reference/genome.fa"

mkdir -p "$(dirname "$OUTPUT")"

if [[ ! -f "${REFERENCE}.fai" ]]; then
    samtools faidx "$REFERENCE"
fi

samtools faidx "$REFERENCE" chr1 > "$OUTPUT"

echo "Created: $OUTPUT"