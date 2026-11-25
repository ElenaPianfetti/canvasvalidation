
#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Reference directory (optionally specified by the user)
REF_DIR="${1:-${ROOT_DIR}/references}"

mkdir -p "${REF_DIR}"/{illumina_GRCh38,igenomes_hg38,1000genomes_GRCh38,ncbi_GRCh38}

# Check dependencies
for cmd in aws wget gzip; do
    if ! command -v "${cmd}" >/dev/null 2>&1; then
        echo "ERROR: ${cmd} is required." >&2
        exit 1
    fi
done

# Illumina Canvas GRCh38
echo "Downloading Illumina Canvas reference files..."

aws s3 sync \
    s3://canvas-cnv-public/GRCh38/ \
    "${REF_DIR}/illumina_GRCh38/" \
    --no-sign-request

# iGenomes UCSC hg38
echo "Downloading iGenomes UCSC hg38..."

if [[ ! -s "${REF_DIR}/igenomes_hg38/genome.fa" ]]; then
    aws s3 cp \
        s3://ngi-igenomes/igenomes/Homo_sapiens/UCSC/hg38/Sequence/BWAIndex/genome.fa \
        "${REF_DIR}/igenomes_hg38/genome.fa.part" \
        --no-sign-request

    mv "${REF_DIR}/igenomes_hg38/genome.fa.part" \
       "${REF_DIR}/igenomes_hg38/genome.fa"
fi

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
mkdir -p references/GRC_GRCh38

wget \
    https://www.ncbi.nlm.nih.gov/projects/genome/assembly/grc/human/data/38/Modeled_regions_for_GRCh38.tsv \
    -O references/GRC_GRCh38/Modeled_regions_for_GRCh38.tsv
