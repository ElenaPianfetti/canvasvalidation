#!/usr/bin/env bash

set -euo pipefail

usage() {
    cat <<'EOF'
Usage: bash bin/03d_inspect_kmer.sh <reference> <generated> <region> [region ...]

Inspect nucleotide and case differences in selected mask regions.

Arguments:
    reference       Reference k-mer FASTA
    generated       Generated k-mer FASTA
    region         SAMtools region (e.g. chr13:70441854-70441854)

Options:
    -h, --help     Show this help message
EOF
}

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    usage
    exit 0
fi

if [[ $# -lt 3 ]]; then
    usage >&2
    exit 2
fi

REFERENCE="$1"
GENERATED="$2"
shift 2

# Activate project environment
if [[ "${CONDA_DEFAULT_ENV:-}" != "canvas-input-files" ]]; then
    set +u
    CONDA_BASE="$(conda info --base)" || exit 2
    source "${CONDA_BASE}/etc/profile.d/conda.sh" || exit 2
    conda activate canvas-input-files || exit 2
    set -u
fi

for fasta in "${REFERENCE}" "${GENERATED}"; do
    if [[ ! -f "${fasta}" || ! -s "${fasta}" ]]; then
        echo "ERROR: Missing or empty FASTA: ${fasta}" >&2
        exit 2
    fi

    if [[ ! -s "${fasta}.fai" || "${fasta}" -nt "${fasta}.fai" ]]; then
        samtools faidx "${fasta}" || exit 2
    fi
done

echo "FASTA 1: ${REFERENCE}"
echo "FASTA 2: ${GENERATED}"
echo

for region in "$@"; do
    echo "=== ${region} ==="

    reference_sequence=$(samtools faidx "${REFERENCE}" "${region}" | tail -n +2 | tr -d '\n\r') || exit 2
    generated_sequence=$(samtools faidx "${GENERATED}" "${region}" | tail -n +2 | tr -d '\n\r') || exit 2

    if [[ -z "${reference_sequence}" || -z "${generated_sequence}" ]]; then
        echo "ERROR: Empty sequence for ${region}" >&2
        exit 2
    fi

    printf "FASTA 1: %s\n" "${reference_sequence}"
    printf "FASTA 2: %s\n" "${generated_sequence}"

    if [[ "${reference_sequence}" == "${generated_sequence}" ]]; then
        echo "MATCH"
    elif [[ "${reference_sequence^^}" == "${generated_sequence^^}" ]]; then
        echo "CASE DIFFERENCE"
    else
        echo "NUCLEOTIDE DIFFERENCE"
    fi

    echo
done
