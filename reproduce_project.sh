#!/usr/bin/env bash

set -euo pipefail

# Repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${ROOT_DIR}"

SKIP=()
FORCE_ARGS=()

while (( $# )); do
    case "$1" in
        --skip)
            case "${2:-}" in
                downloads|reference_comparison|genome_size|kmer|kmer-fullgenome|kmer-creation|filter13|ploidy) SKIP+=("$2") ;;
                *) echo "ERROR: Unknown or missing skip target: ${2:-}" >&2; exit 2 ;;
            esac
            shift 2
            ;;
        --force) FORCE_ARGS=(--force); shift ;;
        -h|--help)
            cat <<'HELP'
Usage: bash reproduce_project.sh [--skip TARGET] [--force]
  --skip downloads             Skip reference downloads.
  --skip reference_comparison  Skip reference comparisons and PAR masking.
  --skip genome_size           Skip GenomeSize generation and comparison.
  --skip kmer                  Skip the entire k-mer investigation.
  --skip kmer-fullgenome       Skip full-genome mask generation only.
  --skip kmer-creation         Skip all mask generation; analyse existing masks.
  --skip filter13              Skip exclusion filter generation and comparison.
  --skip ploidy                Skip ploidy generation and comparison.
  --force                      Regenerate outputs; skip options take precedence.
HELP
            exit 0
            ;;
        *) echo "ERROR: Unknown argument: $1" >&2; exit 2 ;;
    esac
done

skipped() {
    local target
    for target in "${SKIP[@]}"; do
        [[ "${target}" != "$1" ]] || return 0
    done
    return 1
}

# 00 — Reference downloads
if ! skipped downloads; then
    bash bin/00_download_refs.sh
fi

# 01 — Reference comparisons
if ! skipped reference_comparison; then
    bash bin/experiments/reproduce_reference_comparison.sh
fi

# 02 — GenomeSize
if ! skipped genome_size; then
    bash bin/experiments/reproduce_genome_size.sh "${FORCE_ARGS[@]}"
fi

# 03 — K-mer investigation
if ! skipped kmer; then
    bash bin/patches/create_patches.sh
    bash bin/experiments/check_kmer_overflow.sh
    if ! skipped kmer-creation; then
        bash bin/experiments/generate_synthetic_masks.sh "${FORCE_ARGS[@]}"
        if ! skipped kmer-fullgenome; then
            bash bin/experiments/generate_fullgenome_masks.sh "${FORCE_ARGS[@]}"
        fi
    fi
    bash bin/experiments/compare_kmer_masks.sh
    bash bin/experiments/inspect_canvas_versions.sh
fi

# 04 — Exclusion filters
if ! skipped filter13; then
    bash bin/experiments/reproduce_filter13.sh "${FORCE_ARGS[@]}"
fi

# 05 — Ploidy
if ! skipped ploidy; then
    bash bin/experiments/reproduce_ploidy.sh "${FORCE_ARGS[@]}"
fi

echo "Reproduction commands completed. Review reports for differences."
