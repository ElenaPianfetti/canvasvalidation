#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Reference directory (optionally specified by the user)
REF_DIR="${1:-${ROOT_DIR}/references}"

mkdir -p "${REF_DIR}"/{1000genomes_GRCh38,ncbi_GRCh38}

# Check dependencies
for cmd in aws wget gzip; do
    if ! command -v "${cmd}" >/dev/null 2>&1; then
        echo "ERROR: ${cmd} is required." >&2
        exit 1
    fi
done

# Illumina Canvas references
ILLUMINA_BASE_URL="s3://canvas-cnv-public"

for BUILD in GRCh38 GRCh37 hg19; do
    echo "Downloading Illumina Canvas ${BUILD}..."

    mkdir -p "${REF_DIR}/illumina_${BUILD}"

    aws s3 sync \
        "${ILLUMINA_BASE_URL}/${BUILD}/" \
        "${REF_DIR}/illumina_${BUILD}/" \
        --no-sign-request
done

# iGenomes UCSC references
IGENOMES_BASE_URL="s3://ngi-igenomes/igenomes/Homo_sapiens/UCSC"

for BUILD in hg38 hg19; do
    echo "Downloading iGenomes UCSC ${BUILD}..."

    OUTDIR="${REF_DIR}/igenomes_${BUILD}"
    mkdir -p "${OUTDIR}"

    if [[ ! -s "${OUTDIR}/genome.fa" ]]; then
        aws s3 cp \
            "${IGENOMES_BASE_URL}/${BUILD}/Sequence/BWAIndex/genome.fa" \
            "${OUTDIR}/genome.fa.part" \
            --no-sign-request

        mv "${OUTDIR}/genome.fa.part" \
           "${OUTDIR}/genome.fa"
    fi
done

# 1000 Genomes GRCh38 full analysis set plus decoy and HLA
echo "Downloading 1000 Genomes GRCh38..."

if [[ ! -s "${REF_DIR}/1000genomes_GRCh38/genome.fa" ]]; then
    aws s3 cp \
        s3://1000genomes/technical/reference/GRCh38_reference_genome/GRCh38_full_analysis_set_plus_decoy_hla.fa \
        "${REF_DIR}/1000genomes_GRCh38/genome.fa.part" \
        --no-sign-request

    mv "${REF_DIR}/1000genomes_GRCh38/genome.fa.part" \
       "${REF_DIR}/1000genomes_GRCh38/genome.fa"
fi

# NCBI GRCh38 no ALT plus hs38d1 analysis set
echo "Downloading NCBI GRCh38..."

NCBI_URL="https://ftp.ncbi.nlm.nih.gov/genomes/all/GCA/000/001/405/GCA_000001405.15_GRCh38/seqs_for_alignment_pipelines.ucsc_ids/GCA_000001405.15_GRCh38_no_alt_plus_hs38d1_analysis_set.fna.gz"

if [[ ! -s "${REF_DIR}/ncbi_GRCh38/genome.fa" ]]; then
    wget -c "${NCBI_URL}" \
        -O "${REF_DIR}/ncbi_GRCh38/genome.fa.gz"

    gzip -dc "${REF_DIR}/ncbi_GRCh38/genome.fa.gz" \
        > "${REF_DIR}/ncbi_GRCh38/genome.fa.part"

    mv "${REF_DIR}/ncbi_GRCh38/genome.fa.part" \
       "${REF_DIR}/ncbi_GRCh38/genome.fa"

    rm "${REF_DIR}/ncbi_GRCh38/genome.fa.gz"
fi

echo "Reference downloads completed."
echo "Reference directory: ${REF_DIR}"


echo "Downloading GRC reference for centromeres and heterochromatin regions"
mkdir -p "${REF_DIR}/GRC_GRCh38"

wget https://www.ncbi.nlm.nih.gov/projects/genome/assembly/grc/human/data/38/Modeled_regions_for_GRCh38.tsv \
    -O "${REF_DIR}/GRC_GRCh38/Modeled_regions_for_GRCh38.tsv"


# UCSC assembly gap annotations
UCSC_BASE_URL="https://hgdownload.soe.ucsc.edu/goldenPath"
# UCSC hg38 centromere annotations
echo "Downloading UCSC hg38 centromere annotations..."

for BUILD in hg19 hg38; do
    echo "Downloading UCSC ${BUILD} assembly gap annotations..."

    OUTDIR="${REF_DIR}/UCSC_${BUILD}"
    mkdir -p "${OUTDIR}"

    if [[ ! -s "${OUTDIR}/gap.txt" ]]; then
        wget -c \
            "${UCSC_BASE_URL}/${BUILD}/database/gap.txt.gz" \
            -O "${OUTDIR}/gap.txt.gz"

        gzip -dc "${OUTDIR}/gap.txt.gz" \
            > "${OUTDIR}/gap.txt.part"

        mv "${OUTDIR}/gap.txt.part" \
           "${OUTDIR}/gap.txt"

        rm "${OUTDIR}/gap.txt.gz"
    fi
done


OUTDIR="${REF_DIR}/UCSC_hg38"

if [[ ! -s "${OUTDIR}/centromeres.txt" ]]; then
    wget -c \
        "${UCSC_BASE_URL}/hg38/database/centromeres.txt.gz" \
        -O "${OUTDIR}/centromeres.txt.gz"

    gzip -dc "${OUTDIR}/centromeres.txt.gz" \
        > "${OUTDIR}/centromeres.txt.part"

    mv "${OUTDIR}/centromeres.txt.part" \
       "${OUTDIR}/centromeres.txt"

    rm "${OUTDIR}/centromeres.txt.gz"
fi