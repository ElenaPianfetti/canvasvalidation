#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUTPUT_DIR="${ROOT}/GIAB/benchmark/v5.0q"

BASE_URL="https://ftp-trace.ncbi.nlm.nih.gov/giab/ftp/release/AshkenazimTrio/HG002_NA24385_son/v5.0q"
PREFIX="HG002_GRCh38_v5.0q_stvar"

mkdir -p "${OUTPUT_DIR}"

for suffix in vcf.gz vcf.gz.tbi benchmark.bed; do
    filename="${PREFIX}.${suffix}"

    if [[ -s "${OUTPUT_DIR}/${filename}" ]]; then
        echo "Already downloaded: ${filename}"
        continue
    fi

    echo "Downloading ${filename}"
    wget -c "${BASE_URL}/${filename}" -O "${OUTPUT_DIR}/${filename}.part"
    mv "${OUTPUT_DIR}/${filename}.part" "${OUTPUT_DIR}/${filename}"
done

gzip -t "${OUTPUT_DIR}/${PREFIX}.vcf.gz"

echo "HG002 v5.0q SV benchmark downloaded"
