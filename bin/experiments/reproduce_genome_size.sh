#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

# Project directories
REF_DIR="references"
GENOME_SIZE_DIR="results/genome_size"

FORCE=0
FORCE_ARGS=()
case "${1:-}" in
    --force) FORCE=1; FORCE_ARGS=(--force); shift ;;
    -h|--help) echo "Usage: bash ${BASH_SOURCE[0]} [--force]"; exit 0 ;;
esac
if (( $# )); then
    echo "Usage: bash ${BASH_SOURCE[0]} [--force]" >&2
    exit 2
fi

source "${ROOT_DIR}/bin/lib/reproduction_helpers.sh"
activate_environment

ensure_image create-genome-size:5.2.10.49 containers/create-genome-size
for name in illumina_GRCh38 igenomes_hg38 ncbi_GRCh38 1000genomes_GRCh38 illumina_hg19 illumina_GRCh37 igenomes_hg19; do
    ref="${REF_DIR}/$name/genome.fa"
    [[ "$name" != illumina_* ]] || ref="${REF_DIR}/$name/WholeGenomeFasta/genome.fa"
    build=GRCh38; [[ "$name" != *hg19 && "$name" != *GRCh37 ]] || build=GRCh37
    out="${GENOME_SIZE_DIR}/$name"
    regenerate_xml=0
    if ((FORCE)) || [[ ! -s "$out/GenomeSize.xml" ]]; then regenerate_xml=1; fi
    bash bin/02a_create_genome_size.sh "$ref" "$name" "$build" "${FORCE_ARGS[@]}"
    ensure_index "$ref"
    cp "$ref.fai" "$out/genome.fa.fai"
    samtools dict "$ref" > "$out/genome.dict"
    annotated="$out/GenomeSize_annotated.xml"
    [[ "$name" != illumina_GRCh38 ]] || annotated="$out/GenomeSize.annotated.xml"
    if ((regenerate_xml)); then rm -f -- "$annotated"; fi
    if [[ "$build" == GRCh38 ]]; then
        generate "$annotated" python3 bin/02c_annotate_genome_size.py --input "$out/GenomeSize.xml" --output "$annotated" --build GRCh38
        baselines=(illumina_GRCh38)
    else
        generate "$annotated" python3 bin/02c_annotate_genome_size.py --input "$out/GenomeSize.xml" --output "$annotated" --no-build --no-species
        if [[ "$name" == igenomes_hg19 ]]; then baselines=(illumina_hg19 illumina_GRCh37); else baselines=("$name"); fi
    fi
    for baseline in "${baselines[@]}"; do
        prefix=illumina; opts=()
        if [[ "$build" == GRCh37 ]]; then prefix="$baseline"; opts=(--normalize-contig-names); fi
        compare "$out/${prefix}_diff.txt" python3 bin/02b_compare_genome_size.py --reference "${REF_DIR}/$baseline/WholeGenomeFasta/GenomeSize.xml" --generated "$out/GenomeSize.xml" "${opts[@]}"
        compare "$out/${prefix}_diff_annotated.txt" python3 bin/02b_compare_genome_size.py --reference "${REF_DIR}/$baseline/WholeGenomeFasta/GenomeSize.xml" --generated "$annotated" "${opts[@]}"
    done
done
