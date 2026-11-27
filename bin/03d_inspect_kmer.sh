#!/usr/bin/env bash

set -euo pipefail

usage() {
    cat <<'EOF'
Usage: bash bin/03d_inspect_kmer.sh <kmer1.fa> <kmer2.fa> <region> [region ...]

Inspect nucleotide and case differences in selected mask regions.

Arguments:
    kmer1.fa       First k-mer FASTA
    kmer2.fa       Second k-mer FASTA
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

KMER1="$1"
KMER2="$2"
shift 2

# Activate project environment
if [[ "${CONDA_DEFAULT_ENV:-}" != "canvas-input-files" ]]; then
    set +u
    CONDA_BASE="$(conda info --base)" || exit 2
    source "${CONDA_BASE}/etc/profile.d/conda.sh" || exit 2
    conda activate canvas-input-files || exit 2
    set -u
fi

for fasta in "${KMER1}" "${KMER2}"; do
    if [[ ! -f "${fasta}" ]]; then
        echo "ERROR: FASTA not found: ${fasta}" >&2
        exit 1
    fi

    if [[ ! -f "${fasta}.fai" || "${fasta}" -nt "${fasta}.fai" ]]; then
        samtools faidx "${fasta}"
    fi
done

echo "FASTA 1: ${KMER1}"
echo "FASTA 2: ${KMER2}"
echo

for region in "$@"; do
    echo "=== ${region} ==="

    seq1=$(samtools faidx "${KMER1}" "${region}" | tail -n +2 | tr -d '\n\r')
    seq2=$(samtools faidx "${KMER2}" "${region}" | tail -n +2 | tr -d '\n\r')

    if [[ -z "${seq1}" || -z "${seq2}" ]]; then
        echo "ERROR: Empty sequence for ${region}" >&2
        exit 1
    fi

    printf "FASTA 1: %s\n" "${seq1}"
    printf "FASTA 2: %s\n" "${seq2}"

    if [[ "${seq1}" == "${seq2}" ]]; then
        echo "MATCH"
    elif [[ "${seq1^^}" == "${seq2^^}" ]]; then
        echo "CASE DIFFERENCE"
    else
        echo "NUCLEOTIDE DIFFERENCE"
    fi

    echo
done
