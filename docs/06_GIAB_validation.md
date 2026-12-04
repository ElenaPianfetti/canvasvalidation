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

| Metric                      |            Value |
| --------------------------- | ---------------: |
| Read pairs                  |      441,957,241 |
| Total sequenced bases       |  219,763,641,914 |
| Assumed haploid genome size | 3,100,000,000 bp |
| Estimated raw coverage      |           70.89× |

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

| Build label   | Reference distribution |
| ------------- | ---------------------- |
| `hg38`        | `igenomes_hg38`        |
| `hg38_full`   | `1000genomes_GRCh38`   |
| `hg38_hs38d1` | `ncbi_GRCh38`          |
| `hg38_kmer`   | `illumina_GRCh38`      |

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
| ----- | ----------: | --------------------: |
| 10×   |         307 |            6 min 17 s |
| 30×   |         684 |           17 min 35 s |

Execution times are descriptive observations, not controlled performance benchmarks.

## Callset comparison

```bash
mkdir -p results/GIAB_validation/canvas/depth_comparison/baseline
python bin/GIAB_validation/compare_canvas_results.py GIAB/canvas/baseline/10x GIAB/canvas/baseline/30x \
    --details results/GIAB_validation/canvas/depth_comparison/baseline/matches.tsv \
    > results/GIAB_validation/canvas/depth_comparison/baseline/comparison.txt
```

The comparison accepts two output directories or compressed VCFs. It compares exact VCF data records (excluding headers), counts reference segments and gains/losses separately, and uses Canvas record classifications and total `FORMAT/CN` values. Event matching uses maximum one-to-one matching of PASS calls of the same direction at 50%, 80%, 90% and 100% reciprocal overlap, with and without an equal CN requirement. Autosomes and sex chromosomes are assessed separately. The detailed TSV records the 50% same-direction matches and unmatched events.

Base-level concordance uses only jointly called PASS bases; the variant-region denominator is restricted to those bases with a gain or loss in either callset. This complements event matching when segmentation differs. Filtered and uncalled regions are not assumed to be reference. Exit status 1 denotes unequal VCF data records (expected across depths); status 2 denotes a handled input or execution error.

### Baseline comparison results

| Autosomal metric                    |    10× |    30× |
| ----------------------------------- | -----: | -----: |
| PASS losses                         |     75 |    107 |
| PASS gains                          |     60 |     86 |
| Filtered losses                     |      1 |    105 |
| Filtered gains                      |      5 |     56 |
| Matched PASS events (50%, equal CN) |     97 |     97 |
| Fraction of PASS events matched     | 71.85% | 50.26% |

No VCF data records are exactly identical across depths. Nevertheless, 99.93% of jointly called autosomal PASS bases have equal copy number, and concordance within jointly called variant regions is 84.43%. These values measure agreement, not biological accuracy; neither depth is treated as truth.

See the [comparison summary](../results/GIAB_validation/canvas/depth_comparison/baseline/comparison.txt) and [detailed matches](../results/GIAB_validation/canvas/depth_comparison/baseline/matches.tsv).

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
| ---------------------- | ---: | ---: | ----: |
| 1–10 kb                |  220 |  402 |   622 |
| 10–100 kb              |    9 |   41 |    50 |
| 100 kb–1 Mb            |    0 |    1 |     1 |
| Total                  |  229 |  444 |   673 |

Size ranges are lower-inclusive and upper-exclusive. Of 39,081 SV deletion records, 673 meet the preparation criteria, including 51 of at least 10 kb.

### Evaluate the baseline

```bash
for depth in 10x 30x; do
    mkdir -p "results/GIAB_validation/canvas/benchmark/baseline/${depth}"
    python bin/GIAB_validation/evaluate_canvas_results.py "GIAB/canvas/baseline/${depth}" \
        --details "results/GIAB_validation/canvas/benchmark/baseline/${depth}/matches.tsv" \
        > "results/GIAB_validation/canvas/benchmark/baseline/${depth}/evaluation.txt"
done
```

The evaluation considers autosomal PASS losses and cumulative truth size thresholds of 1, 10 and 100 kb. Size thresholds apply to truth events, not Canvas calls. Maximum one-to-one matching is assessed at 50%, 80% and 90% reciprocal overlap, with and without equal CN. The TSV records 50% matches without requiring equal CN and identifies whether matched copy numbers agree. Truth-base sensitivity includes filtered and uncalled bases in the denominator. The number of Canvas calls fully contained in benchmark regions is reported separately; event matching itself uses all autosomal PASS losses.

### Deletion sensitivity results

For the 51 eligible truth deletions of at least 10 kb, requiring equal CN:

| Reciprocal overlap | 10× matched | 10× recall | 30× matched | 30× recall |
| ------------------ | ----------: | ---------: | ----------: | ---------: |
| 50%                |          25 |     49.02% |          37 |     72.55% |
| 80%                |          19 |     37.25% |          29 |     56.86% |
| 90%                |           8 |     15.69% |          22 |     43.14% |

| Truth-base metric (at least 10 kb) |    10× |    30× |
| ---------------------------------- | -----: | -----: |
| PASS equal CN                      | 54.24% | 62.67% |
| PASS different CN                  | 40.83% | 17.78% |
| No PASS call                       |  4.93% | 19.55% |

Recall improves at 30× for the primary size threshold. The only retained deletion of at least 100 kb matches at 10× at 50% overlap but not at 30×; a single event cannot support general conclusions about large-CNV sensitivity. No PASS call combines filtered and uncalled regions.

Reports: [10× summary](../results/GIAB_validation/canvas/benchmark/baseline/10x/evaluation.txt), [10× matches](../results/GIAB_validation/canvas/benchmark/baseline/10x/matches.tsv), [30× summary](../results/GIAB_validation/canvas/benchmark/baseline/30x/evaluation.txt), [30× matches](../results/GIAB_validation/canvas/benchmark/baseline/30x/matches.tsv).

## Functional experiments

All configurations use Canvas 1.40.0.1613 in `SmallPedigree-WGS` mode, the same HG002 SNV and ploidy inputs, and both nested sequencing depths. Group A holds the Illumina alignment and reference sequence constant while varying the reference resources. Group B uses the corrected Illumina configuration as its control and varies the reference distribution, alignment and corresponding modern k-mer mask together.

### Experimental matrix

| Group   | Configuration               | BAM build     | GenomeSize XML           | K-mer mask                   | Exclusion filter |
| ------- | --------------------------- | ------------- | ------------------------ | ---------------------------- | ---------------- |
| A0      | `baseline`                  | `hg38_kmer`   | Original                 | Original Illumina            | Original         |
| A1      | `reproduction`              | `hg38_kmer`   | Regenerated              | Historical 1.11              | Regenerated      |
| A2      | `corrected_kmer`            | `hg38_kmer`   | Regenerated              | Modern Illumina              | Regenerated      |
| A3      | `extended_filter`           | `hg38_kmer`   | Regenerated              | Historical 1.11              | Extended         |
| A4 / B0 | `combined_corrections`      | `hg38_kmer`   | Regenerated              | Modern Illumina              | Extended         |
| B1      | `igenomes`                  | `hg38`        | Regenerated              | Modern iGenomes              | Extended         |
| B2      | `ncbi`                      | `hg38_hs38d1` | Regenerated              | Modern NCBI                  | Extended         |
| B3      | `1000genomes`               | `hg38_full`   | Regenerated              | Modern 1000 Genomes          | Extended         |
| C1      | `ncbi_illumina_kmer`        | `hg38_hs38d1` | Regenerated NCBI         | Hybrid: Illumina primary     | Extended         |
| C2      | `1000genomes_illumina_kmer` | `hg38_full`   | Regenerated 1000 Genomes | Hybrid: Illumina primary     | Extended         |
| C3      | `illumina_ncbi_kmer`        | `hg38_kmer`   | Regenerated Illumina     | Hybrid: NCBI primary         | Extended         |
| C4      | `illumina_1000genomes_kmer` | `hg38_kmer`   | Regenerated Illumina     | Hybrid: 1000 Genomes primary | Extended         |

The historical mask is the 1.11 `dict85M_bookkeeping` reproduction, which retains the original uniqueness-annotation defect. Modern masks use the unmodified Canvas 1.40 generator. The extended filter additionally includes the chr7 heterochromatic interval. Each non-baseline configuration uses its reference-specific annotated GenomeSize XML. Generated resources are staged separately from the original Illumina resources.

### Execution and comparisons

Prepare the required modern masks if absent. For alternative references:

```bash
for reference in igenomes_hg38 ncbi_GRCh38 1000genomes_GRCh38; do
    bash bin/03a_create_kmer.sh "references/${reference}/Sequence/WholeGenomeFasta/genome.fa" "${reference}" || break
done
```

Run group A independently:

```bash
bash bin/GIAB_validation/run_canvas_experiments.sh baseline reproduction corrected_kmer extended_filter combined_corrections
```

Run group B, including the corrected Illumina control:

```bash
bash bin/GIAB_validation/run_canvas_experiments.sh combined_corrections igenomes ncbi 1000genomes
```

Run group C with both original control configurations and the corrected Illumina control:

```bash
bash bin/GIAB_validation/run_canvas_experiments.sh combined_corrections ncbi 1000genomes \
    ncbi_illumina_kmer 1000genomes_illumina_kmer illumina_ncbi_kmer illumina_1000genomes_kmer
```

Group C crosses alignment/reference context and primary chromosome uniqueness annotations for NCBI and 1000 Genomes. For each alternative, the four edges of the two-factor design are compared at both depths, while the existing group B diagonal comparison is retained. The alignment reference, BAM and GenomeSize XML remain paired. Hybrid masks retain the recipient's contig names, lengths, order and non-primary sequences (including case), and copy donor case annotations only on chr1–22, chrX, chrY and chrM after exact case-insensitive sequence validation. They are experimental masks, not valid independent genome-wide uniqueness estimates. The pinned [CanvasRunner source](https://github.com/Illumina/canvas/blob/7d032d8c43bb241cf62404c298d48bbd05cb1082/Src/Canvas/Canvas/CanvasRunner.cs#L343-L350) restricts per-chromosome binning jobs to autosomes and allosomes; [SNV jobs](https://github.com/Illumina/canvas/blob/7d032d8c43bb241cf62404c298d48bbd05cb1082/Src/Canvas/Canvas/CanvasRunner.cs#L640-L652) use the same selection and take BAM and SNV VCF inputs. This does not independently establish that every downstream operation ignores non-primary contigs. Alignment comparisons therefore measure changes in alignment/reference context at fixed primary annotations; they are not strictly BAM-only comparisons. Within-reference mask comparisons hold BAM and reference context constant. All group C runs and revised intermediate comparisons are complete; SNV counts and BAF remain identical within each alignment/reference context.

Hybrid FASTAs and metadata are generated under `GIAB/canvas/resources/hybrid_kmers/<configuration>/` and reused across depths. Stale or incomplete hybrid resources are rejected rather than overwritten. Approximately 13–14 GB of additional disk space is needed for the four uncompressed masks, excluding Canvas outputs. Completed runs retain the existing completion-based reuse behaviour; move affected run directories and hybrid resources explicitly if inputs change.

Without arguments, the batch runner processes all twelve configurations. Completed runs are reused, incomplete outputs are retained, and reports are regenerated. Output directories are `GIAB/canvas/<configuration>/<depth>/`. Final callset comparisons, depth comparisons and benchmark evaluations are written under [`results/GIAB_validation/canvas/`](../results/GIAB_validation/canvas/). The standalone comparison runner accepts the same configuration names when only analysis is required. Intermediate comparisons report overlap-weighted value differences over jointly covered interval spans at equal depths. All groups have been regenerated with the revised partition methodology below.

Reports are organised as follows (paths relative to `results/GIAB_validation/canvas/`):

| Directory                                              | Reports                                              |
| ------------------------------------------------------ | ---------------------------------------------------- |
| `A_reproduction_and_corrections/<comparison>/<depth>/` | `comparison.txt`, `matches.tsv`, `intermediates.txt` |
| `B_reference_comparison/<comparison>/<depth>/`         | `comparison.txt`, `matches.tsv`, `intermediates.txt` |
| `C_alignment_and_kmer_effects/<comparison>/<depth>/`   | `comparison.txt`, `matches.tsv`, `intermediates.txt` |
| `depth_comparison/<configuration>/`                    | `comparison.txt`, `matches.tsv`                      |
| `benchmark/<configuration>/<depth>/`                   | `evaluation.txt`, `matches.tsv`                      |

Each comparison is named `<first>_vs_<second>`. Benchmark and depth reports are stored once per configuration, including the shared corrected Illumina control. The local Canvas execution directories are unchanged.

### Partition visualization defect in Canvas 1.40.0.1613

During group C analysis, four 30× intermediate comparisons failed because `partition.bedgraph.gz` contained overlapping intervals. The two affected inputs were `ncbi_illumina_kmer` (chr6: 32494428–32529580) and `1000genomes_illumina_kmer` (chr19: 54604704–54681367, spanning two neighboring segments). A scan of all 24 partition bedGraphs found overlaps only in these two files. Inspection of `HG002.cleaned` and `HG002.partitioned` showed non-overlapping bins and distinct segment assignments in both regions. Independent reruns of CanvasPartition using the original cleaned inputs, filters, references and PerSampleHMM mode reproduced the decompressed partitioned files exactly, but did not produce the bedGraphs.

Source inspection at [Canvas commit 5d187fc](https://github.com/Illumina/canvas/tree/5d187fc) identified the cause: [CanvasPedigreeCaller](https://github.com/Illumina/canvas/blob/5d187fc/Src/Canvas/CanvasPedigreeCaller/CanvasPedigreeCaller.cs) retains the original segment objects, passes references to them into variant calling and merging, then exports the original list after merging. `OverlappingSegmentsRegion` retains the segment reference, and `ToList()` copies the list rather than the objects. [CanvasSegment.MergeIn](https://github.com/Illumina/canvas/blob/5d187fc/Src/Canvas/CanvasCommon/CanvasSegment.cs) mutates coordinates, bins and allele information in place. The original list can therefore contain both an expanded segment and its absorbed neighbors. This explains the observed end-coordinate extensions and means coverage values may also reflect merged bins. The final VCF is written before the partition visualization export, so the export itself does not feed back into calling; this is not an independent validation of final calls.

For all groups A–C, segment comparisons now reconstruct intervals from `HG002.partitioned`: group successive bins by chromosome and segment ID, use the first start and last end, and calculate the median column-4 bin coverage. Segment IDs are local labels, not cross-run identities. Internal gaps are included in segment spans; overlap-weighted segment statistics describe those spans, not exclusively sequenced bases. The median is in the original cleaned-bin coverage units, not the bedGraph's caller-derived normalization (which depends on merged copy-number calls). Raw, cleaned and partitioned bin comparisons and other metrics remain unchanged. Old bedGraph-based segment statistics are superseded, even for files without overlaps. Preserve all original Canvas outputs and regenerate all intermediate reports with `bash bin/GIAB_validation/compare_canvas_experiments.sh`.

**TODO:** patch upstream Canvas to preserve an independent pre-merge segmentation snapshot for visualization. This is outside the current validation scope.

### Final callsets

| Configuration               | 10× VCF records | 10× PASS losses | 10× PASS gains | 30× VCF records | 30× PASS losses | 30× PASS gains |
| --------------------------- | --------------: | --------------: | -------------: | --------------: | --------------: | -------------: |
| `baseline`                  |             307 |              75 |             60 |             684 |             107 |             86 |
| `reproduction`              |             307 |              75 |             60 |             684 |             107 |             86 |
| `corrected_kmer`            |             214 |              50 |             26 |             503 |              74 |             49 |
| `extended_filter`           |             308 |              75 |             61 |             690 |             107 |             87 |
| `combined_corrections`      |             217 |              50 |             27 |             509 |              74 |             50 |
| `igenomes`                  |             217 |              50 |             27 |             509 |              74 |             50 |
| `ncbi`                      |             219 |              55 |             28 |             502 |              70 |             42 |
| `1000genomes`               |             193 |              44 |             17 |             438 |              62 |             28 |
| `ncbi_illumina_kmer`        |             217 |              51 |             27 |             499 |              74 |             49 |
| `1000genomes_illumina_kmer` |             576 |             263 |             18 |             918 |             347 |             36 |
| `illumina_ncbi_kmer`        |             222 |              54 |             30 |             511 |              70 |             42 |
| `illumina_1000genomes_kmer` |             189 |              38 |             20 |             444 |              60 |             28 |

VCF record counts include reference segments, filtered records and sex chromosome records; PASS loss and gain counts are autosomal only.

Historical reproduction (A0 vs A1) yields exactly equal VCF data records, excluding headers, at both depths (307/307 and 684/684). The raw, cleaned and partitioned bins, SNV counts, BAF, B-allele bedGraph and local SD metric also match exactly at both depths. These results establish functional equivalence of the tested regenerated historical resources for HG002.

Correcting the mask alone (A1 vs A2) reduces autosomal PASS CNV counts from 135 to 76 at 10× and from 193 to 123 at 30×. Extending the filter alone (A1 vs A3) adds one PASS gain at each depth; all existing PASS autosomal events retain matches at 50% reciprocal overlap with equal CN. The same pattern is observed with the corrected mask (A2 vs A4). This does not establish an improvement in specificity.

### Intermediate effects of the k-mer correction

| Metric                     | Historical 10× | Corrected 10× | Historical 30× | Corrected 30× |
| -------------------------- | -------------: | ------------: | -------------: | ------------: |
| Raw bins                   |        505,718 |       501,793 |      1,471,342 |     1,460,811 |
| Cleaned bins               |        493,875 |       490,149 |      1,433,376 |     1,423,548 |
| Median raw bin length (bp) |          5,276 |         5,285 |          1,770 |         1,771 |

At 10× no complete raw bin intervals have identical start and end coordinates after correction. At 30×, 1,061,349 historical raw intervals retain identical coordinates and values; all raw bins on chr1–chr12 match, approximately 53.53% of chr13 bins match, and few match on subsequent chromosomes. This distribution is consistent with the previously identified overflow on chr13 at 30×. The genome-wide changes at 10× motivate checking whether Canvas's global target bin size differs; that mechanism is not established by the reports alone. Zero exact interval matches does not imply zero genomic overlap.

SNV counts, BAF and B-allele bedGraph content remain identical at both depths. The effect therefore arises in read-depth processing or its interaction with the unchanged allele information. Reconstructed segment counts decrease from 307 to 214 at 10× and from 684 to 503 at 30×; median segment spans increase from 155,812 to 789,253.5 bp and from 54,847 to 112,834 bp respectively. The overlap-weighted segment coverage MAE is 0.394397 and 0.264728 in original bin coverage units. The analysis does not independently establish the mechanism of each changed CNV call. See the [10×](../results/GIAB_validation/canvas/A_reproduction_and_corrections/reproduction_vs_corrected_kmer/10x/intermediates.txt) and [30×](../results/GIAB_validation/canvas/A_reproduction_and_corrections/reproduction_vs_corrected_kmer/30x/intermediates.txt) reports.

### Alternative reference distributions

| Alternative reference | Depth | Exact VCF records shared | Matched PASS autosomal CNVs | Joint PASS CN concordance | Joint PASS variant-region CN concordance |
| --------------------- | ----- | -----------------------: | --------------------------: | ------------------------: | ---------------------------------------: |
| `igenomes`            | 10x   |                      217 |                          77 |                   100.00% |                                  100.00% |
| `igenomes`            | 30x   |                      509 |                         124 |                   100.00% |                                  100.00% |
| `ncbi`                | 10x   |                        0 |                          69 |                    99.97% |                                   90.05% |
| `ncbi`                | 30x   |                        1 |                         101 |                    99.98% |                                   93.73% |
| `1000genomes`         | 10x   |                        0 |                          46 |                    99.97% |                                   83.49% |
| `1000genomes`         | 30x   |                        0 |                          77 |                    99.97% |                                   91.78% |

Comparisons are against `combined_corrections` at the same depth. Matching requires 50% reciprocal overlap, equal CN and the same direction. iGenomes yields identical VCF data records at both depths, establishing functional equivalence for the tested configuration, not independently proving that the masks or BAMs are identical. NCBI and 1000 Genomes produce non-identical callsets, with 1000 Genomes yielding fewer PASS gains and losses at both depths. Reference composition, mask uniqueness and alignment effects are confounded in these experiments.

### Alignment/reference and primary k-mer effects (group C)

The eight crossed comparisons separate primary chromosome mask changes at fixed alignment/reference context from alignment/reference changes at fixed primary annotations. The table reports base-pair-weighted absolute differences in reconstructed segment median coverage (MAE, original bin coverage units) and autosomal PASS copy-number concordance over jointly called bases variant in either run. MAE includes all reported chromosomes and segment spans, including internal gaps. Concordance is not a truth-based accuracy measure.

| Alternative reference | Changed factor                        | MAE 10× | MAE 30× | Variant CN concordance 10× | Variant CN concordance 30× |
| --------------------- | ------------------------------------- | ------: | ------: | -------------------------: | -------------------------: |
| ncbi                  | K-mer, Illumina alignment             |  0.1640 |  0.3669 |                     92.83% |                     94.10% |
| ncbi                  | K-mer, alternative alignment          |  0.1720 |  0.4005 |                     90.64% |                     93.42% |
| ncbi                  | Alignment/reference, Illumina mask    |  0.0250 |  0.0558 |                     97.99% |                     99.44% |
| ncbi                  | Alignment/reference, alternative mask |  0.0542 |  0.0374 |                     96.23% |                     99.76% |
| 1000genomes           | K-mer, Illumina alignment             |  0.2583 |  0.4682 |                     89.42% |                     93.28% |
| 1000genomes           | K-mer, alternative alignment          |  1.3030 |  2.1225 |                     14.05% |                     21.53% |
| 1000genomes           | Alignment/reference, Illumina mask    |  1.8157 |  2.6171 |                     10.02% |                     14.71% |
| 1000genomes           | Alignment/reference, alternative mask |  0.1812 |  0.0359 |                     87.24% |                     98.04% |

SNV allele counts and BAF are identical for every mask-only comparison at both depths, and differ for all alignment/reference comparisons. For NCBI, changing the mask has a larger segment coverage effect than changing the alignment/reference context in this design. For 1000 Genomes the effect is asymmetric: the hybrid using the Illumina mask with the 1000 Genomes alignment produces much lower variant-region concordance and greater segmentation fragmentation than the reciprocal hybrid. Reconstructed segment counts for native 1000 Genomes versus this hybrid are 193 versus 576 at 10× and 438 versus 920 at 30× (see [10× intermediates](../results/GIAB_validation/canvas/C_alignment_and_kmer_effects/1000genomes_illumina_kmer_vs_1000genomes/10x/intermediates.txt) and [30× intermediates](../results/GIAB_validation/canvas/C_alignment_and_kmer_effects/1000genomes_illumina_kmer_vs_1000genomes/30x/intermediates.txt)).

#### Investigation of the 1000 Genomes/Illumina hybrid

The outlier was investigated before interpretation. Regenerate the supporting diagnostics from completed runs and local masks using [`diagnose_1000genomes_hybrid.py`](../bin/GIAB_validation/diagnose_1000genomes_hybrid.py):

```bash
python3 bin/GIAB_validation/diagnose_1000genomes_hybrid.py
```

The script does not rerun Canvas. It produces [runtime input logs](../results/GIAB_validation/canvas/C_alignment_and_kmer_effects/1000genomes_hybrid_diagnostic/runtime_inputs.txt), [per-contig mask checksums and uppercase counts](../results/GIAB_validation/canvas/C_alignment_and_kmer_effects/1000genomes_hybrid_diagnostic/hybrid_mask.tsv), and [per-stage coverage statistics](../results/GIAB_validation/canvas/C_alignment_and_kmer_effects/1000genomes_hybrid_diagnostic/coverage.tsv). The checksum report includes chrM in the donor set, matching the hybrid generator; a nonzero exit indicates a mask mismatch. The coverage report uses column 4, unweighted across bins, at both depths for all four configurations. The numerical results below were obtained with the original interactive diagnostics; the repository script reproduces their coverage methodology and extends the mask check to chrM and the log extraction to the reciprocal hybrid.

[Runtime logs](../results/GIAB_validation/canvas/C_alignment_and_kmer_effects/1000genomes_hybrid_diagnostic/runtime_inputs.txt) for the two native controls and the outlier at both depths show the intended BAM, mask, exclusion filter, bin target and partition reference paths. Case-sensitive per-contig SHA-256 checks of the current hybrid FASTA, ignoring line wrapping, confirm identity with the Illumina mask for all 25 primary contigs, including chrM, and with the 1000 Genomes mask for the remaining 3,341 contigs. All 3,366 contig comparisons passed. These checks do not establish historical file hashes at execution time.

| Configuration               | Cleaned autosomal mean 10× | CV 10× | Cleaned autosomal mean 30× | CV 30× |
| --------------------------- | -------------------------: | -----: | -------------------------: | -----: |
| `combined_corrections`      |                   100.3388 | 0.1185 |                   102.1001 | 0.1294 |
| `1000genomes`               |                   100.2565 | 0.1178 |                   102.1563 | 0.1259 |
| `1000genomes_illumina_kmer` |                    99.5416 | 0.1406 |                   102.4274 | 0.1483 |
| `illumina_1000genomes_kmer` |                   100.2104 | 0.1180 |                   102.1652 | 0.1260 |

Raw bin coverage is already more variable on several chromosomes in the outlier, including chr6, chr15, chr17 and chr19. Cleaning reduces overall dispersion but leaves excess variability: autosomal CV (population standard deviation divided by mean, unweighted across bins) is 19.35% and 17.79% higher than native 1000 Genomes at 10× and 30× respectively. At 30×, CV is higher on all 22 autosomes, with the largest relative increases on chr6 (+60.9%), chr17 (+55.4%) and chr15 (+42.2%). Cleaned and partitioned bin summary statistics agree; the discrepancy precedes segmentation. See [coverage statistics](../results/GIAB_validation/canvas/C_alignment_and_kmer_effects/1000genomes_hybrid_diagnostic/coverage.tsv) for the raw, cleaned and partitioned values by chromosome and depth.

The [per-contig mask comparison](../results/GIAB_validation/canvas/C_alignment_and_kmer_effects/1000genomes_hybrid_diagnostic/hybrid_mask.tsv) shows that the Illumina mask contains more uppercase A/C/G/T positions on every autosome and allosome than the 1000 Genomes mask. One plausible explanation is that transferring annotations from the smaller Illumina reference admits positions whose read coverage is less reliable in the larger alignment context, whereas the reciprocal transfer excludes positions. The observed asymmetry supports context-dependent mask effects, but the mechanism has not been demonstrated by position-specific mask comparisons or read-level tracking. No additional Canvas runs or upstream patches were performed for this investigation.

### Deletion benchmark across configurations

Recall for the 51 eligible autosomal truth deletions of at least 10 kb, requiring equal CN. The last column is the percentage of all truth deletion bases assigned the correct PASS copy number.

| Configuration               | Depth | 50% overlap | 80% overlap | 90% overlap | Correct CN bases |
| --------------------------- | ----- | ----------: | ----------: | ----------: | ---------------: |
| `baseline`                  | 10x   |      49.02% |      37.25% |      15.69% |           54.24% |
| `baseline`                  | 30x   |      72.55% |      56.86% |      43.14% |           62.67% |
| `reproduction`              | 10x   |      49.02% |      37.25% |      15.69% |           54.24% |
| `reproduction`              | 30x   |      72.55% |      56.86% |      43.14% |           62.67% |
| `corrected_kmer`            | 10x   |      43.14% |      31.37% |       7.84% |           44.53% |
| `corrected_kmer`            | 30x   |      66.67% |      52.94% |      41.18% |           60.24% |
| `extended_filter`           | 10x   |      49.02% |      37.25% |      15.69% |           54.19% |
| `extended_filter`           | 30x   |      72.55% |      56.86% |      43.14% |           62.67% |
| `combined_corrections`      | 10x   |      43.14% |      33.33% |       7.84% |           44.28% |
| `combined_corrections`      | 30x   |      66.67% |      52.94% |      41.18% |           60.24% |
| `igenomes`                  | 10x   |      43.14% |      33.33% |       7.84% |           44.28% |
| `igenomes`                  | 30x   |      66.67% |      52.94% |      41.18% |           60.24% |
| `ncbi`                      | 10x   |      49.02% |      33.33% |      19.61% |           48.98% |
| `ncbi`                      | 30x   |      64.71% |      52.94% |      33.33% |           58.63% |
| `1000genomes`               | 10x   |      45.10% |      29.41% |      17.65% |           44.06% |
| `1000genomes`               | 30x   |      66.67% |      49.02% |      43.14% |           56.97% |
| `ncbi_illumina_kmer`        | 10x   |      45.10% |      35.29% |       9.80% |           47.51% |
| `ncbi_illumina_kmer`        | 30x   |      66.67% |      52.94% |      43.14% |           60.83% |
| `1000genomes_illumina_kmer` | 10x   |      41.18% |      31.37% |      13.73% |           51.84% |
| `1000genomes_illumina_kmer` | 30x   |      64.71% |      52.94% |      35.29% |           62.60% |
| `illumina_ncbi_kmer`        | 10x   |      47.06% |      31.37% |      17.65% |           45.73% |
| `illumina_ncbi_kmer`        | 30x   |      64.71% |      50.98% |      33.33% |           58.18% |
| `illumina_1000genomes_kmer` | 10x   |      43.14% |      31.37% |      15.69% |           41.55% |
| `illumina_1000genomes_kmer` | 30x   |      66.67% |      47.06% |      43.14% |           56.51% |

The corrected Illumina mask reduces measured deletion recall at both depths at the 50% threshold (25 to 22 matches at 10× and 37 to 34 at 30×). NCBI recovers the original Illumina 10× recall at this threshold and exceeds its 90% recall. At 30×, 1000 Genomes matches corrected Illumina's 50% recall despite fewer total PASS CNVs. These observations concern sensitivity on a restricted deletion truth set, not overall CNV accuracy or precision.

The 1000 Genomes/Illumina hybrid produces 263 and 347 autosomal PASS losses at 10× and 30×, compared with 44 and 62 for native 1000 Genomes. Its deletion recall at 50% reciprocal overlap with equal CN is 41.18% and 64.71%, compared with 45.10% and 66.67% for native 1000 Genomes. See the native-versus-hybrid callset comparisons ([10×](../results/GIAB_validation/canvas/C_alignment_and_kmer_effects/1000genomes_illumina_kmer_vs_1000genomes/10x/comparison.txt), [30×](../results/GIAB_validation/canvas/C_alignment_and_kmer_effects/1000genomes_illumina_kmer_vs_1000genomes/30x/comparison.txt)) and benchmark evaluations ([native](../results/GIAB_validation/canvas/benchmark/1000genomes/), [hybrid](../results/GIAB_validation/canvas/benchmark/1000genomes_illumina_kmer/)). The additional calls cannot be classified as false positives using this restricted benchmark.

## Current status and limitations

All 12 configurations have completed at both depths. All 36 equal-depth intermediate reports use the revised partition methodology, including the four previously failed comparisons. Comparing the regenerated report archive with the earlier repository snapshot, all 144 existing final-callset, depth and benchmark report files (including matching TSVs) are byte-identical; 32 intermediate reports were updated and four recovered. All 32 previous successful intermediate reports retain the same raw, cleaned and partitioned bin metrics and supplementary results, apart from descriptive heading changes. Historical intermediate equivalence is established at both depths. Group C isolates primary mask changes within a fixed alignment/reference context; group B does not isolate individual reference-related effects. The precise read-level mechanism of the 1000 Genomes hybrid outlier remains unverified.

The prepared benchmark is deletion-only, restricted to eligible autosomal events in benchmark regions. It does not support a comprehensive assessment of CNV accuracy or duplication sensitivity. Precision and F1 are deliberately not reported because unmatched Canvas calls may represent excluded or ambiguous truth events. The 10× reads are nested within the 30× dataset, so the two experiments are not independent replicates. The external preprocessing and alignment workflow still needs full provenance for end-to-end reproduction.
