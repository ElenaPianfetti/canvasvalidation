#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT}"

if [[ $# -ne 2 || ${1:-} != baseline || ! ${2:-} =~ ^(10x|30x)$ ]]; then
    echo "Usage: $0 baseline {10x|30x}" >&2
    exit 2
fi

DEPTH="$2"
IMAGE="canvas:1.40.0.1613"
CANVAS="/opt/canvas/Canvas-1.40.0.1613+master_x64/Canvas.dll"
REFERENCE="references/illumina_GRCh38"
GENOME_FOLDER="${REFERENCE}/Sequence/WholeGenomeFasta"
KMER="${REFERENCE}/kmer.fa"
FILTER="${REFERENCE}/filter13.bed"
BAM="GIAB/bam/HG002_${DEPTH}_hg38_kmer.marked.bam"
SNV_VCF="GIAB/vcf/HG002_GRCh38_1_22_v4.2.1_benchmark.vcf.gz"
PLOIDY_VCF="GIAB/vcf/HG002_ploidy.vcf"
OUTPUT="GIAB/canvas/baseline/${DEPTH}"

for file in "${BAM}" "${BAM}.bai" "${SNV_VCF}" "${SNV_VCF}.tbi" "${PLOIDY_VCF}" "${KMER}" "${KMER}.fai" "${FILTER}" "${GENOME_FOLDER}/genome.fa" "${GENOME_FOLDER}/genome.fa.fai" "${GENOME_FOLDER}/GenomeSize.xml"; do
    if [[ ! -s "${file}" ]]; then
        echo "Missing or empty input: ${file}" >&2
        exit 2
    fi
done

if [[ -e "${OUTPUT}" ]]; then
    echo "Output already exists: ${OUTPUT}. Move it before starting a new run." >&2
    exit 2
fi
mkdir -p "$(dirname "${OUTPUT}")"

docker run --rm \
    -v /mnt/c/fastq/bam:/mnt/c/fastq/bam:ro \
    -v "${ROOT}:/work" \
    -w /work \
    --user "$(id -u):$(id -g)" \
    --entrypoint /opt/dotnet/dotnet \
    "${IMAGE}" "${CANVAS}" SmallPedigree-WGS \
    --bam "/work/${BAM}" proband HG002 \
    --sample-b-allele-vcf "/work/${SNV_VCF}" \
    --ploidy-vcf "/work/${PLOIDY_VCF}" \
    --reference "/work/${KMER}" \
    --genome-folder "/work/${GENOME_FOLDER}" \
    --filter-bed "/work/${FILTER}" \
    --output "/work/${OUTPUT}"