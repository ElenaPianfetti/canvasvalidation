#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Project directories
REF_DIR="${ROOT_DIR}/references"

export LC_ALL=C
source "${ROOT_DIR}/bin/lib/reference_checks.sh"

usage() {
    cat <<'EOF'
Usage: bash bin/01a_check_reference.sh <reference> <test> [--baseline BASELINE] [--normalize-contig-names]

Compare reference genome structure and sequences against an Illumina baseline.

Arguments:
    reference      igenomes_hg38, 1000genomes_GRCh38, ncbi_GRCh38, igenomes_hg19,
                   illumina_hg19, illumina_GRCh37, illumina_GRCh38
    test           Comparison to run (see below)

Options:
    --baseline BASELINE       illumina_GRCh38, illumina_hg19 or illumina_GRCh37
                              Default: illumina_GRCh38 for GRCh38; illumina_hg19 for hg19/GRCh37
    --normalize-contig-names  Compare canonical chromosome aliases
    -h, --help     Show this help message

Tests:
  fai          Compare contig names, lengths, order
  dict         Compare original dictionary MD5 checksums
  chr1         Compare uppercase-normalized chr1 sequence
  normalized   Compare all contigs after IUPAC-to-N normalization
  shared       Compare normalized sequences of shared contigs
  knownbases   Compare chr1 A/C/G/T base counts
  all          Run every test

Examples:
  bash bin/01a_check_reference.sh igenomes_hg38 fai
  bash bin/01a_check_reference.sh igenomes_hg38 normalized
  bash bin/01a_check_reference.sh igenomes_hg38 all
  bash bin/01a_check_reference.sh ncbi_GRCh38 shared
EOF
}

if [[ $# -eq 1 && ( "$1" == "--help" || "$1" == "-h" ) ]]; then
    usage
    exit 0
fi

if [[ $# -lt 2 ]]; then
    usage >&2
    exit 2
fi

REFERENCE="$1"
TEST="$2"
shift 2
BASELINE=""
NORMALIZE_NAMES=0
while (( $# > 0 )); do
    case "$1" in
        --baseline)
            if [[ $# -lt 2 || -z "${2:-}" || "${2:-}" == -* ]]; then
                usage >&2
                exit 2
            fi
            BASELINE="$2"
            shift 2
            ;;
        --normalize-contig-names)
            NORMALIZE_NAMES=1
            shift
            ;;
        *)
            usage >&2
            exit 2
            ;;
    esac
done

case "${REFERENCE}" in
    igenomes_hg38|1000genomes_GRCh38|ncbi_GRCh38|igenomes_hg19)
        REF="${REF_DIR}/${REFERENCE}/genome.fa"
        ;;
    illumina_hg19|illumina_GRCh37|illumina_GRCh38)
        REF="${REF_DIR}/${REFERENCE}/WholeGenomeFasta/genome.fa"
        ;;
    *)
        usage >&2
        exit 2
        ;;
esac

case "${REFERENCE}" in
    *hg19|*GRCh37) DEFAULT_BASELINE=illumina_hg19 ;;
    *) DEFAULT_BASELINE=illumina_GRCh38 ;;
esac
BASELINE="${BASELINE:-${DEFAULT_BASELINE}}"
case "${BASELINE}" in
    illumina_GRCh38|illumina_hg19|illumina_GRCh37) ;;
    *)
        usage >&2
        exit 2
        ;;
esac
if [[ "${DEFAULT_BASELINE}" == illumina_GRCh38 && "${BASELINE}" != illumina_GRCh38 ]] ||
   [[ "${DEFAULT_BASELINE}" == illumina_hg19 && "${BASELINE}" == illumina_GRCh38 ]]; then
    echo "ERROR: Reference and baseline must belong to the same assembly family" >&2
    exit 2
fi
ILLUMINA_REF="${REF_DIR}/${BASELINE}/WholeGenomeFasta/genome.fa"

case "${TEST}" in
    fai|dict|chr1|normalized|shared|knownbases|all) ;;
    *)
        usage >&2
        exit 2
        ;;
esac

# Activate project environment
if [[ "${CONDA_DEFAULT_ENV:-}" != "canvas-input-files" ]]; then
    set +u
    CONDA_BASE="$(conda info --base)" || exit 2
    source "${CONDA_BASE}/etc/profile.d/conda.sh" || exit 2
    conda activate canvas-input-files || exit 2
    set -u
fi

# Generate missing or outdated metadata from the downloaded FASTAs.
for fasta in "${ILLUMINA_REF}" "${REF}"; do
    if [[ ! -f "${fasta}" || ! -s "${fasta}" ]]; then
        echo "ERROR: Missing or empty FASTA: ${fasta}" >&2
        exit 2
    fi
    if [[ ! -s "${fasta}.fai" || "${fasta}" -nt "${fasta}.fai" ]]; then
        echo "Fasta index is missing, running samtools faidx" >&2
        samtools faidx "${fasta}" || exit 2
    fi
    if [[ "${TEST}" == dict || "${TEST}" == all ]]; then
        dict="$(dirname "${fasta}")/genome.dict"
        if [[ ! -s "${dict}" || "${fasta}" -nt "${dict}" ]]; then
            echo "Fasta dict is missing, running samtools dict" >&2
            samtools dict "${fasta}" > "${dict}.part" || exit 2
            mv "${dict}.part" "${dict}"
        fi
    fi
done

load_contig_maps || exit 2

echo "Reference: ${REFERENCE}"
echo "Baseline:  ${BASELINE}"
echo "Normalize contig names: ${NORMALIZE_NAMES}"
echo "Input:     ${REF}"
echo "Illumina:  ${ILLUMINA_REF}"
echo

run_test() {
    case "$1" in
        fai)        check_fai ;;
        dict)       check_dict ;;
        chr1)       check_chr1 ;;
        normalized) check_normalized ;;
        shared)     check_shared ;;
        knownbases) check_knownbases ;;
    esac
}

if [[ "${TEST}" == "all" ]]; then
    failures=0
    errors=0
    for test_name in fai dict chr1 normalized shared knownbases; do
        if run_test "${test_name}"; then
            :
        else
            rc=$?
            echo "Test ${test_name} returned status ${rc}"
            (( failures += 1 ))
            if (( rc != 1 )); then
                (( errors += 1 ))
            fi
        fi
        echo
    done

    echo "Tests with differences or errors: ${failures}"
    if (( errors > 0 )); then
        exit 2
    fi
    (( failures == 0 ))
else
    run_test "${TEST}"
fi
