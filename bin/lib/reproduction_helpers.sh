# Shared shell functions for the independent reproduction experiments.

activate_environment() {
    if [[ "${CONDA_DEFAULT_ENV:-}" != "canvas-input-files" ]]; then
        local conda_base
        set +u
        conda_base="$(conda info --base)" || exit 2
        source "${conda_base}/etc/profile.d/conda.sh" || exit 2
        conda activate canvas-input-files || exit 2
        set -u
    fi
}

# Comparison tools return 1 for differences, not execution errors.
compare() {
    local report="$1" rc=0
    shift
    mkdir -p "$(dirname "$report")"
    echo "Comparison: $report"
    "$@" > "$report.part" || rc=$?
    if (( rc > 1 )); then
        echo "Comparison failed (${rc}): ${report}.part (previous report retained)" >&2
        exit 2
    fi
    mv "$report.part" "$report"
    if (( rc == 1 )); then
        echo "Differences reported: ${report}"
    fi
}

# Report every missing or empty input without overwriting existing reports.
check_masks() {
    local fasta missing=0
    for fasta in "$@"; do
        if [[ ! -f "$fasta" || ! -s "$fasta" ]]; then
            if ((!missing)); then
                printf '\n=================================\nMissing or empty FASTA\n=================================\n' >&2
            fi
            printf '%s\n' "$(realpath -m -- "$fasta")" >&2
            missing=1
        fi
    done
    if ((missing)); then
        printf 'Comparison skipped; existing report retained.\n=================================\n\n' >&2
        return 1
    fi
    return 0
}

ensure_image() {
    docker image inspect "$1" >/dev/null 2>&1 || docker build -t "$1" "$2"
}

ensure_index() {
    if [[ ! -f "$1" || ! -s "$1" ]]; then
        echo "ERROR: Missing or empty FASTA: $1" >&2
        return 2
    fi
    [[ -s "$1.fai" && ! "$1" -nt "$1.fai" ]] || samtools faidx "$1" || return 2
}

# Reuse nonempty generated files unless forced. Remove only named outputs.
generate() {
    local output="$1"; shift
    if ((!FORCE)) && [[ -s "$output" ]]; then
        echo "Reusing $output"
        return 0
    fi
    rm -f -- "$output"
    "$@"
    [[ -s "$output" ]] || { echo "Missing or empty output: $output" >&2; exit 2; }
}

sanitize_output() {
    sed -E 's@^[0-9]{2}/[0-9]{2}/[0-9]{4} [0-9]{2}:[0-9]{2}:[0-9]{2} @@'
}