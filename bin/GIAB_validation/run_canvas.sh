#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

usage() {
    cat <<'USAGE'
Usage: bash bin/GIAB_validation/run_canvas.sh EXPERIMENT {10x|30x}

Run Canvas SmallPedigree-WGS with the selected reference resources.
Existing output directories are not overwritten.

Experiments:
    baseline              Original Illumina inputs
    reproduction          Regenerated historical inputs
    corrected_kmer        Modern Illumina k-mer mask
    extended_filter       Historical mask and extended exclusion filter
    combined_corrections  Modern mask and extended exclusion filter
    igenomes              iGenomes GRCh38 alignment and modern resources
    ncbi                  NCBI GRCh38 alignment and modern resources
    1000genomes           1000 Genomes GRCh38 alignment and modern resources
    ncbi_illumina_kmer    NCBI alignment, Illumina primary mask
    1000genomes_illumina_kmer  1000 Genomes alignment, Illumina primary mask
    illumina_ncbi_kmer    Illumina alignment, NCBI primary mask
    illumina_1000genomes_kmer  Illumina alignment, 1000 Genomes primary mask

Options:
    -h, --help    Show this help message
USAGE
}

if [[ $# -eq 1 && ( "$1" == --help || "$1" == -h ) ]]; then
    usage
    exit 0
fi

if [[ $# -ne 2 || ! ${2:-} =~ ^(10x|30x)$ ]]; then
    usage >&2
    exit 2
fi

EXPERIMENT="$1"
DEPTH="$2"
IMAGE="canvas:1.40.0.1613"
CANVAS="/opt/canvas/Canvas-1.40.0.1613+master_x64/Canvas.dll"
REFERENCE_NAME="illumina_GRCh38"
BUILD="hg38_kmer"
FILTER="results/filter_creation/GRC_GRCh38/filter13.bed"
KMER="results/kmer_creation/1.11/dict85M_bookkeeping/illumina_GRCh38/kmer.fa"
MODERN=0
DONOR_REFERENCE=""

case "${EXPERIMENT}" in
    baseline)
        KMER="references/illumina_GRCh38/kmer.fa"
        FILTER="references/illumina_GRCh38/filter13.bed"
        ;;
    reproduction) ;;
    corrected_kmer) MODERN=1 ;;
    extended_filter) FILTER="results/filter_creation/GRC_GRCh38/filter13_extended.bed" ;;
    combined_corrections|igenomes|ncbi|1000genomes|ncbi_illumina_kmer|1000genomes_illumina_kmer|illumina_ncbi_kmer|illumina_1000genomes_kmer)
        MODERN=1
        FILTER="results/filter_creation/GRC_GRCh38/filter13_extended.bed"
        case "${EXPERIMENT}" in
            igenomes) REFERENCE_NAME="igenomes_hg38"; BUILD="hg38" ;;
            ncbi) REFERENCE_NAME="ncbi_GRCh38"; BUILD="hg38_hs38d1" ;;
            1000genomes) REFERENCE_NAME="1000genomes_GRCh38"; BUILD="hg38_full" ;;
            ncbi_illumina_kmer) REFERENCE_NAME="ncbi_GRCh38"; BUILD="hg38_hs38d1"; DONOR_REFERENCE="illumina_GRCh38" ;;
            1000genomes_illumina_kmer) REFERENCE_NAME="1000genomes_GRCh38"; BUILD="hg38_full"; DONOR_REFERENCE="illumina_GRCh38" ;;
            illumina_ncbi_kmer) DONOR_REFERENCE="ncbi_GRCh38" ;;
            illumina_1000genomes_kmer) DONOR_REFERENCE="1000genomes_GRCh38" ;;
        esac
        ;;
    *) usage >&2; exit 2 ;;
esac

REFERENCE="references/${REFERENCE_NAME}/Sequence/WholeGenomeFasta"
GENOME_FOLDER="${REFERENCE}"
if [[ "${EXPERIMENT}" != baseline ]]; then
    GENOME_FOLDER="GIAB/canvas/resources/${REFERENCE_NAME}/Sequence/WholeGenomeFasta"
fi
if (( MODERN )); then
    KMER="results/kmer_creation/1.40/${REFERENCE_NAME}/kmer.fa"
fi
BAM_DIR="${ROOT_DIR}/GIAB/bam"
BAM_NAME="HG002_${DEPTH}_${BUILD}.marked.bam"
BAM="${BAM_DIR}/${BAM_NAME}"
SNV_VCF="GIAB/vcf/HG002_GRCh38_1_22_v4.2.1_benchmark.vcf.gz"
PLOIDY_VCF="GIAB/vcf/HG002_ploidy.vcf"
OUTPUT="GIAB/canvas/${EXPERIMENT}/${DEPTH}"

if [[ -e "${OUTPUT}" || -L "${OUTPUT}" ]]; then
    echo "ERROR: Output already exists: ${OUTPUT}. Move it before starting a new run." >&2
    exit 2
fi

INPUTS=("${BAM}" "${BAM}.bai" "${SNV_VCF}" "${SNV_VCF}.tbi" "${PLOIDY_VCF}" "${FILTER}" "${REFERENCE}/genome.fa")
if [[ "${EXPERIMENT}" == baseline ]]; then
    INPUTS+=("${REFERENCE}/GenomeSize.xml" "${KMER}")
else
    INPUTS+=("results/genome_size/${REFERENCE_NAME}/GenomeSize_annotated.xml")
    if (( !MODERN )); then
        INPUTS+=("${KMER}")
    fi
fi
for file in "${INPUTS[@]}"; do
    if [[ ! -s "${file}" ]]; then
        echo "ERROR: Missing or empty input: ${file}" >&2
        exit 2
    fi
done

source bin/lib/reproduction_helpers.sh
activate_environment
ensure_image create-genome-size:5.2.10.49 containers/create-genome-size
ensure_image "${IMAGE}" containers/canvas-1.40
ensure_index "${REFERENCE}/genome.fa"

if (( MODERN )); then
    bash bin/03a_create_kmer.sh "${REFERENCE}/genome.fa" "${REFERENCE_NAME}"
fi
ensure_index "${KMER}"

if [[ -n "${DONOR_REFERENCE}" ]]; then
    DONOR_KMER="results/kmer_creation/1.40/${DONOR_REFERENCE}/kmer.fa"
    bash bin/03a_create_kmer.sh "references/${DONOR_REFERENCE}/Sequence/WholeGenomeFasta/genome.fa" "${DONOR_REFERENCE}"
    ensure_index "${DONOR_KMER}"
    HYBRID_KMER="GIAB/canvas/resources/hybrid_kmers/${EXPERIMENT}/kmer.fa"
    python3 bin/GIAB_validation/create_hybrid_kmer.py "${KMER}" "${DONOR_KMER}" "${HYBRID_KMER}"
    KMER="${HYBRID_KMER}"
    ensure_index "${KMER}"
fi

# Require the mask and reference to describe the same contigs in the same order.
if ! diff -q <(cut -f1,2 "${REFERENCE}/genome.fa.fai") <(cut -f1,2 "${KMER}.fai") >/dev/null; then
    echo "ERROR: Reference and k-mer mask contig dictionaries differ: ${REFERENCE_NAME}" >&2
    exit 2
fi

# Stage regenerated annotations separately; never replace the original Illumina XML.
if [[ "${EXPERIMENT}" != baseline ]]; then
    mkdir -p "${GENOME_FOLDER}"
    for filename in genome.fa genome.fa.fai GenomeSize.xml; do
        source_file="${REFERENCE}/${filename}"
        if [[ "${filename}" == GenomeSize.xml ]]; then
            source_file="results/genome_size/${REFERENCE_NAME}/GenomeSize_annotated.xml"
        fi
        destination="${GENOME_FOLDER}/${filename}"
        if [[ -e "${destination}" || -L "${destination}" ]]; then
            if [[ ! "${destination}" -ef "${source_file}" ]]; then
                echo "ERROR: Conflicting staged resource: ${destination}" >&2
                exit 2
            fi
        else
            ln -sr "${source_file}" "${destination}"
        fi
    done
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
