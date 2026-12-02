#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT_DIR="${ROOT_DIR}/results/GIAB_validation"
REPORT="${OUT_DIR}/HG002_compatibility.txt"
BUILDS=(hg38 hg38_full hg38_hs38d1 hg38_kmer)
export LC_ALL=C

REF_DIR="${ROOT_DIR}/references"
BAM_DIR="${ROOT_DIR}/GIAB/bam"
VCF="${ROOT_DIR}/GIAB/vcf/HG002_GRCh38_1_22_v4.2.1_benchmark.vcf.gz"

declare -A FASTAS=(
    [hg38]="${REF_DIR}/igenomes_hg38/Sequence/WholeGenomeFasta/genome.fa"
    [hg38_full]="${REF_DIR}/1000genomes_GRCh38/Sequence/WholeGenomeFasta/genome.fa"
    [hg38_hs38d1]="${REF_DIR}/ncbi_GRCh38/Sequence/WholeGenomeFasta/genome.fa"
    [hg38_kmer]="${REF_DIR}/illumina_GRCh38/Sequence/WholeGenomeFasta/genome.fa"
)

usage() {
    cat <<'USAGE'
Usage: bash bin/GIAB_validation/check_hg002_compatibility.sh

Check eight HG002 BAMs against their respective reference FASTAs and validate the shared VCF.
Inputs are stored in GIAB/bam/, GIAB/vcf/ and references/.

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

for path in "${VCF}" "${FASTAS[@]}"; do
    if [[ ! -f "${path}" || ! -s "${path}" ]]; then
        echo "ERROR: Missing or empty input: ${path}" >&2
        exit 2
    fi
done
for build in "${BUILDS[@]}"; do
    for depth in 10x 30x; do
        bam="${BAM_DIR}/HG002_${depth}_${build}.marked.bam"
        if [[ ! -f "${bam}" || ! -s "${bam}" ]]; then
            echo "ERROR: Missing or empty input: ${bam}" >&2
            exit 2
        fi
    done
done

source "${ROOT_DIR}/bin/lib/reproduction_helpers.sh"
activate_environment

mkdir -p "${OUT_DIR}"
WORK_DIR="$(mktemp -d "${OUT_DIR}/.compatibility.XXXXXX")"
trap 'rm -rf "${WORK_DIR}"' EXIT

# Compare only contigs with actual variant records, not unused VCF header entries.
bcftools query -f '%CHROM\n' "${VCF}" | sort -u > "${WORK_DIR}/vcf_contigs.txt" || exit 2
bcftools query -l "${VCF}" > "${WORK_DIR}/vcf_samples.txt" || exit 2
if [[ ! -s "${WORK_DIR}/vcf_contigs.txt" || ! -s "${WORK_DIR}/vcf_samples.txt" ]]; then
    echo "ERROR: VCF has no variant records or sample names" >&2
    exit 2
fi

# Extract BAM sequence names and lengths independently of SAM header tag order.
bam_dictionary() {
    samtools view -H "$1" | awk -F '\t' '/^@SQ\t/ {
        sn = ln = ""
        for (i = 2; i <= NF; i++) {
            if ($i ~ /^SN:/) sn = substr($i, 4)
            if ($i ~ /^LN:/) ln = substr($i, 4)
        }
        if (sn == "" || ln !~ /^[0-9]+$/) exit 2
        print sn "\t" ln
    }' | sort
}

FAILURES=0
check_build() {
    local build="$1" fasta="${FASTAS[$1]}" bam depth status
    echo "Checking ${build}..." >&2
    echo "============================================================"
    echo "Reference: ${build}"
    echo "============================================================"
    if [[ ! -s "${fasta}.fai" || "${fasta}" -nt "${fasta}.fai" ]]; then
        echo "FASTA index missing or outdated: ${build}" >&2
        samtools faidx "${fasta}" || exit 2
    fi
    cut -f1,2 "${fasta}.fai" | sort > "${WORK_DIR}/fasta_lengths.txt" || exit 2
    cut -f1 "${WORK_DIR}/fasta_lengths.txt" > "${WORK_DIR}/fasta_contigs.txt" || exit 2
    if [[ ! -s "${WORK_DIR}/fasta_contigs.txt" ]]; then
        echo "ERROR: Empty FASTA index: ${fasta}.fai" >&2
        exit 2
    fi

    for depth in 10x 30x; do
        bam="${BAM_DIR}/HG002_${depth}_${build}.marked.bam"
        echo "BAM ${depth}:"
        samtools quickcheck "${bam}" || exit 2
        bam_dictionary "${bam}" > "${WORK_DIR}/bam_lengths.txt" || exit 2
        if [[ ! -s "${WORK_DIR}/bam_lengths.txt" ]]; then
            echo "ERROR: BAM has no sequence dictionary: ${bam}" >&2
            exit 2
        fi
        status=0
        diff -u --label FASTA --label BAM "${WORK_DIR}/fasta_lengths.txt" "${WORK_DIR}/bam_lengths.txt" || status=$?
        case "${status}" in
            0) echo "  Contig names and lengths: PASS" ;;
            1) echo "  Contig names and lengths: FAIL"; (( FAILURES += 1 )) ;;
            *) exit 2 ;;
        esac
    done

    echo "VCF:"
    comm -23 "${WORK_DIR}/vcf_contigs.txt" "${WORK_DIR}/fasta_contigs.txt" > "${WORK_DIR}/missing.txt" || exit 2
    if [[ -s "${WORK_DIR}/missing.txt" ]]; then
        echo "  Variant contigs: FAIL (missing from FASTA)"
        cat "${WORK_DIR}/missing.txt"
        echo "  Reference alleles: SKIPPED"
        (( FAILURES += 1 ))
    else
        echo "  Variant contigs: PASS"
        # Warning mode reports REF mismatches without modifying the input VCF.
        if ! bcftools norm -f "${fasta}" --check-ref w "${VCF}" -Ou > /dev/null 2> "${WORK_DIR}/norm.log"; then
            cat "${WORK_DIR}/norm.log" >&2
            exit 2
        fi
        if grep -q '^REF_MISMATCH' "${WORK_DIR}/norm.log"; then
            echo "  Reference alleles: FAIL"
            grep '^REF_MISMATCH' "${WORK_DIR}/norm.log"
            (( FAILURES += 1 ))
        else
            echo "  Reference alleles: PASS (0 mismatches)"
        fi
    fi
    echo
}

{
    echo "GIAB HG002 compatibility checks"
    echo "VCF sample(s):"
    cat "${WORK_DIR}/vcf_samples.txt"
    echo "VCF variant contigs: $(paste -sd ',' "${WORK_DIR}/vcf_contigs.txt")"
    echo
    for build in "${BUILDS[@]}"; do
        check_build "${build}"
    done
    echo "Failed checks: ${FAILURES}"
} > "${WORK_DIR}/report.txt"

mv "${WORK_DIR}/report.txt" "${REPORT}"
cat "${REPORT}"
echo "Report: ${REPORT}" >&2
if (( FAILURES > 0 )); then
    exit 1
fi
