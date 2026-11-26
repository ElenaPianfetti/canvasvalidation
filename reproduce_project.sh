#!/usr/bin/env bash
# Place in the repository root. Reproduce documented experiments and save reports.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
ROOT="$PWD"
SKIP_KMER=0
SKIP_KMER_FULLGENOME=0
SKIP_KMER_CREATION=0
SKIP_DOWNLOAD=0
SKIP_REFERENCE_COMPARISON=0
SKIP_GENOME_SIZE=0
SKIP_FILTER13=0
SKIP_PLOIDY=0
MEMORY_TESTS=0
FORCE=0
while (($#)); do
    case "$1" in
        --skip)
            case "${2:-}" in
                kmer) SKIP_KMER=1 ;;
                kmer-fullgenome) SKIP_KMER_FULLGENOME=1 ;;
                kmer-creation) SKIP_KMER_CREATION=1 ;;
                downloads) SKIP_DOWNLOAD=1 ;;
                reference_comparison) SKIP_REFERENCE_COMPARISON=1 ;;
                genome_size) SKIP_GENOME_SIZE=1 ;;
                filter13) SKIP_FILTER13=1 ;;
                ploidy) SKIP_PLOIDY=1 ;;
                *) echo 'Unknown skip target' >&2; exit 2 ;;
            esac
            shift 2 ;;
        --memory-tests) MEMORY_TESTS=1; shift ;;
        --force) FORCE=1; shift ;;
        -h|--help)
            cat <<'HELP'
Usage: bash reproduce_project.sh [--skip TARGET] [--skip downloads] [--memory-tests] [--force]
  --skip kmer           Skip the entire k-mer section.
  --skip kmer-fullgenome Skip full-genome mask generation only; run smaller experiments.
  --skip kmer-creation  Skip all mask generation; analyse existing masks when available.
  --skip downloads      Use already downloaded references and any existing Canvas source checkout.
  --skip reference_comparison  Skip reference compatibility (01) and PAR masking analysis.
  --skip genome_size    Skip all GenomeSize generation, annotation and comparison (02).
  --skip filter13       Skip all exclusion filter generation and comparison (04).
  --skip ploidy         Skip all ploidy VCF generation and comparison (05).
  --memory-tests        Also repeat chr1 dictionary capacity trials (can run out of memory; opt-in).
  --force               Regenerate outputs even if they exist; --skip takes precedence.
Optional environment variables:
  CANVAS_SOURCE_DIR     Canvas source checkout (default: references/canvas_source).
  SOURCE_PATCH_EXE      Previously compiled 60M source-patched executable, if available.
  NFCORE_PLOIDY_DIR     Directory containing the original male/female nf-core VCF templates.
  MEMORY_TEST_TIMEOUT   Per-chr1-trial timeout, default 30m.
HELP
            exit 0 ;;
        *) echo "Unknown argument: $1" >&2; exit 2 ;;
    esac
done
for cmd in python3 samtools awk diff git realpath; do command -v "$cmd" >/dev/null || { echo "Missing dependency: $cmd" >&2; exit 2; }; done
if ((!SKIP_GENOME_SIZE || !SKIP_KMER)); then
    command -v docker >/dev/null || { echo "Missing dependency: docker" >&2; exit 2; }
fi
[[ -f bin/01_check.sh ]] || { echo 'Place this script in the repository root' >&2; exit 2; }
R=references
G=results/genome_size
K=results/kmer_creation
F=results/filter_creation
C=results/reference_comparison
I="$R/illumina_GRCh38"
mkdir -p "$C"
# Comparison tools return 1 for differences, not execution errors.
compare() {
    local report="$1" rc=0; shift
    echo "Comparison: $report"
    "$@" > "$report.part" || rc=$?
    if ((rc > 1)); then echo "Comparison failed ($rc): $report.part (previous report retained)" >&2; exit "$rc"; fi
    mv "$report.part" "$report"
    if ((rc == 1)); then echo "Differences reported: $report"; fi
}
image() { docker image inspect "$1" >/dev/null 2>&1 || docker build -t "$1" "$2"; }
index() { [[ -s "$1.fai" && ! "$1" -nt "$1.fai" ]] || samtools faidx "$1"; }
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
# Preserve existing k-mer FASTAs unless forced.
legacy_run() {
    local ref="$1" out="$2" patch="${3:-}" fresh="${4:-0}" stage
    local -a mounts=()
    mkdir -p "$out"
    if (( !FORCE && !fresh )) && [[ -s "$out/kmer.fa" ]]; then echo "Reusing $out/kmer.fa"; return; fi

    if [[ -n "$patch" ]]; then mounts=(-v "$(realpath "$patch"):/opt/FlagUniqueKmers/FlagUniqueKmers.exe:ro"); fi
    stage=$(mktemp -d "$ROOT/$out/.run.XXXXXX")
    echo "Generating mask: $out"
    if docker run --rm --user "$(id -u):$(id -g)" "${mounts[@]}" -v "$ROOT/$ref:/reference:ro" -v "$stage:/output" canvas:1.11.0 /reference/genome.fa /output/kmer.fa > "$out/run.log" 2>&1 && [[ -s "$stage/kmer.fa" ]]; then
        mv "$stage/kmer.fa" "$out/kmer.fa"
        rmdir "$stage"
    else
        echo "Mask generation failed; see $out/run.log and $stage" >&2
        exit 2
    fi
}
patch() {
    local tool="$1" input="$2" output="$3" value="$4"
    mkdir -p "$(dirname "$output")"
    docker run --rm --user "$(id -u):$(id -g)" -v "$PATCH_TOOLS:/patching:ro" -v "$ROOT/patches:/patches" --entrypoint mono canvas:1.11.0 "/patching/$tool.exe" "$input" "/$output" "$value"
}

# 00 — Reference downloads and manually transcribed GRC PAR coordinates.
if ((!SKIP_DOWNLOAD)); then bash bin/00_download_refs.sh; fi
mkdir -p "$R/GRC_GRCh38"
if [[ ! -s "$R/GRC_GRCh38/PAR_GRCh38.tsv" ]]; then
    printf 'Name\tChromosome\tStart\tStop\nPAR1\tX\t10001\t2781479\nPAR2\tX\t155701383\t156030895\nPAR1\tY\t10001\t2781479\nPAR2\tY\t56887903\t57217415\n' > "$R/GRC_GRCh38/PAR_GRCh38.tsv"
fi

# 01 — Reference compatibility.
if ((!SKIP_REFERENCE_COMPARISON)); then
    compare "$C/igenomes_hg38_all.txt" bash bin/01_check.sh igenomes_hg38 all
    for name in ncbi_GRCh38 1000genomes_GRCh38; do
        compare "$C/${name}_fai.txt" bash bin/01_check.sh "$name" fai
        compare "$C/${name}_shared.txt" bash bin/01_check.sh "$name" shared
    done

    # Verify chromosome Y PAR masking independently, without modifying either FASTA.
    python3 bin/01b_check_par_masking.py "$R" > "$C/igenomes_hg19_PAR_masking.txt"
else
    echo "Skipping reference comparison section (01) and PAR masking analysis"
fi

# 02 — Generate, annotate and compare XML for all seven references.
if ((!SKIP_GENOME_SIZE)); then
    image create-genome-size:5.2.10.49 containers/create-genome-size
    for name in illumina_GRCh38 igenomes_hg38 ncbi_GRCh38 1000genomes_GRCh38 illumina_hg19 illumina_GRCh37 igenomes_hg19; do
        ref="$R/$name/genome.fa"
        [[ "$name" != illumina_* ]] || ref="$R/$name/WholeGenomeFasta/genome.fa"
        build=GRCh38; [[ "$name" != *hg19 && "$name" != *GRCh37 ]] || build=GRCh37
        out="$G/$name"
        regenerate_xml=0
        if ((FORCE)) || [[ ! -s "$out/GenomeSize.xml" ]]; then regenerate_xml=1; fi
        generate "$out/GenomeSize.xml" bash bin/02a_create_genome_size.sh "$ref" "$name" "$build"
        index "$ref"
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
            compare "$out/${prefix}_diff.txt" python3 bin/02b_compare_genome_size.py --reference "$R/$baseline/WholeGenomeFasta/GenomeSize.xml" --generated "$out/GenomeSize.xml" "${opts[@]}"
            compare "$out/${prefix}_diff_annotated.txt" python3 bin/02b_compare_genome_size.py --reference "$R/$baseline/WholeGenomeFasta/GenomeSize.xml" --generated "$annotated" "${opts[@]}"
        done
    done
else
    echo "Skipping GenomeSize section (02)"
fi



# 03 — K-mer comparisons and historical experiments.
if ((!SKIP_KMER)); then
    mkdir -p "$K/investigation"
    awk -v limit=2147483647 '{if(cumulative+$2>limit){printf "Contig: %s\nCumulative offset: %.0f\nLocal position at INT32_MAX (0-based): %.0f\nFirst overflowing position (1-based): %.0f\n",$1,cumulative,limit-cumulative,limit-cumulative+2;exit} cumulative+=$2}' "$I/WholeGenomeFasta/genome.fa.fai" > "$K/investigation/overflow_boundary.txt"
    python3 -u bin/03c_check_kmer.py --fasta "$I/WholeGenomeFasta/genome.fa" --chr chr13 --pos 70441854 > "$K/investigation/first_discrepancy_uniqueness.txt"
    if ((!SKIP_KMER_FULLGENOME && !SKIP_KMER_CREATION)); then
        image canvas:1.40.0.1613 containers/canvas-1.40
        generate "$K/1.40/illumina_GRCh38/kmer.fa" bash bin/03a_create_kmer.sh "$I/WholeGenomeFasta/genome.fa" illumina_GRCh38
    fi
    modern="$K/1.40/illumina_GRCh38/kmer.fa"
    if [[ -s "$modern" ]]; then
        compare "$K/1.40/illumina_GRCh38/comparison.txt" python3 -u bin/03b_compare_kmer.py "$I/kmer.fa" "$modern" --all-contigs
        bash bin/03d_inspect_kmer.sh "$I/kmer.fa" "$modern" chr13:70441854-70441854 chrX:34774759-34774759 > "$K/investigation/first_discrepancy_annotations.txt"
    else echo 'Skipping modern mask comparison: FASTA unavailable'; fi
    source_out="$K/1.11/dict60M_source_bookkeeping/illumina_GRCh38"
    if ((!SKIP_KMER_FULLGENOME && !SKIP_KMER_CREATION)) && [[ -n "${SOURCE_PATCH_EXE:-}" ]]; then
        image canvas:1.11.0 containers/canvas-1.11
        legacy_run "$I/WholeGenomeFasta" "$source_out" "$SOURCE_PATCH_EXE"
    fi
    if [[ -s "$source_out/kmer.fa" ]]; then
        compare "$source_out/comparison.txt" python3 -u bin/03b_compare_kmer.py "$I/kmer.fa" "$source_out/kmer.fa" --all-contigs
    else echo 'Source-patched FASTA unavailable; historical report retained'; fi

    # Controlled experiments run unless all mask generation is skipped.
    image canvas:1.11.0 containers/canvas-1.11
    if ((!SKIP_KMER_CREATION)); then
        python3 bin/test_references/multichromref.py
        python3 bin/test_references/multipasstest.py
    fi
    P=patches/Canvas-1.11
    mkdir -p "$P"
    PATCH_TOOLS=$(mktemp -d "$ROOT/patches/.tools.XXXXXX")
    trap 'rm -rf -- "$PATCH_TOOLS"' EXIT
    original=/opt/FlagUniqueKmers/FlagUniqueKmers.exe
    for tool in patchKmerLimit patchGenomePosition patchBookkeeping; do
        docker run --rm --user "$(id -u):$(id -g)" -v "$ROOT/bin/patches:/source:ro" -v "$PATCH_TOOLS:/patching" --entrypoint mcs canvas:1.11.0 -r:/usr/lib/mono/gac/Mono.Cecil/0.11.1.0__0738eb9f132ed756/Mono.Cecil.dll "-out:/patching/$tool.exe" "/source/$tool.cs"
    done
    patch patchKmerLimit "$original" "$P/dict80M/FlagUniqueKmers.exe" 80000000
    patch patchGenomePosition "$original" "$P/overflow_test/FlagUniqueKmers.exe" 2147483627
    patch patchKmerLimit "$original" "$P/dict2/FlagUniqueKmers.exe" 2
    patch patchGenomePosition "/$P/dict2/FlagUniqueKmers.exe" "$P/dict2_overflow/FlagUniqueKmers.exe" 2147483627
    patch patchBookkeeping "/$P/dict2_overflow/FlagUniqueKmers.exe" "$P/dict2_overflow_bookkeeping/FlagUniqueKmers.exe" 2147483627
    patch patchBookkeeping "/$P/overflow_test/FlagUniqueKmers.exe" "$P/overflow_bookkeeping/FlagUniqueKmers.exe" 2147483627
    T="$K/1.11/TwoChromOverflowTest"
    M="$K/1.11/MultipassOverflowTest"
    if ((!SKIP_KMER_CREATION)); then
    legacy_run "$R/TwoChromOverflowTest" "$T/control" ""
    legacy_run "$R/TwoChromOverflowTest" "$T/overflow" "$P/overflow_test/FlagUniqueKmers.exe"
    legacy_run "$R/TwoChromOverflowTest" "$T/bookkeeping" "$P/overflow_bookkeeping/FlagUniqueKmers.exe"
    legacy_run "$R/MultipassOverflowTest" "$M/control" "$P/dict2/FlagUniqueKmers.exe"
    legacy_run "$R/MultipassOverflowTest" "$M/bookkeeping" "$P/dict2_overflow_bookkeeping/FlagUniqueKmers.exe"
    mkdir -p "$M/overflow"
    rc=0
    docker run --rm --user "$(id -u):$(id -g)" -v "$ROOT/$P/dict2_overflow/FlagUniqueKmers.exe:$original:ro" -v "$ROOT/$R/MultipassOverflowTest:/reference:ro" -v "$ROOT/$M/overflow:/output" --entrypoint timeout canvas:1.11.0 2s mono "$original" /reference/genome.fa /output/kmer.fa > "$M/overflow/run.log" 2>&1 || rc=$?
    { echo "Exit status: $rc"; head -n 15 "$M/overflow/run.log"; echo '...'; tail -n 10 "$M/overflow/run.log"; } > "$M/overflow_summary.txt"
    [[ "$rc" == 124 ]] || { echo "Unexpected overflow experiment exit: $rc" >&2; exit 2; }
    fi
    # Compare only when both masks exist; retain previous reports otherwise.
    compare_masks() {
        local report="$1" first="$2" second="$3"; shift 3
        if [[ -s "$first" && -s "$second" ]]; then
            compare "$report" python3 bin/03b_compare_kmer.py "$first" "$second" "$@"
        else
            echo "Skipping $report: one or both masks unavailable (previous report retained)"
        fi
    }
    compare_masks "$T/comparison.txt" "$T/control/kmer.fa" "$T/overflow/kmer.fa" --all-contigs
    compare_masks "$T/comparison_control_bookkeeping.txt" "$T/control/kmer.fa" "$T/bookkeeping/kmer.fa" --all-contigs
    compare_masks "$T/comparison_overflow_bookkeeping.txt" "$T/overflow/kmer.fa" "$T/bookkeeping/kmer.fa" --all-contigs
    compare_masks "$M/comparison_bookkeeping.txt" "$M/control/kmer.fa" "$M/bookkeeping/kmer.fa" --all-contigs
    # Inspect original binaries with Mono from the historical container.
    for binary in releases/Canvas-1.11/1.11.0/Tools/FlagUniqueKmers/FlagUniqueKmers.exe releases/Canvas-1.29/Tools/FlagUniqueKmers/FlagUniqueKmers.dll; do
        [[ -s "$binary" ]] || continue
        { echo "$binary"; docker run --rm -v "$ROOT/releases:/releases:ro" --entrypoint monodis canvas:1.11.0 --fields "/$binary" | grep GenomePosition; docker run --rm -v "$ROOT/releases:/releases:ro" --entrypoint monodis canvas:1.11.0 --assembly "/$binary"; } 
    done > "$K/investigation/genome_position_binary_versions.txt"

    # Inspect the same field declaration across source tags (not equivalent to binary inspection).
    CANVAS_SOURCE_DIR="${CANVAS_SOURCE_DIR:-$R/canvas_source}"
    if [[ ! -d "$CANVAS_SOURCE_DIR/.git" && "$SKIP_DOWNLOAD" == 0 ]]; then
        git clone https://github.com/Illumina/canvas.git "$CANVAS_SOURCE_DIR"
    fi
    if [[ -d "$CANVAS_SOURCE_DIR/.git" ]]; then
        {
            echo "Source checkout: $CANVAS_SOURCE_DIR"
            git -C "$CANVAS_SOURCE_DIR" rev-parse HEAD
            while IFS= read -r tag; do
                declaration=$(git -C "$CANVAS_SOURCE_DIR" grep -h -E 'private (int|long) GenomePosition;' "$tag" -- '*KmerChecker.cs' 2>/dev/null || true)
                printf '%-30s %s\n' "$tag" "$declaration"
            done < <(git -C "$CANVAS_SOURCE_DIR" tag | sort -V)
        } > "$K/investigation/genome_position_source_versions.txt"
    else echo 'Skipping source-tag inspection: no Canvas source checkout'; fi

    # Targeted IL verification (avoid committing complete disassembly dumps).
    {
        echo 'Dictionary limit patch (80M):'
        docker run --rm -e MONO_PATH=/opt/FlagUniqueKmers -v "$ROOT/patches:/patches:ro" --entrypoint monodis canvas:1.11.0 "/$P/dict80M/FlagUniqueKmers.exe" | grep -B 2 'stsfld.*MaxDictEntries'
        echo 'GenomePosition initialization patch:'
        docker run --rm -e MONO_PATH=/opt/FlagUniqueKmers -v "$ROOT/patches:/patches:ro" --entrypoint monodis canvas:1.11.0 "/$P/overflow_test/FlagUniqueKmers.exe" | grep -B 3 'stfld.*GenomePosition'
    } > "$K/investigation/patch_verification.txt"

    # Optional resource-dependent trials. Record exit statuses rather than assuming all failures are OOM.
    if ((!SKIP_KMER_CREATION)); then
        bash bin/test_references/chr1_ref.sh
        if ((MEMORY_TESTS)); then
            mkdir -p "$K/1.11/Chr1Reference/memory_tests"
            {
                for limit in 400000000 100000000 90000000 80000000 85000000; do
                    trial="$K/1.11/Chr1Reference/memory_tests/dict${limit}"
                    mkdir -p "$trial"
                    mounts=()
                    if ((limit != 400000000)); then
                        exe="$P/dict${limit}/FlagUniqueKmers.exe"
                        patch patchKmerLimit "$original" "$exe" "$limit" >&2
                        mounts=(-v "$ROOT/$exe:$original:ro")
                    fi
                    if ((!FORCE)) && [[ -s "$trial/kmer.fa" ]]; then echo "Existing output retained: $trial"; continue; fi
                    rm -f -- "$trial/kmer.fa"
                    rc=0
                    docker run --rm --user "$(id -u):$(id -g)" "${mounts[@]}" -v "$ROOT/$R/Chr1Reference:/reference:ro" -v "$ROOT/$trial:/output" --entrypoint timeout canvas:1.11.0 "${MEMORY_TEST_TIMEOUT:-30m}" mono "$original" /reference/genome.fa /output/kmer.fa > "$trial/run.log" 2>&1 || rc=$?
                    printf 'Dictionary capacity: %s; exit status: %s; log: %s\n' "$limit" "$rc" "$trial/run.log"
                    if ((rc != 0)); then tail -n 8 "$trial/run.log"; fi
                done
            } > "$K/investigation/dictionary_capacity_tests.txt"
        fi
    fi
    if ((!SKIP_KMER_FULLGENOME && !SKIP_KMER_CREATION)); then
        # Planned 85M binary-patch experiment, not a previously validated full-genome result.
        patch patchKmerLimit "$original" "$P/dict85M/FlagUniqueKmers.exe" 85000000
        patch patchBookkeeping "/$P/dict85M/FlagUniqueKmers.exe" "$P/dict85M_bookkeeping/FlagUniqueKmers.exe" 0
        out="$K/1.11/dict85M_bookkeeping/illumina_GRCh38"
        legacy_run "$I/WholeGenomeFasta" "$out" "$P/dict85M_bookkeeping/FlagUniqueKmers.exe"
    fi
    out="$K/1.11/dict85M_bookkeeping/illumina_GRCh38"
    if [[ -s "$out/kmer.fa" ]]; then
        compare "$out/comparison.txt" python3 -u bin/03b_compare_kmer.py "$I/kmer.fa" "$out/kmer.fa" --all-contigs
    else echo 'Skipping 85M binary-patched full-genome comparison: FASTA unavailable'; fi

else
    echo "Skipping entire k-mer investigation"
fi

# 04 — Exclusion filters and comparison with UCSC annotations.
if ((!SKIP_FILTER13)); then
    mkdir -p "$F/UCSC_hg19" "$F/UCSC_hg38"
    generate "$F/GRC_GRCh38/filter13.bed" bash bin/04_create_filter13.sh
    generate "$F/GRC_GRCh38/filter13_extended.bed" bash bin/04_create_filter13.sh --all-regions
    { echo 'Illumina GRCh38 vs generated filter'; if diff -u "$I/filter13.bed" "$F/GRC_GRCh38/filter13.bed"; then echo 'MATCH'; else rc=$?; [[ "$rc" == 1 ]] || exit "$rc"; echo 'DIFFERENT'; fi; } > "$F/GRC_GRCh38/comparison.txt"
    { echo 'Illumina hg19 vs GRCh37 (normalised chromosome names)'; if diff -u <(sed 's/^chr//' "$R/illumina_hg19/filter13.bed") "$R/illumina_GRCh37/filter13.bed"; then echo 'MATCH'; else rc=$?; [[ "$rc" == 1 ]] || exit "$rc"; echo 'DIFFERENT'; fi; } > "$F/UCSC_hg19/GRCh37_filter_comparison.txt"
    python3 bin/04b_compare_filter.py "$R/UCSC_hg19/gap.txt" "$R/illumina_hg19/filter13.bed" --category centromere > "$F/UCSC_hg19/centromere_comparison.txt"
    python3 bin/04b_compare_filter.py "$R/UCSC_hg19/gap.txt" "$R/illumina_hg19/filter13.bed" > "$F/UCSC_hg19/full_comparison.txt"
    python3 bin/04b_compare_filter.py "$R/UCSC_hg38/centromeres.txt" "$I/filter13.bed" --format centromeres --category centromere > "$F/UCSC_hg38/centromere_comparison.txt"
    python3 bin/04b_compare_filter.py "$R/UCSC_hg38/gap.txt" "$I/filter13.bed" > "$F/UCSC_hg38/full_comparison.txt"
else
    echo "Skipping exclusion filter section (04)"
fi

# 05 — Ploidy VCFs. Set NFCORE_PLOIDY_DIR to the directory of the exact templates if available.
if ((!SKIP_PLOIDY)); then
    if ((FORCE)) || [[ ! -s results/ploidy_creation/GRCh38/ploidy_male.vcf || ! -s results/ploidy_creation/GRCh38/ploidy_female.vcf ]]; then
        rm -f -- results/ploidy_creation/GRCh38/ploidy_{male,female}.vcf
        python3 bin/05_create_ploidy.py "$I/WholeGenomeFasta/genome.fa.fai" "$R/GRC_GRCh38/PAR_GRCh38.tsv" GRCh38
    else
        echo 'Reusing existing ploidy VCFs'
    fi
    if [[ -n "${NFCORE_PLOIDY_DIR:-}" ]]; then
        for sex in male female; do [[ -s "$NFCORE_PLOIDY_DIR/ploidy_$sex.vcf" ]] || { echo "Missing $sex template" >&2; exit 2; }; done
        { for sex in male female; do echo "$sex: $NFCORE_PLOIDY_DIR/ploidy_$sex.vcf"; if diff -u "$NFCORE_PLOIDY_DIR/ploidy_$sex.vcf" "results/ploidy_creation/GRCh38/ploidy_$sex.vcf"; then echo MATCH; else rc=$?; [[ "$rc" == 1 ]] || exit "$rc"; echo DIFFERENT; fi; done; } > results/ploidy_creation/GRCh38/comparison.txt
    else echo 'Skipping nf-core template comparison: NFCORE_PLOIDY_DIR not set'; fi
else
    echo "Skipping ploidy section (05)"
fi

echo 'Reproduction commands completed. Review reports for differences.'
