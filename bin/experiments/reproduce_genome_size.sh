#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

# Project directories
REF_DIR="references"
GENOME_SIZE_DIR="results/genome_size"

usage() {
    cat <<'EOF'
Usage: bash bin/experiments/reproduce_genome_size.sh [--force]

Generate, annotate and compare GenomeSize XML files for the seven references.

Options:
    --force        Regenerate existing outputs
    -h, --help     Show this help message
EOF
}

FORCE=0
FORCE_ARGS=()

case "${1:-}" in
    --force) FORCE=1; FORCE_ARGS=(--force); shift ;;
    -h|--help) usage; exit 0 ;;
esac

if (( $# )); then
    usage >&2
    exit 2
fi

source "${ROOT_DIR}/bin/lib/reproduction_helpers.sh"
activate_environment

ensure_image create-genome-size:5.2.10.49 containers/create-genome-size

for name in illumina_GRCh38 igenomes_hg38 ncbi_GRCh38 1000genomes_GRCh38 illumina_hg19 illumina_GRCh37 igenomes_hg19; do

    ref="${REF_DIR}/${name}/genome.fa"
    if [[ "${name}" == illumina_* ]]; then
        ref="${REF_DIR}/${name}/WholeGenomeFasta/genome.fa"
    fi

    build=GRCh38
    if [[ "${name}" == *hg19 || "${name}" == *GRCh37 ]]; then
        build=GRCh37
    fi

    out="${GENOME_SIZE_DIR}/${name}"
    regenerate_xml=0

    if (( FORCE )) || [[ ! -s "${out}/GenomeSize.xml" ]]; then
        regenerate_xml=1
    fi

    # Generate GenomeSize.xml
    bash bin/02a_create_genome_size.sh "${ref}" "${name}" "${build}" "${FORCE_ARGS[@]}"

    ensure_index "${ref}"
    cp "${ref}.fai" "${out}/genome.fa.fai"
    samtools dict "${ref}" > "${out}/genome.dict"

    # Annotate GenomeSize.xml
    annotated="${out}/GenomeSize_annotated.xml"

    if (( regenerate_xml )); then
        rm -f -- "${annotated}"
    fi

    if [[ "${build}" == GRCh38 ]]; then
        generate "${annotated}" python3 bin/02c_annotate_genome_size.py \
            --input "${out}/GenomeSize.xml" --output "${annotated}" --build GRCh38

        baselines=(illumina_GRCh38)
    else
        generate "${annotated}" python3 bin/02c_annotate_genome_size.py \
            --input "${out}/GenomeSize.xml" --output "${annotated}" --no-build --no-species

        if [[ "${name}" == igenomes_hg19 ]]; then
            baselines=(illumina_hg19 illumina_GRCh37)
        else
            baselines=("${name}")
        fi
    fi

    # Compare original and annotated XML files
    for baseline in "${baselines[@]}"; do
        opts=()

        if [[ "${build}" == GRCh37 ]]; then
            opts=(--normalize-contig-names)
        fi

        compare "${out}/${baseline}_diff.txt" \
            python3 bin/02b_compare_genome_size.py \
            --reference "${REF_DIR}/${baseline}/WholeGenomeFasta/GenomeSize.xml" \
            --generated "${out}/GenomeSize.xml" "${opts[@]}"

        compare "${out}/${baseline}_diff_annotated.txt" \
            python3 bin/02b_compare_genome_size.py \
            --reference "${REF_DIR}/${baseline}/WholeGenomeFasta/GenomeSize.xml" \
            --generated "${annotated}" "${opts[@]}"
    done
done