#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT_DIR="bin/GIAB_validation"
RESULTS="results/GIAB_validation"
BENCHMARK_DIR="GIAB/benchmark/v5.0q"
BENCHMARK_PREFIX="HG002_GRCh38_v5.0q_stvar"
TRUTH="${BENCHMARK_DIR}/HG002_GRCh38_v5.0q_deletions.bed"
SNV_DIR="GIAB/vcf"
SNV_NAME="HG002_GRCh38_1_22_v4.2.1_benchmark.vcf.gz"
SNV_URL="https://giab.s3.amazonaws.com/release/AshkenazimTrio/HG002_NA24385_son/NISTv4.2.1/GRCh38"
PLOIDY_TEMPLATE="results/ploidy_creation/GRCh38/ploidy_male.vcf"
PLOIDY_VCF="${SNV_DIR}/HG002_ploidy.vcf"
FASTQS=""

usage() {
    cat <<'USAGE'
Usage: bash bin/GIAB_validation/reproduce_GIAB_validation.sh [--fastqs DIRECTORY]

Without arguments, validate existing HG002 BAMs, prepare benchmark inputs,
run the Canvas baseline at both depths and compare and evaluate the results.

Options:
    --fastqs DIRECTORY    Download original FASTQs, calculate statistics and
                          downsample; stop before external preprocessing and alignment.
    -h, --help            Show this help message

The reference reproduction workflow must have been completed separately.
Existing completed Canvas runs are reused. Incomplete runs are not overwritten.
USAGE
}

while (( $# )); do
    case "$1" in
        --fastqs)
            if [[ $# -lt 2 || -z "${2:-}" || "${2:-}" == -* || -n "${FASTQS}" ]]; then
                usage >&2
                exit 2
            fi
            FASTQS="$(realpath -m -- "$2")"
            shift 2
            ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
done

cd "${ROOT_DIR}"
source bin/lib/reproduction_helpers.sh
activate_environment

if [[ -n "${FASTQS}" ]]; then
    python3 "${SCRIPT_DIR}/check_hg002_space.py" --fastqs "${FASTQS}"
    bash "${SCRIPT_DIR}/download_hg002.sh" --fastqs "${FASTQS}"
    bash "${SCRIPT_DIR}/calculate_hg002_stats.sh" --fastqs "${FASTQS}"
    python3 "${SCRIPT_DIR}/downsample_hg002.py" --fastqs "${FASTQS}"
    echo "Next: preprocess and align the downsampled FASTQs using the external pipeline described in docs/06_GIAB_validation.md."
    echo "Place all eight marked BAMs in GIAB/bam, then run this script without arguments."
    exit 0
fi

# Check the external inputs before starting downloads or expensive processing.
for build in hg38 hg38_full hg38_hs38d1 hg38_kmer; do
    for depth in 10x 30x; do
        bam="GIAB/bam/HG002_${depth}_${build}.marked.bam"
        if [[ ! -s "${bam}" ]]; then
            echo "ERROR: Missing or empty BAM: ${bam}. Complete external alignment first." >&2
            exit 2
        fi
    done
done

mkdir -p "${SNV_DIR}" "${RESULTS}/canvas"
for filename in "${SNV_NAME}" "${SNV_NAME}.tbi"; do
    if [[ ! -s "${SNV_DIR}/${filename}" ]]; then
        wget -c "${SNV_URL}/${filename}" -O "${SNV_DIR}/${filename}.part"
        mv "${SNV_DIR}/${filename}.part" "${SNV_DIR}/${filename}"
    fi
done
if [[ "$(bcftools query -l "${SNV_DIR}/${SNV_NAME}")" != HG002 ]]; then
    echo "ERROR: Unexpected sample in small-variant VCF." >&2
    exit 2
fi
bcftools index -n "${SNV_DIR}/${SNV_NAME}" >/dev/null

if [[ ! -s "${PLOIDY_VCF}" ]]; then
    if [[ ! -s "${PLOIDY_TEMPLATE}" ]]; then
        echo "ERROR: Missing ploidy template: ${PLOIDY_TEMPLATE}" >&2
        exit 2
    fi
    printf 'HG002\n' | bcftools reheader -s /dev/stdin -o "${PLOIDY_VCF}.part" "${PLOIDY_TEMPLATE}"
    mv "${PLOIDY_VCF}.part" "${PLOIDY_VCF}"
fi
if [[ "$(bcftools query -l "${PLOIDY_VCF}")" != HG002 ]]; then
    echo "ERROR: Unexpected sample in ploidy VCF." >&2
    exit 2
fi

bash "${SCRIPT_DIR}/check_hg002_compatibility.sh"
bash "${SCRIPT_DIR}/calculate_hg002_alignment_stats.sh"
python3 "${SCRIPT_DIR}/summarise_hg002_alignment_stats.py"

bash "${SCRIPT_DIR}/download_hg002_sv_benchmark.sh"
BENCHMARK_REPORT="${RESULTS}/HG002_cnv_benchmark.txt"
if [[ ! -s "${TRUTH}" || ! -s "${BENCHMARK_REPORT}" || "${BENCHMARK_DIR}/${BENCHMARK_PREFIX}.vcf.gz" -nt "${TRUTH}" ||
      "${BENCHMARK_DIR}/${BENCHMARK_PREFIX}.benchmark.bed" -nt "${TRUTH}" || "${TRUTH}" -nt "${BENCHMARK_REPORT}" ]]; then
    python3 "${SCRIPT_DIR}/prepare_hg002_cnv_benchmark.py" --output "${TRUTH}" --force > "${BENCHMARK_REPORT}.part"
    mv "${BENCHMARK_REPORT}.part" "${BENCHMARK_REPORT}"
fi

for depth in 10x 30x; do
    output="GIAB/canvas/baseline/${depth}"
    if [[ ! -e "${output}" ]]; then
        ensure_image create-genome-size:5.2.10.49 containers/create-genome-size
        ensure_image canvas:1.40.0.1613 containers/canvas-1.40
        bash "${SCRIPT_DIR}/run_canvas.sh" baseline "${depth}"
    fi
    if [[ ! -s "${output}/CNV.vcf.gz" || ! -f "${output}/CanvasError.txt" || -s "${output}/CanvasError.txt" ]] ||
       ! grep -q 'Checkpoint 06 Variant calling complete' "${output}/CanvasLog.txt"; then
        echo "ERROR: Incomplete Canvas output: ${output}. Inspect the logs and move the directory before rerunning." >&2
        exit 2
    fi
    gzip -t "${output}/CNV.vcf.gz"
done

DEPTH_REPORT_DIR="${RESULTS}/canvas/depth_comparison/baseline"
mkdir -p "${DEPTH_REPORT_DIR}"
compare "${DEPTH_REPORT_DIR}/comparison.txt" python3 "${SCRIPT_DIR}/compare_canvas_results.py" GIAB/canvas/baseline/10x GIAB/canvas/baseline/30x \
    --details "${DEPTH_REPORT_DIR}/matches.tsv.part"
mv "${DEPTH_REPORT_DIR}/matches.tsv.part" "${DEPTH_REPORT_DIR}/matches.tsv"

for depth in 10x 30x; do
    report_dir="${RESULTS}/canvas/benchmark/baseline/${depth}"
    mkdir -p "${report_dir}"
    python3 "${SCRIPT_DIR}/evaluate_canvas_results.py" "GIAB/canvas/baseline/${depth}" \
        --truth "${TRUTH}" --regions "${BENCHMARK_DIR}/${BENCHMARK_PREFIX}.benchmark.bed" \
        --details "${report_dir}/matches.tsv.part" > "${report_dir}/evaluation.txt.part"
    mv "${report_dir}/matches.tsv.part" "${report_dir}/matches.tsv"
    mv "${report_dir}/evaluation.txt.part" "${report_dir}/evaluation.txt"
done

echo "HG002 baseline validation complete: ${RESULTS}"
