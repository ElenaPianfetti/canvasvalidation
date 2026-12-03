#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

usage() {
    cat <<'USAGE'
Usage: bash bin/GIAB_validation/compare_canvas_experiments.sh [experiment ...]

Compare selected completed Canvas configurations and their intermediate files at equal depths, compare 10x against
30x within each configuration, and evaluate against the HG002 deletion benchmark.
Write grouped reports under results/GIAB_validation/canvas without rerunning Canvas. Skip incomplete inputs and return
exit code 2 if any requested analysis cannot be completed.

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

source bin/lib/reproduction_helpers.sh
activate_environment

SCRIPT_DIR="bin/GIAB_validation"
OUTPUT_DIR="results/GIAB_validation/canvas"
BENCHMARK_DIR="GIAB/benchmark/v5.0q"
TRUTH="${BENCHMARK_DIR}/HG002_GRCh38_v5.0q_deletions.bed"
REGIONS="${BENCHMARK_DIR}/HG002_GRCh38_v5.0q_stvar.benchmark.bed"
COMPARISONS=(
    'A_reproduction_and_corrections baseline reproduction'
    'A_reproduction_and_corrections reproduction corrected_kmer'
    'A_reproduction_and_corrections reproduction extended_filter'
    'A_reproduction_and_corrections corrected_kmer combined_corrections'
    'A_reproduction_and_corrections extended_filter combined_corrections'
    'A_reproduction_and_corrections reproduction combined_corrections'
    'A_reproduction_and_corrections baseline combined_corrections'
    'B_reference_comparison combined_corrections igenomes'
    'B_reference_comparison combined_corrections ncbi'
    'B_reference_comparison combined_corrections 1000genomes'
    'C_alignment_and_kmer_effects combined_corrections ncbi_illumina_kmer'
    'C_alignment_and_kmer_effects illumina_ncbi_kmer ncbi'
    'C_alignment_and_kmer_effects combined_corrections illumina_ncbi_kmer'
    'C_alignment_and_kmer_effects ncbi_illumina_kmer ncbi'
    'C_alignment_and_kmer_effects combined_corrections 1000genomes_illumina_kmer'
    'C_alignment_and_kmer_effects illumina_1000genomes_kmer 1000genomes'
    'C_alignment_and_kmer_effects combined_corrections illumina_1000genomes_kmer'
    'C_alignment_and_kmer_effects 1000genomes_illumina_kmer 1000genomes'
)

mkdir -p "${OUTPUT_DIR}"
completed=0
skipped=0
failed=0

# Cache completion checks rather than decompressing the same VCF for every comparison.
declare -A complete_runs
for experiment in "${EXPERIMENTS[@]}"; do
    for depth in 10x 30x; do
        output="GIAB/canvas/${experiment}/${depth}"
        if canvas_complete "${output}"; then
            complete_runs["${output}"]=1
        fi
    done
done

# Stage both outputs before publishing either. Comparison exit code 1 means differences.
write_reports() {
    local report="$1" allowed_status="$2" status=0
    local matches="$(dirname "${report}")/matches.tsv"
    shift 2
    mkdir -p "$(dirname "${report}")"
    echo "Analysis: ${report}"
    rm -f "${report}.part" "${matches}.part"
    "$@" --details "${matches}.part" > "${report}.part" || status=$?
    if (( status > allowed_status )) || [[ ! -s "${report}.part" || ! -s "${matches}.part" ]]; then
        echo "ERROR: Analysis failed: ${report} (status ${status}); previous reports retained." >&2
        ((failed += 1))
        return 0
    fi
    mv "${matches}.part" "${matches}"
    mv "${report}.part" "${report}"
    ((completed += 1))
}

compare_runs() {
    local first_output="$1" second_output="$2" report_name="$3"
    if [[ ${complete_runs["${first_output}"]:-0} != 1 || ${complete_runs["${second_output}"]:-0} != 1 ]]; then
        echo "Skipping comparison (incomplete inputs): ${report_name}" >&2
        ((skipped += 1))
        return 0
    fi
    write_reports "${OUTPUT_DIR}/${report_name}/comparison.txt" 1 python3 "${SCRIPT_DIR}/compare_canvas_results.py" "${first_output}" "${second_output}"
}

# Intermediate reports have no detailed TSV; compare only at equal sequencing depths.
compare_intermediates() {
    local first_output="$1" second_output="$2" report_name="$3" status=0
    local report="${OUTPUT_DIR}/${report_name}/intermediates.txt"
    if [[ ${complete_runs["${first_output}"]:-0} != 1 || ${complete_runs["${second_output}"]:-0} != 1 ]]; then
        echo "Skipping intermediate comparison (incomplete inputs): ${report_name}" >&2
        ((skipped += 1))
        return 0
    fi
    mkdir -p "$(dirname "${report}")"
    echo "Analysis: ${report}"
    python3 "${SCRIPT_DIR}/compare_canvas_intermediates.py" "${first_output}" "${second_output}" > "${report}.part" || status=$?
    if (( status > 1 )) || [[ ! -s "${report}.part" ]]; then
        echo "ERROR: Intermediate comparison failed: ${report} (status ${status}); previous report retained." >&2
        ((failed += 1))
        return 0
    fi
    mv "${report}.part" "${report}"
    ((completed += 1))
}

for comparison in "${COMPARISONS[@]}"; do
    read -r group first_experiment second_experiment <<< "${comparison}"
    if ! canvas_experiment_selected "${first_experiment}" || ! canvas_experiment_selected "${second_experiment}"; then
        continue
    fi
    for depth in 10x 30x; do
        compare_runs "GIAB/canvas/${first_experiment}/${depth}" "GIAB/canvas/${second_experiment}/${depth}" \
            "${group}/${first_experiment}_vs_${second_experiment}/${depth}"
        compare_intermediates "GIAB/canvas/${first_experiment}/${depth}" "GIAB/canvas/${second_experiment}/${depth}" \
            "${group}/${first_experiment}_vs_${second_experiment}/${depth}"
    done
done

for experiment in "${EXPERIMENTS[@]}"; do
    compare_runs "GIAB/canvas/${experiment}/10x" "GIAB/canvas/${experiment}/30x" "depth_comparison/${experiment}"
    for depth in 10x 30x; do
        output="GIAB/canvas/${experiment}/${depth}"
        if [[ ${complete_runs["${output}"]:-0} != 1 || ! -s "${TRUTH}" || ! -s "${REGIONS}" ]]; then
            echo "Skipping benchmark evaluation (incomplete inputs): ${experiment} ${depth}" >&2
            ((skipped += 1))
            continue
        fi
        write_reports "${OUTPUT_DIR}/benchmark/${experiment}/${depth}/evaluation.txt" 0 python3 "${SCRIPT_DIR}/evaluate_canvas_results.py" \
            "${output}" --truth "${TRUTH}" --regions "${REGIONS}"
    done
done

printf '\n%-25s %5d\n' 'Completed analyses:' "${completed}" 'Skipped analyses:' "${skipped}" 'Failed analyses:' "${failed}"
if (( skipped || failed )); then
    exit 2
fi
