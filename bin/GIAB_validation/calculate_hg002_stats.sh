#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT_DIR="${ROOT_DIR}/results/GIAB_validation"
REPORT="${OUT_DIR}/HG002_fastq_stats.tsv"

usage() {
    cat <<'USAGE'
Usage: bash bin/GIAB_validation/calculate_hg002_stats.sh --fastqs DIRECTORY [--force]

Calculate statistics for all 68 original HG002 FASTQs.

Options:
    --fastqs DIRECTORY    Input directory (required)
    --force               Regenerate existing report
    -h, --help            Show this help message
USAGE
}

FASTQS=""
FORCE=0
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
        --force) FORCE=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
done

if [[ -z "${FASTQS}" ]]; then
    usage >&2
    exit 2
fi

if [[ "${FORCE}" -eq 0 && -s "${REPORT}" ]]; then
    echo "Reusing existing: ${REPORT}"
    exit 0
fi

# Use explicit filenames to exclude unrelated FASTQs.
FILES=()
for lane in L001 L002; do
    for mate in 1 2; do
        for chunk in {001..017}; do
            name="D1_S1_${lane}_R${mate}_${chunk}.fastq.gz"
            if [[ ! -f "${FASTQS}/${name}" || ! -s "${FASTQS}/${name}" ]]; then
                echo "ERROR: Missing or empty FASTQ: ${FASTQS}/${name}" >&2
                exit 2
            fi
            FILES+=("${name}")
        done
    done
done

source "${ROOT_DIR}/bin/lib/reproduction_helpers.sh"
activate_environment

mkdir -p "${OUT_DIR}"
# Run inside the input directory so report filenames are independent of its location.
(cd "${FASTQS}" && seqkit stats -j 8 -T "${FILES[@]}") > "${REPORT}.part" || exit 2
mv "${REPORT}.part" "${REPORT}"
echo "Statistics: ${REPORT}"
