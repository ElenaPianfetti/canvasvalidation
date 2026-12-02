# GIAB functional validation

## Dataset

The Genome in a Bottle (GIAB) HG002 Illumina 2×250 bp WGS dataset is used to prepare nested 10× and 30× read subsets for functional validation of Canvas. The original [paired FASTQs](https://42basepairs.com/browse/s3/giab/data/AshkenazimTrio/HG002_NA24385_son/NIST_Illumina_2x250bps/reads) comprise 34 paired chunks across two sequencing lanes.

## Standalone reproduction

The GIAB workflow is independent of `reproduce_project.sh`. Complete the reference input reproduction separately and use the shared project environment and Docker as described in the [README](../README.md#setup-and-reproduction).

### Starting from original FASTQs

```bash
bash bin/GIAB_validation/reproduce_GIAB_validation.sh --fastqs /path/to/fastqs
```

The script checks storage capacity before downloading, downloads the original reads and checksum files, calculates FASTQ statistics and produces the nested 10× and 30× subsets. It stops before external preprocessing and alignment. The original FASTQs are retained.

### Disk-space preflight

For a fresh preparation, the original compressed FASTQs occupy approximately 163 GiB. The storage utility budgets approximately 110 GiB for downsampled reads and adds a reserve of about 13% of remaining requirements. A fresh preparation on a single filesystem therefore requires approximately 310 GiB of free space. These figures are estimates, not guaranteed maximum output sizes.

The original reads are stored in the directory supplied through `--fastqs`; downsampled reads are stored in `GIAB/samples/HG002/downsampling_chunks/`. The utility groups destinations by filesystem and checks their combined requirements when they share a filesystem. Otherwise, each filesystem is checked separately. Existing complete downloads and reusable checkpoints reduce the remaining requirement. Existing nonempty downloads are checked against S3 object sizes, not against their published checksums. Insufficient capacity causes an error before data preparation begins. The individual download and downsampling scripts also perform stage-specific checks.

To inspect the estimate without downloading reads or generating downsampled files, activate the project Conda environment and run:

```bash
python3 bin/GIAB_validation/check_hg002_space.py --fastqs /path/to/fastqs
```

Use `--stage download` to check only the original reads, or `--stage downsample` to check only the downsampling of locally available pairs. The combined and download checks query S3 object metadata; the downsampling-only check does not require network access. The `--force` option budgets for regeneration of available downsampling chunks.

The estimate excludes subsequent merging, preprocessing, alignment and Canvas outputs. A fresh end-to-end download and downsampling run with these preflight checks remains to be validated.

### Starting from prepared BAMs

```bash
bash bin/GIAB_validation/reproduce_GIAB_validation.sh
```

This mode requires the eight marked BAMs described below and the reproduced reference resources. It checks the BAMs, downloads the HG002 v4.2.1 small-variant VCF and index if missing, prepares the sample-specific ploidy VCF if missing, checks compatibility and calculates and summarises alignment statistics. It then downloads and prepares the v5.0q deletion benchmark, runs the two Canvas baseline configurations if absent, compares the callsets and evaluates deletion sensitivity at both depths.

Existing completed Canvas runs are reused after checking their output VCF, error file and final checkpoint log. Incomplete runs are not overwritten. Comparison and evaluation reports are regenerated. The FASTQ storage preflight does not run in this mode. The individual commands below remain available for independent execution and inspection.

## Read preparation

Use the [shared project environment](../README.md#setup-and-reproduction), which includes SeqKit 2.14.0. Run the following commands from the repository root. The original FASTQs may be stored outside the repository.

### Download

```bash
bash bin/GIAB_validation/download_hg002.sh --fastqs /path/to/fastqs
```

The script downloads all 68 FASTQs and both published checksum files, reusing existing nonempty files after the storage utility checks their sizes against S3. Checksum verification is a separate step; the script does not verify them automatically.

### Calculate FASTQ statistics

```bash
bash bin/GIAB_validation/calculate_hg002_stats.sh --fastqs /path/to/fastqs
```

The script uses `seqkit stats -j 8 -T` to calculate per-file read counts and sequence lengths for the complete dataset. The report is saved in [`results/GIAB_validation/HG002_fastq_stats.tsv`](../results/GIAB_validation/HG002_fastq_stats.tsv), using filenames without their storage paths. Existing nonempty reports are reused unless `--force` is supplied. All 68 original FASTQs must be present when generating or regenerating the report.

| Metric | Value |
|---|---:|
| Read pairs | 441,957,241 |
| Total sequenced bases | 219,763,641,914 |
| Assumed haploid genome size | 3,100,000,000 bp |
| Estimated raw coverage | 70.89× |

### Downsample

```bash
python3 bin/GIAB_validation/downsample_hg002.py --fastqs /path/to/fastqs
```

Sampling fractions are calculated from the fixed total sequenced bases above and the assumed haploid genome size. The statistics report provides the provenance of these constants; it is not read by the downsampling script.

Each read pair is sampled together using a deterministic seed (2026–2059, one per chunk). The same random draw is used for both target depths, making the 10× subset a subset of the 30× dataset. Pair identifiers and sequence/quality lengths are checked during processing.

Completed chunks are stored in `GIAB/samples/HG002/downsampling_chunks/`, without merged FASTQs. Available input pairs can be processed in batches; completed checkpoints can be reused even when their original FASTQs have been moved elsewhere. Use `--force` to regenerate chunks with available input pairs. Once all 34 chunks are complete, aggregate statistics are written to `GIAB/samples/HG002/downsampling_stats.tsv`.

The target depths describe estimated raw sequencing coverage, not measured alignment coverage. Neither script deletes original FASTQs.


## Preprocessing and alignment

### FASTQ quality control

FastQC was run on the downsampled 10× and 30× FASTQs, including merged reads. The read chunks were merged by an external pipeline and preprocessed using fastp. The original full-depth FASTQs were not subjected to this FastQC assessment.

The [FastQC](../results/GIAB_validation/fastqc/) and [fastp](../results/GIAB_validation/fastp/) HTML reports are retained. The same preprocessed reads at each depth were aligned separately to the four reference distributions below, then coordinate-sorted and duplicate-marked. The exact external pipeline commands, software versions and parameters are not fully recorded in this repository.

| Build label | Reference distribution |
|---|---|
| `hg38` | `igenomes_hg38` |
| `hg38_full` | `1000genomes_GRCh38` |
| `hg38_hs38d1` | `ncbi_GRCh38` |
| `hg38_kmer` | `illumina_GRCh38` |

Each alignment reference is located at `references/<reference>/Sequence/WholeGenomeFasta/genome.fa`. Place the eight BAMs and their `.bam.bai` indexes in `GIAB/bam/`, using the naming convention `HG002_<depth>_<build>.marked.bam`. The directory may be a symbolic link.


### Alignment and variant compatibility

Place the HG002 [GRCh38 v4.2.1 small-variant benchmark](https://ftp-trace.ncbi.nlm.nih.gov/ReferenceSamples/giab/release/AshkenazimTrio/HG002_NA24385_son/NISTv4.2.1/) VCF and its tabix index in `GIAB/vcf/`, named `HG002_GRCh38_1_22_v4.2.1_benchmark.vcf.gz` and `HG002_GRCh38_1_22_v4.2.1_benchmark.vcf.gz.tbi`. This VCF supplies B-allele sites, not CNV truth calls.

Compatibility between the eight BAM files, their corresponding reference FASTAs and the small-variant VCF was verified using:

```bash
bash bin/GIAB_validation/check_hg002_compatibility.sh
```

All BAM contig names and lengths match their corresponding reference FASTAs. All chromosomes containing variant records are present in each reference, and no reference allele mismatches were detected.

The same benchmark VCF can therefore be used across all four GRCh38 reference distributions and both sequencing depths without reference-specific modifications for the checked variants. The checks do not prove whole-genome sequence identity of the alignments.

See the [compatibility report](../results/GIAB_validation/HG002_compatibility.txt).

### Alignment statistics

The eight coordinate-sorted, duplicate-marked BAM files were indexed and assessed using samtools.

```bash
bash bin/GIAB_validation/calculate_hg002_alignment_stats.sh
python bin/GIAB_validation/summarise_hg002_alignment_stats.py
```

Individual alignment reports are available in [results/GIAB_validation/alignment_stats/](../results/GIAB_validation/alignment_stats/), alongside the [consolidated summary](../results/GIAB_validation/HG002_alignment_stats.tsv).

Alignment percentages are calculated relative to primary read counts. Mean sequencing depth and coverage breadth are calculated across chromosomes 1–22, weighted by chromosome length to ensure comparability across reference distributions.

Effective autosomal sequencing depth ranges from 9.757× to 9.927× for the 10× datasets and from 29.012× to 29.505× for the 30× datasets.

## Canvas baseline execution

### Sample-specific ploidy

Use the generated male GRCh38 ploidy template described in [Ploidy](05_ploidy.md), replacing the generic sample name with HG002:

```bash
printf 'HG002\n' | bcftools reheader -s /dev/stdin -o GIAB/vcf/HG002_ploidy.vcf results/ploidy_creation/GRCh38/ploidy_male.vcf
```

The same ploidy VCF and small-variant VCF are used at both depths.

### Docker environment

Canvas 1.40.0.1613 runs in the dedicated container. The Dockerfile restores executable permissions for bundled tools and launchers, adds the .NET runtime to PATH and installs the legacy libpng12 dependency required by `bedGraphToBigWig`. These changes allow full CNV calling without modifying Canvas source code. The legacy environment is intended for controlled reproduction, not general-purpose deployment.

```bash
docker build -t create-genome-size:5.2.10.49 containers/create-genome-size
docker build -t canvas:1.40.0.1613 containers/canvas-1.40
```

### Run the baseline

The runner uses `SmallPedigree-WGS` with HG002 as a single proband. It selects the Illumina GRCh38 BAM (`hg38_kmer`), original `kmer.fa` and `filter13.bed`, and the original genome FASTA and GenomeSize XML in `Sequence/WholeGenomeFasta/`. The BAM directory is resolved before mounting it into Docker.

```bash
bash bin/GIAB_validation/run_canvas.sh baseline 10x
bash bin/GIAB_validation/run_canvas.sh baseline 30x
```

Output directories are `GIAB/canvas/baseline/10x/` and `GIAB/canvas/baseline/30x/`. Existing output directories are not overwritten. Both runs completed checkpoint 06 (variant calling), producing `CNV.vcf.gz`. Retain the logs and intermediate files locally for subsequent comparisons.

| Depth | VCF records | Observed elapsed time |
|---|---:|---:|
| 10× | 307 | 6 min 17 s |
| 30× | 684 | 17 min 35 s |

Execution times are descriptive observations, not controlled performance benchmarks.

## Callset comparison

```bash
mkdir -p results/GIAB_validation/canvas
python bin/GIAB_validation/compare_canvas_results.py GIAB/canvas/baseline/10x GIAB/canvas/baseline/30x \
    --details results/GIAB_validation/canvas/baseline_10x_vs_30x_matches.tsv \
    > results/GIAB_validation/canvas/baseline_10x_vs_30x.txt
```

The comparison accepts two output directories or compressed VCFs. It compares exact VCF data records (excluding headers), counts reference segments and gains/losses separately, and uses Canvas record classifications and total `FORMAT/CN` values. Event matching uses maximum one-to-one matching of PASS calls of the same direction at 50%, 80%, 90% and 100% reciprocal overlap, with and without an equal CN requirement. Autosomes and sex chromosomes are assessed separately. The detailed TSV records the 50% same-direction matches and unmatched events.

Base-level concordance uses only jointly called PASS bases; the variant-region denominator is restricted to those bases with a gain or loss in either callset. This complements event matching when segmentation differs. Filtered and uncalled regions are not assumed to be reference. Exit status 1 denotes unequal VCF data records (expected across depths); status 2 denotes a handled input or execution error.

### Baseline comparison results

| Autosomal metric | 10× | 30× |
|---|---:|---:|
| PASS losses | 75 | 107 |
| PASS gains | 60 | 86 |
| Filtered losses | 1 | 105 |
| Filtered gains | 5 | 56 |
| Matched PASS events (50%, equal CN) | 97 | 97 |
| Fraction of PASS events matched | 71.85% | 50.26% |

No VCF data records are exactly identical across depths. Nevertheless, 99.93% of jointly called autosomal PASS bases have equal copy number, and concordance within jointly called variant regions is 84.43%. These values measure agreement, not biological accuracy; neither depth is treated as truth.

See the [comparison summary](../results/GIAB_validation/canvas/baseline_10x_vs_30x.txt) and [detailed matches](../results/GIAB_validation/canvas/baseline_10x_vs_30x_matches.tsv).

## Independent deletion benchmark

### Download and preparation

The [HG002 GRCh38 v5.0q release](https://ftp-trace.ncbi.nlm.nih.gov/giab/ftp/release/AshkenazimTrio/HG002_NA24385_son/v5.0q/) provides a sequence-resolved variant VCF and benchmark regions. It contains deletion and insertion records, not a comprehensive absolute copy-number truth set. Insertions are not automatically treated as duplications.

```bash
bash bin/GIAB_validation/download_hg002_sv_benchmark.sh
python bin/GIAB_validation/prepare_hg002_cnv_benchmark.py > results/GIAB_validation/HG002_cnv_benchmark.txt
```

The download script retrieves the VCF, tabix index and benchmark BED in `GIAB/benchmark/v5.0q/`. The preparation script retains simple autosomal deletions of at least 1 kb by default, accepts unfiltered (`.`) and PASS records, derives zero-based half-open intervals from REF and ALT, checks SVLEN consistency and infers CN from diploid genotypes (heterozygous: CN 1; homozygous alternate: CN 0). Deletions must be fully contained in the benchmark regions; overlapping SV deletions, including smaller or filtered events, are conservatively excluded. This does not guarantee that all other complex copy-number changes have been excluded.

The output `HG002_GRCh38_v5.0q_deletions.bed` has four columns: chromosome, start, end and expected CN. Use `--force` to regenerate an existing output. The [preparation report](../results/GIAB_validation/HG002_cnv_benchmark.txt) records the exclusion counts.

| Retained deletion size | CN 0 | CN 1 | Total |
|---|---:|---:|---:|
| 1–10 kb | 220 | 402 | 622 |
| 10–100 kb | 9 | 41 | 50 |
| 100 kb–1 Mb | 0 | 1 | 1 |
| Total | 229 | 444 | 673 |

Size ranges are lower-inclusive and upper-exclusive. Of 39,081 SV deletion records, 673 meet the preparation criteria, including 51 of at least 10 kb.

### Evaluate the baseline

```bash
for depth in 10x 30x; do
    python bin/GIAB_validation/evaluate_canvas_results.py "GIAB/canvas/baseline/${depth}" \
        --details "results/GIAB_validation/canvas/baseline_${depth}_benchmark_matches.tsv" \
        > "results/GIAB_validation/canvas/baseline_${depth}_benchmark.txt"
done
```

The evaluation considers autosomal PASS losses and cumulative truth size thresholds of 1, 10 and 100 kb. Size thresholds apply to truth events, not Canvas calls. Maximum one-to-one matching is assessed at 50%, 80% and 90% reciprocal overlap, with and without equal CN. The TSV records 50% matches without requiring equal CN and identifies whether matched copy numbers agree. Truth-base sensitivity includes filtered and uncalled bases in the denominator. The number of Canvas calls fully contained in benchmark regions is reported separately; event matching itself uses all autosomal PASS losses.

### Deletion sensitivity results

For the 51 eligible truth deletions of at least 10 kb, requiring equal CN:

| Reciprocal overlap | 10× matched | 10× recall | 30× matched | 30× recall |
|---|---:|---:|---:|---:|
| 50% | 25 | 49.02% | 37 | 72.55% |
| 80% | 19 | 37.25% | 29 | 56.86% |
| 90% | 8 | 15.69% | 22 | 43.14% |

| Truth-base metric (at least 10 kb) | 10× | 30× |
|---|---:|---:|
| PASS equal CN | 54.24% | 62.67% |
| PASS different CN | 40.83% | 17.78% |
| No PASS call | 4.93% | 19.55% |

Recall improves at 30× for the primary size threshold. The only retained deletion of at least 100 kb matches at 10× at 50% overlap but not at 30×; a single event cannot support general conclusions about large-CNV sensitivity. No PASS call combines filtered and uncalled regions.

Reports: [10× summary](../results/GIAB_validation/canvas/baseline_10x_benchmark.txt), [10× matches](../results/GIAB_validation/canvas/baseline_10x_benchmark_matches.tsv), [30× summary](../results/GIAB_validation/canvas/baseline_30x_benchmark.txt), [30× matches](../results/GIAB_validation/canvas/baseline_30x_benchmark_matches.tsv).

## Current status and limitations

The original-input baseline and its deletion evaluation are complete. Functional equivalence of regenerated historical inputs, effects of the corrected k-mer mask and extended exclusion filter, and evaluation of alternative reference distributions remain pending. Comparisons should hold sequencing depth, sample-specific inputs and Canvas version constant when isolating reference-resource changes.

The prepared benchmark is deletion-only, restricted to eligible autosomal events in benchmark regions. It does not support a comprehensive assessment of CNV accuracy or duplication sensitivity. Precision and F1 are deliberately not reported because unmatched Canvas calls may represent excluded or ambiguous truth events. The 10× reads are nested within the 30× dataset, so the two experiments are not independent replicates. The external preprocessing and alignment workflow still needs full provenance for end-to-end reproduction.
