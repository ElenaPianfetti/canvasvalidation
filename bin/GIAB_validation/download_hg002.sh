#!/usr/bin/env bash

set -euo pipefail

BASE_URL="s3://giab/data/AshkenazimTrio/HG002_NA24385_son/NIST_Illumina_2x250bps/reads"

usage() {
    cat <<'EOF'
Usage: bash bin/GIAB_validation/download_hg002_fastqs.sh --fastqs DIRECTORY

Download original GIAB HG002 paired FASTQs and published checksum files.

Options:
    --fastqs DIRECTORY    Destination directory (required)
    -h, --help            Show this help message
EOF
}

FASTQS=""
while (( $# )); do
    case "$1" in
        --fastqs)
            if [[ $# -lt 2 || -z "${2:-}" || "${2:-}" == -* ]]; then
                usage >&2
                exit 2
            fi
            FASTQS="$2"
            shift 2
            ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
done

if [[ -z "${FASTQS}" ]]; then
    usage >&2
    exit 2
fi

# Activate project environment
if [[ "${CONDA_DEFAULT_ENV:-}" != "canvas-input-files" ]]; then
    set +u
    CONDA_BASE="$(conda info --base)" || exit 2
    source "${CONDA_BASE}/etc/profile.d/conda.sh" || exit 2
    conda activate canvas-input-files || exit 2
    set -u
fi

mkdir -p "${FASTQS}"

# Download to a temporary file before replacing the final path.
download() {
    local name="$1"
    if [[ -s "${FASTQS}/${name}" ]]; then
        echo "Reusing existing: ${FASTQS}/${name}"
        return
    fi
    aws s3 cp "${BASE_URL}/${name}" "${FASTQS}/${name}.part" --no-sign-request
    mv "${FASTQS}/${name}.part" "${FASTQS}/${name}"
}

for name in md5_orig 004to016corrected.md5sum; do
    download "${name}"
done

for lane in L001 L002; do
    for number in {001..017}; do
        for mate in 1 2; do
            download "D1_S1_${lane}_R${mate}_${number}.fastq.gz"
        done
    done
done
