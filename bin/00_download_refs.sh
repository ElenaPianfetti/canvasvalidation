#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Project directories
REF_DIR="${ROOT_DIR}/references"
RELEASE_DIR="${ROOT_DIR}/releases"

usage() {
    cat <<'EOF'
Usage: bash bin/00_download_refs.sh

Download reference genomes, assembly annotations, Canvas source and historical releases.

Options:
    -h, --help     Show this help message
EOF
}

if [[ "${1:-}" == --help || "${1:-}" == -h ]]; then
    usage
    exit 0
fi

if (( $# > 0 )); then
    usage >&2
    exit 2
fi

# Activate project environment
if [[ "${CONDA_DEFAULT_ENV:-}" != "canvas-input-files" ]]; then
    set +u
    CONDA_BASE="$(conda info --base)" || exit 2
    source "${CONDA_BASE}/etc/profile.d/conda.sh" || exit 2
    conda activate canvas-input-files || exit 2
    set -u
fi

mkdir -p "${REF_DIR}"/{1000genomes_GRCh38,ncbi_GRCh38}/Sequence/WholeGenomeFasta

# Illumina Canvas references
ILLUMINA_BASE_URL="s3://canvas-cnv-public"

for BUILD in GRCh38 GRCh37 hg19; do
    echo "Downloading Illumina Canvas ${BUILD}..."

    OUT_DIR="${REF_DIR}/illumina_${BUILD}"
    mkdir -p "${OUT_DIR}/Sequence/WholeGenomeFasta"

    aws s3 sync "${ILLUMINA_BASE_URL}/${BUILD}/WholeGenomeFasta/" "${OUT_DIR}/Sequence/WholeGenomeFasta/" --no-sign-request
    aws s3 sync "${ILLUMINA_BASE_URL}/${BUILD}/" "${OUT_DIR}/" --exclude 'WholeGenomeFasta/*' --no-sign-request
done

# iGenomes UCSC references
IGENOMES_BASE_URL="s3://ngi-igenomes/igenomes/Homo_sapiens/UCSC"

for BUILD in hg38 hg19; do
    echo "Downloading iGenomes UCSC ${BUILD}..."

    OUT_DIR="${REF_DIR}/igenomes_${BUILD}/Sequence/WholeGenomeFasta"
    mkdir -p "${OUT_DIR}"

    if [[ ! -s "${OUT_DIR}/genome.fa" ]]; then
        aws s3 cp \
        "${IGENOMES_BASE_URL}/${BUILD}/Sequence/BWAIndex/genome.fa" \
        "${OUT_DIR}/genome.fa.part" \
        --no-sign-request

        mv "${OUT_DIR}/genome.fa.part" "${OUT_DIR}/genome.fa"
    fi
done

# 1000 Genomes GRCh38 full analysis set plus decoy and HLA
echo "Downloading 1000 Genomes GRCh38..."
OUT_DIR="${REF_DIR}/1000genomes_GRCh38/Sequence/WholeGenomeFasta"

if [[ ! -s "${OUT_DIR}/genome.fa" ]]; then
    aws s3 cp \
        s3://1000genomes/technical/reference/GRCh38_reference_genome/GRCh38_full_analysis_set_plus_decoy_hla.fa \
        "${OUT_DIR}/genome.fa.part" \
        --no-sign-request

    mv "${OUT_DIR}/genome.fa.part" "${OUT_DIR}/genome.fa"
fi

# NCBI GRCh38 no ALT plus hs38d1 analysis set
echo "Downloading NCBI GRCh38..."
OUT_DIR="${REF_DIR}/ncbi_GRCh38/Sequence/WholeGenomeFasta"

NCBI_URL="https://ftp.ncbi.nlm.nih.gov/genomes/all/GCA/000/001/405/GCA_000001405.15_GRCh38/seqs_for_alignment_pipelines.ucsc_ids/GCA_000001405.15_GRCh38_no_alt_plus_hs38d1_analysis_set.fna.gz"

if [[ ! -s "${OUT_DIR}/genome.fa" ]]; then
    wget -c "${NCBI_URL}" -O "${OUT_DIR}/genome.fa.gz"

    gzip -dc "${OUT_DIR}/genome.fa.gz" > "${OUT_DIR}/genome.fa.part"

    mv "${OUT_DIR}/genome.fa.part" "${OUT_DIR}/genome.fa"

    rm "${OUT_DIR}/genome.fa.gz"
fi

# GRC centromere and heterochromatin annotations
echo "Downloading GRC reference for centromeres and heterochromatin regions"
mkdir -p "${REF_DIR}/GRC_GRCh38"

GRC_URL="https://www.ncbi.nlm.nih.gov/projects/genome/assembly/grc/human/data/38/Modeled_regions_for_GRCh38.tsv"
wget "${GRC_URL}" -O "${REF_DIR}/GRC_GRCh38/Modeled_regions_for_GRCh38.tsv"

# UCSC assembly gap annotations
UCSC_BASE_URL="https://hgdownload.soe.ucsc.edu/goldenPath"
for BUILD in hg19 hg38; do
    echo "Downloading UCSC ${BUILD} assembly gap annotations..."

    OUT_DIR="${REF_DIR}/UCSC_${BUILD}"
    mkdir -p "${OUT_DIR}"

    if [[ ! -s "${OUT_DIR}/gap.txt" ]]; then
        wget -c "${UCSC_BASE_URL}/${BUILD}/database/gap.txt.gz" -O "${OUT_DIR}/gap.txt.gz"

        gzip -dc "${OUT_DIR}/gap.txt.gz" > "${OUT_DIR}/gap.txt.part"

        mv "${OUT_DIR}/gap.txt.part" "${OUT_DIR}/gap.txt"

        rm "${OUT_DIR}/gap.txt.gz"
    fi
done

# UCSC hg38 centromere annotations
echo "Downloading UCSC hg38 centromere annotations..."
OUT_DIR="${REF_DIR}/UCSC_hg38"

if [[ ! -s "${OUT_DIR}/centromeres.txt" ]]; then
    wget -c "${UCSC_BASE_URL}/hg38/database/centromeres.txt.gz" -O "${OUT_DIR}/centromeres.txt.gz"

    gzip -dc "${OUT_DIR}/centromeres.txt.gz" > "${OUT_DIR}/centromeres.txt.part"

    mv "${OUT_DIR}/centromeres.txt.part" "${OUT_DIR}/centromeres.txt"

    rm "${OUT_DIR}/centromeres.txt.gz"
fi

# Canvas source history (including tags), pinned to the investigated revision.
CANVAS_SOURCE_DIR="${REF_DIR}/canvas_source"
CANVAS_REVISION="7d032d8c43bb241cf62404c298d48bbd05cb1082"

if [[ ! -d "${CANVAS_SOURCE_DIR}/.git" ]]; then
    git clone https://github.com/Illumina/canvas.git "${CANVAS_SOURCE_DIR}"
fi

if [[ -n "$(git -C "${CANVAS_SOURCE_DIR}" status --porcelain)" ]]; then
    echo "ERROR: Canvas source checkout contains local changes: ${CANVAS_SOURCE_DIR}" >&2
    exit 2
fi

if ! git -C "${CANVAS_SOURCE_DIR}" cat-file -e "${CANVAS_REVISION}^{commit}" 2>/dev/null; then
    git -C "${CANVAS_SOURCE_DIR}" fetch --tags origin
fi

git -C "${CANVAS_SOURCE_DIR}" checkout --detach "${CANVAS_REVISION}"

# Historical release binaries, using the original versioned archives.
mkdir -p "${RELEASE_DIR}/Canvas-1.11" "${RELEASE_DIR}/Canvas-1.29"
if [[ ! -s "${RELEASE_DIR}/Canvas-1.11/1.11.0/Tools/FlagUniqueKmers/FlagUniqueKmers.exe" ]]; then
    wget https://github.com/Illumina/canvas/releases/download/v1.11.0/Canvas-1.11.0_x64.zip \
    -O "${RELEASE_DIR}/Canvas-1.11.0_x64.zip"
    unzip -o "${RELEASE_DIR}/Canvas-1.11.0_x64.zip" -d "${RELEASE_DIR}/Canvas-1.11"
    rm "${RELEASE_DIR}/Canvas-1.11.0_x64.zip"
fi
if [[ ! -s "${RELEASE_DIR}/Canvas-1.29/Tools/FlagUniqueKmers/FlagUniqueKmers.dll" ]]; then
    wget https://github.com/Illumina/canvas/releases/download/1.29.0/Canvas-1.29_x64.tar.gz \
    -O "${RELEASE_DIR}/Canvas-1.29_x64.tar.gz"
    tar -xzf "${RELEASE_DIR}/Canvas-1.29_x64.tar.gz" -C "${RELEASE_DIR}/Canvas-1.29"
    rm "${RELEASE_DIR}/Canvas-1.29_x64.tar.gz"
fi

echo "Reference downloads completed."
echo "Reference directory: ${REF_DIR}"
