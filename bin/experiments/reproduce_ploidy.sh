#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

# Project directories
REF_DIR="references"
ILLUMINA_DIR="${REF_DIR}/illumina_GRCh38"

usage() {
    cat <<'EOF'
Usage: bash bin/experiments/reproduce_ploidy.sh [--force]

Generate ploidy VCFs and compare them with the committed nf-core templates.

Options:
    --force        Regenerate existing outputs
    -h, --help     Show this help message
EOF
}

FORCE_ARGS=()
case "${1:-}" in
    --force) FORCE_ARGS=(--force); shift ;;
    -h|--help) usage; exit 0 ;;
esac
if (( $# )); then
    usage >&2
    exit 2
fi

source "${ROOT_DIR}/bin/lib/reproduction_helpers.sh"
activate_environment

mkdir -p "${REF_DIR}/GRC_GRCh38"
if [[ ! -s "${REF_DIR}/GRC_GRCh38/PAR_GRCh38.tsv" ]]; then
    cp bin/data/PAR_GRCh38.tsv "${REF_DIR}/GRC_GRCh38/PAR_GRCh38.tsv"
fi
ensure_index "${ILLUMINA_DIR}/Sequence/WholeGenomeFasta/genome.fa"
python3 bin/05_create_ploidy.py "${ILLUMINA_DIR}/Sequence/WholeGenomeFasta/genome.fa.fai" "${REF_DIR}/GRC_GRCh38/PAR_GRCh38.tsv" GRCh38 "${FORCE_ARGS[@]}"
for sex in male female; do
    [[ -s "bin/data/nf-core_ploidy/$sex.vcf" ]] || { echo "Missing bin/data/nf-core_ploidy/$sex.vcf" >&2; exit 2; }
done
{
    for sex in male female; do
        echo "$sex: bin/data/nf-core_ploidy/$sex.vcf"
        if diff -u "bin/data/nf-core_ploidy/${sex}.vcf" "results/ploidy_creation/GRCh38/ploidy_${sex}.vcf"; then
            echo MATCH
        else
            rc=$?; [[ "$rc" == 1 ]] || exit "$rc"; echo DIFFERENT
        fi
    done
} > results/ploidy_creation/GRCh38/comparison.txt
