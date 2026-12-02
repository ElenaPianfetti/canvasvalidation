#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

usage() {
    cat <<'USAGE'
Usage: bash bin/GIAB_validation/run_canvas.sh baseline {10x|30x}

Run Canvas SmallPedigree-WGS using the original Illumina GRCh38 inputs.
Existing output directories are not overwritten.

Options:
    -h, --help    Show this help message
USAGE
}

if [[ $# -eq 1 && ( "$1" == --help || "$1" == -h ) ]]; then
    usage
    exit 0
fi

if [[ $# -ne 2 || ${1:-} != baseline || ! ${2:-} =~ ^(10x|30x)$ ]]; then
    usage >&2
    exit 2
fi

DEPTH="$2"
IMAGE="canvas:1.40.0.1613"
CANVAS="/opt/canvas/Canvas-1.40.0.1613+master_x64/Canvas.dll"
REFERENCE="references/illumina_GRCh38"
GENOME_FOLDER="${REFERENCE}/Sequence/WholeGenomeFasta"
KMER="${REFERENCE}/kmer.fa"
FILTER="${REFERENCE}/filter13.bed"
BAM_DIR="${ROOT_DIR}/GIAB/bam"
BAM_NAME="HG002_${DEPTH}_hg38_kmer.marked.bam"
BAM="${BAM_DIR}/${BAM_NAME}"
SNV_VCF="GIAB/vcf/HG002_GRCh38_1_22_v4.2.1_benchmark.vcf.gz"
PLOIDY_VCF="GIAB/vcf/HG002_ploidy.vcf"
OUTPUT="GIAB/canvas/baseline/${DEPTH}"

INPUTS=(
    "${BAM}" "${BAM}.bai" "${SNV_VCF}" "${SNV_VCF}.tbi" "${PLOIDY_VCF}"
    "${KMER}" "${KMER}.fai" "${FILTER}"
    "${GENOME_FOLDER}/genome.fa" "${GENOME_FOLDER}/genome.fa.fai" "${GENOME_FOLDER}/GenomeSize.xml"
)
for file in "${INPUTS[@]}"; do
    if [[ ! -s "${file}" ]]; then
        echo "ERROR: Missing or empty input: ${file}" >&2
        exit 2
    fi
done

if [[ -e "${OUTPUT}" ]]; then
    echo "ERROR: Output already exists: ${OUTPUT}. Move it before starting a new run." >&2
    exit 2
fi
# Resolve the BAM directory so the mount also works when GIAB/bam is a symbolic link.
BAM_DIR="$(realpath -e -- "${BAM_DIR}")" || exit 2
mkdir -p "$(dirname "${OUTPUT}")"

docker run --rm \
    -v "${BAM_DIR}:/bam:ro" \
    -v "${ROOT_DIR}:/work" \
    -w /work \
    --user "$(id -u):$(id -g)" \
    --entrypoint /opt/dotnet/dotnet \
    "${IMAGE}" "${CANVAS}" SmallPedigree-WGS \
    --bam "/bam/${BAM_NAME}" proband HG002 \
    --sample-b-allele-vcf "/work/${SNV_VCF}" \
    --ploidy-vcf "/work/${PLOIDY_VCF}" \
    --reference "/work/${KMER}" \
    --genome-folder "/work/${GENOME_FOLDER}" \
    --filter-bed "/work/${FILTER}" \
    --output "/work/${OUTPUT}"
