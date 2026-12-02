# Shared completion check for Canvas execution and comparison.

# An existing directory alone does not establish successful completion.
canvas_complete() {
    local output="$1"
    [[ -s "${output}/CNV.vcf.gz" && -f "${output}/CanvasError.txt" && ! -s "${output}/CanvasError.txt" && -s "${output}/CanvasLog.txt" ]] &&
        grep -q 'Checkpoint 06 Variant calling complete' "${output}/CanvasLog.txt" && gzip -t "${output}/CNV.vcf.gz"
}


# Use the full matrix by default; validate and deduplicate explicit selections.
select_canvas_experiments() {
    local experiment
    local -a allowed_experiments=(baseline reproduction corrected_kmer extended_filter combined_corrections igenomes ncbi 1000genomes)
    EXPERIMENTS=()
    if (( $# == 0 )); then
        EXPERIMENTS=("${allowed_experiments[@]}")
        return 0
    fi
    for experiment in "$@"; do
        case "${experiment}" in
            baseline|reproduction|corrected_kmer|extended_filter|combined_corrections|igenomes|ncbi|1000genomes) ;;
            *) echo "ERROR: Unknown experiment: ${experiment}" >&2; return 2 ;;
        esac
        if ! canvas_experiment_selected "${experiment}"; then
            EXPERIMENTS+=("${experiment}")
        fi
    done
}

canvas_experiment_selected() {
    local selected_experiment
    for selected_experiment in "${EXPERIMENTS[@]}"; do
        [[ "${selected_experiment}" == "$1" ]] && return 0
    done
    return 1
}
