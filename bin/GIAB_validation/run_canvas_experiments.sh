#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

usage() {
    cat <<'USAGE'
Usage: bash bin/GIAB_validation/run_canvas_experiments.sh [experiment ...]

Run selected core Canvas configurations at 10x and 30x, then compare and evaluate completed runs.
Reuse completed runs; retain incomplete outputs for inspection.
Return a non-zero status if any run is incomplete or fails.

Experiments (default: all):
    baseline reproduction corrected_kmer extended_filter combined_corrections
    igenomes ncbi 1000genomes
    ncbi_illumina_kmer 1000genomes_illumina_kmer illumina_ncbi_kmer illumina_1000genomes_kmer

Options:
    -h, --help    Show this help message
USAGE
}

if [[ $# -eq 1 && ( "$1" == --help || "$1" == -h ) ]]; then
    usage
    exit 0
fi
source bin/GIAB_validation/canvas_helpers.sh
select_canvas_experiments "$@" || exit 2

DEPTHS=(10x 30x)
completed=0
reused=0
failed=0


for experiment in "${EXPERIMENTS[@]}"; do
    for depth in "${DEPTHS[@]}"; do
        output="GIAB/canvas/${experiment}/${depth}"
        if [[ -e "${output}" || -L "${output}" ]]; then
            if canvas_complete "${output}"; then
                echo "Reusing completed run: ${experiment} ${depth}"
                ((reused += 1))
            else
                echo "ERROR: Incomplete output retained: ${output}. Inspect and move it before rerunning." >&2
                ((failed += 1))
            fi
            continue
        fi

        echo "Running Canvas: ${experiment} ${depth}"
        if bash bin/GIAB_validation/run_canvas.sh "${experiment}" "${depth}" && canvas_complete "${output}"; then
            ((completed += 1))
        else
            echo "ERROR: Canvas run failed or produced incomplete output: ${experiment} ${depth}" >&2
            ((failed += 1))
        fi
    done
done

printf '\n%-25s %5d\n' 'New completed runs:' "${completed}" 'Reused completed runs:' "${reused}" 'Failed/incomplete runs:' "${failed}"
comparison_status=0
bash bin/GIAB_validation/compare_canvas_experiments.sh "${EXPERIMENTS[@]}" || comparison_status=$?
if (( failed || comparison_status )); then
    exit 2
fi
