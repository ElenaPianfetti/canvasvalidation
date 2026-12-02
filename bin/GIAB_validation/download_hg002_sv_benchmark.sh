#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUTPUT_DIR="${ROOT_DIR}/GIAB/benchmark/v5.0q"

BASE_URL="https://ftp-trace.ncbi.nlm.nih.gov/giab/ftp/release/AshkenazimTrio/HG002_NA24385_son/v5.0q"
PREFIX="HG002_GRCh38_v5.0q_stvar"

usage() {
    cat <<'USAGE'
Usage: bash bin/GIAB_validation/download_hg002_sv_benchmark.sh

Download the HG002 GRCh38 v5.0q structural variant benchmark and benchmark regions.

Options:
    -h, --help    Show this help message
USAGE
}

if [[ $# -eq 1 && ( "$1" == --help || "$1" == -h ) ]]; then
    usage
    exit 0
fi
if (( $# )); then
    usage >&2
    exit 2
fi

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
