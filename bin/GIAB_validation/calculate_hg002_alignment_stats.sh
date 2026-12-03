#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BAM_DIR="${ROOT_DIR}/GIAB/bam"
OUT_DIR="${ROOT_DIR}/results/GIAB_validation/alignment_stats"
BUILDS=(hg38 hg38_full hg38_hs38d1 hg38_kmer)
THREADS=8
FORCE=false
export LC_ALL=C

usage() {
    echo "Usage: bash bin/GIAB_validation/calculate_hg002_alignment_stats.sh [--force]"
    echo "Generate BAM indexes and alignment statistics for all eight HG002 BAMs."
    echo "Existing nonempty outputs newer than their BAM are reused unless --force is supplied."
}

case "${1:-}" in
    -h|--help) usage; exit 0 ;;
    --force) FORCE=true; shift ;;
esac
if (( $# )); then usage >&2; exit 2; fi

for build in "${BUILDS[@]}"; do
    for depth in 10x 30x; do
        bam="${BAM_DIR}/HG002_${depth}_${build}.marked.bam"
        if [[ ! -s "${bam}" ]]; then
            echo "ERROR: Missing or empty BAM: ${bam}" >&2
            exit 2
        fi
    done
done

source "${ROOT_DIR}/bin/lib/reproduction_helpers.sh"
activate_environment
mkdir -p "${OUT_DIR}"
TEMP=""
trap 'if [[ -n "${TEMP}" ]]; then rm -f -- "${TEMP}"; fi' EXIT

needs_update() {
    [[ "${FORCE}" == true || ! -s "$1" || "$2" -nt "$1" ]]
}

write_report() {
    local output="$1" bam="$2"
    shift 2
    if needs_update "${output}" "${bam}"; then
        TEMP="$(mktemp "${output}.XXXXXX")"
        "$@" > "${TEMP}"
        [[ -s "${TEMP}" ]]
        mv -f -- "${TEMP}" "${output}"
        TEMP=""
    fi
}

for build in "${BUILDS[@]}"; do
    for depth in 10x 30x; do
        sample="HG002_${depth}_${build}"
        bam="${BAM_DIR}/${sample}.marked.bam"
        index="${bam}.bai"
        prefix="${OUT_DIR}/${sample}"
        echo "Processing ${sample}..."
        samtools quickcheck -v "${bam}"
        if needs_update "${index}" "${bam}"; then
            TEMP="$(mktemp "${index}.XXXXXX")"
            samtools index -@ "${THREADS}" -b -o "${TEMP}" "${bam}"
            [[ -s "${TEMP}" ]]
            mv -f -- "${TEMP}" "${index}"
            TEMP=""
        fi
        write_report "${prefix}_flagstat.txt" "${bam}" samtools flagstat -@ "${THREADS}" "${bam}"
        write_report "${prefix}_stats.txt" "${bam}" samtools stats -@ "${THREADS}" "${bam}"
        write_report "${prefix}_idxstats.txt" "${bam}" samtools idxstats "${bam}"
        write_report "${prefix}_coverage.tsv" "${bam}" samtools coverage "${bam}"
    done
done

echo "Alignment statistics saved in ${OUT_DIR}"
