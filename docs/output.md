# Canvasvalidation: Output

## Introduction

This document describes the resources and comparison reports produced by the Canvasvalidation Nextflow pipeline.

All paths are relative to the output directory specified using `--outdir`.
The files produced depend on the references included in the samplesheet, the availability of precomputed resources and the selected configuration.

The pipeline provides both machine-readable results and human-readable reports.
Comparison summaries are also collected into an interactive MultiQC report.

## Pipeline overview

The pipeline produces outputs for the following analysis stages:

- [Reference preparation](#reference-preparation)
- [Reference comparison](#reference-comparison)
- [GenomeSize.xml analysis](#genomesizexml-analysis)
- [K-mer mask analysis](#k-mer-mask-analysis)
- [Exclusion filter analysis](#exclusion-filter-analysis)
- [Ploidy analysis](#ploidy-analysis)
- [MultiQC](#multiqc)
- [Pipeline information](#pipeline-information)

The main output directories are organised as follows:

```text
<outdir>/
├── references/
├── reference_comparison/
├── genome_size/
│   ├── <reference_id>/
│   │   ├── generated/
│   │   └── annotated/
│   └── comparison/
├── kmer/
│   ├── <reference_id>/
│   │   └── generated/
│   │       └── modern/
│   ├── comparison/
│   ├── inspection/
│   └── check/
├── filter/
│   ├── GRC_GRCh38/
│   │   └── generated/
│   ├── comparison/
│   └── annotation/
├── ploidy/
│   ├── <reference_id>/
│   │   └── generated/
│   └── comparison/
├── multiqc/
└── pipeline_info/
```

The `<reference_id>` placeholder corresponds to the reference identifier provided in the samplesheet.

Comparison filenames generally follow the convention:

```text
<original_id>_vs_<candidate_id>.<report_type>.<extension>
```

K-mer comparison filenames additionally include the generation mode:

```text
<original_id>_vs_<candidate_id>_<mode>.<report_type>.<extension>
```

The current main workflow uses the `modern` mode for Canvas 1.40 masks, including user-supplied precomputed masks.

## Reference preparation

Reference genomes are downloaded from the configured sources or reused from an existing reference directory.

FASTA indexes and sequence dictionaries are generated for each reference using SAMtools.

<details markdown="1">
<summary>Output files</summary>

- `references/<reference_id>/Sequence/WholeGenomeFasta/`
  - `genome.fa`: downloaded reference genome sequence.
  - `genome.fa.fai`: FASTA index.
  - `genome.dict`: sequence dictionary.
  - `GenomeSize.xml`: original GenomeSize file, where downloaded
    as part of the Illumina reference resources.
- `references/<original_id>/`
  - `kmer.fa`: downloaded original Canvas k-mer uniqueness mask.
  - `filter13.bed`: downloaded original Canvas exclusion filter.
  - Additional files distributed with the original Canvas resources.
- `references/GRC_GRCh38/`
  - Downloaded GRC modelled-region annotations.
- `references/UCSC_hg38/`
  - Downloaded and decompressed UCSC gap and centromere annotations.

</details>

The FASTA index records contig names, sequence lengths, byte offsets and FASTA line-layout information.

The sequence dictionary records contig names, lengths and sequence MD5 checksums.
Its URI metadata is set to `genome.fa` to avoid embedding machine-specific absolute paths.

When existing resources are provided using `--ref_dir`, the download processes are skipped.
Consequently, the original FASTA files and auxiliary annotations are not necessarily copied to the output directory.

The generated FASTA indexes and sequence dictionaries are published regardless of how the reference genomes were obtained.

For the scientific background of the selected reference genomes, see [Reference genomes](01_reference_genomes.md).

## Reference comparison

Each candidate reference is compared against the original Illumina reference.

The comparisons examine contig composition, sequence lengths, relative contig order and sequence identity.

### FASTA index comparison

<details markdown="1">
<summary>Output files</summary>

- `reference_comparison/`
  - `*.fai_mqc.json`: comparison summary for MultiQC.
  - `*.fai_differences.tsv`: contig-level structural differences.

</details>

The FASTA index comparison identifies:

- Contigs shared between the original and candidate references.
- Contigs present in only one reference.
- Differences in sequence lengths.
- Differences in the relative order of shared contigs.

The differences TSV contains the following columns:

| Column                      | Description                                       |
| --------------------------- | ------------------------------------------------- |
| `contig`                    | Contig identifier.                                |
| `original_length`           | Contig length in the original reference.          |
| `candidate_length`          | Contig length in the candidate reference.         |
| `original_shared_position`  | Relative position among shared original contigs.  |
| `candidate_shared_position` | Relative position among shared candidate contigs. |
| `difference`                | Type of structural difference.                    |

Additional candidate contigs do not necessarily indicate an error.
Different reference distributions may contain additional alternate, decoy or other auxiliary sequences.

### Sequence dictionary comparison

<details markdown="1">
<summary>Output files</summary>

- `reference_comparison/`
  - `*.dict_mqc.json`: dictionary comparison summary for MultiQC.
  - `*.dict_differences.tsv`: contig-level dictionary differences.

</details>

The dictionary comparison uses sequence MD5 checksums to assess sequence identity between shared contigs.

| Column                      | Description                                       |
| --------------------------- | ------------------------------------------------- |
| `contig`                    | Contig identifier.                                |
| `original_md5`              | Original sequence MD5 checksum.                   |
| `candidate_md5`             | Candidate sequence MD5 checksum.                  |
| `original_shared_position`  | Relative position among shared original contigs.  |
| `candidate_shared_position` | Relative position among shared candidate contigs. |
| `difference`                | Type of dictionary difference.                    |

Shared contigs with mismatching MD5 checksums are selected for further sequence comparison.

### Contig sequence comparison

<details markdown="1">
<summary>Output files</summary>

- `reference_comparison/`
  - `*_<contig>.chr_mqc.json`: sequence comparison summary for an
    individual contig.

</details>

For contigs with mismatching dictionary MD5 checksums, the pipeline extracts the corresponding sequences using `samtools faidx`.

Sequences are converted to uppercase before calculating their raw sequence checksums.
Additional normalised checksums are calculated after replacing all characters other than A, C, G and T with N.

The report includes:

- Original and candidate sequence lengths.
- Raw sequence MD5 checksums and their agreement.
- Normalised sequence MD5 checksums and their agreement.
- Numbers of known nucleotide bases (A, C, G and T).

This comparison helps distinguish differences in ambiguous nucleotide representations from differences that remain after normalisation.

A matching normalised checksum does not imply that the original FASTA sequences are byte-identical.

Contig-level comparison reports are produced only for shared contigs with mismatching dictionary MD5 checksums.

## GenomeSize.xml analysis

Canvas uses GenomeSize.xml to describe reference contigs and their associated sequence properties and annotations.

The pipeline generates a GenomeSize.xml file for each reference, annotates it using the original Illumina GenomeSize.xml and compares the annotated file against the original.

### GenomeSize generation and annotation

<details markdown="1">
<summary>Output files</summary>

- `genome_size/<reference_id>/generated/`
  - `GenomeSize.xml`: file generated using Illumina
    CreateGenomeSizeFile 5.2.10.49.
- `genome_size/<reference_id>/annotated/`
  - `GenomeSize.xml`: generated file with reference-specific
    annotations.

</details>

The generated file describes the contigs in the supplied reference genome.

The annotation step uses the original Illumina file to reproduce the relevant contig annotations.

Both files retain the expected GenomeSize.xml filename but are published in separate directories to distinguish the unannotated and annotated resources.

### GenomeSize comparison

<details markdown="1">
<summary>Output files</summary>

- `genome_size/comparison/`
  - `*.genomesize_mqc.json`: comparison summary for MultiQC.
  - `*.genomesize_differences.tsv`: attribute-level differences.

</details>

The comparison examines contig composition, sequence-related attributes and annotations.

The original Illumina GenomeSize.xml is compared against the generated and annotated file for each reference, including the Illumina reference itself.

| Column            | Description                   |
| ----------------- | ----------------------------- |
| `contig`          | Contig identifier.            |
| `attribute`       | XML attribute being compared. |
| `original`        | Original attribute value.     |
| `candidate`       | Candidate attribute value.    |
| `difference_type` | Type of difference.           |

Contig name normalisation is disabled by default for this comparison.

See [GenomeSize.xml](02_genome_size.md) for the original scientific investigation and reproduction methodology.

## K-mer mask analysis

Canvas k-mer uniqueness masks use nucleotide case to represent whether a k-mer starting at a genomic position is classified as unique.

The pipeline generates modern Canvas 1.40 masks or reuses precomputed masks supplied in the samplesheet.

Each mask is compared against the original Illumina Canvas mask, and selected disagreements are investigated further.

### K-mer mask generation

<details markdown="1">
<summary>Output files</summary>

- `kmer/<reference_id>/generated/modern/`
  - `kmer.fa`: generated k-mer uniqueness mask.
  - `run.log`: original mask generation log.
  - `run_sanitized.log`: log with variable timestamp information
    removed.

</details>

The raw generation log is retained for scientific and computational traceability.
The sanitised log supports deterministic testing.

When a precomputed mask is provided through the `kmer_1_40` samplesheet column, the generation process is skipped for that reference.

In this case, the mask remains available to the downstream analyses, but KMERCREATE does not publish a generated mask or generation logs.

The KMERCREATE module also supports `legacy` and `legacy_patched` modes for historical Canvas 1.11 generation.
These modes are tested at module level but are not invoked by the current main workflow.

### K-mer mask comparison

<details markdown="1">
<summary>Output files</summary>

- `kmer/comparison/`
  - `*.kmer_mqc.json`: overall comparison summary for MultiQC.
  - `*.kmer_contigs.tsv`: complete per-contig disagreement statistics
    within the selected comparison scope.
  - `*.kmer_differences.tsv`: selected individual disagreement
    positions.
  - `*.kmer_unmatched_contigs.tsv`: contigs present in only one
    of the compared masks.

</details>

The comparison distinguishes differences in nucleotide identity from differences in nucleotide case.

The default comparison scope consists of the primary GRCh38 contigs: chromosomes 1–22, X, Y and the mitochondrial contig.

The per-contig report contains:

| Column                   | Description                                                                                                            |
| ------------------------ | ---------------------------------------------------------------------------------------------------------------------- |
| `contig`                 | Contig identifier.                                                                                                     |
| `length`                 | Contig sequence length.                                                                                                |
| `nucleotide_differences` | Positions with different nucleotides after ignoring case.                                                              |
| `original_unique_only`   | Positions with an uppercase original nucleotide and lowercase generated nucleotide, with matching nucleotide identity. |
| `generated_unique_only`  | Positions with a lowercase original nucleotide and uppercase generated nucleotide, with matching nucleotide identity.  |
| `case_differences`       | Sum of original-only and generated-only uniqueness annotations.                                                        |
| `case_disagreement_pct`  | Percentage of contig positions with case disagreements.                                                                |
| `status`                 | Overall comparison status for the contig.                                                                              |

The case disagreement percentage is calculated using the full length of the compared contig as the denominator.

Nucleotide differences are counted separately from uniqueness disagreements and are not included in the case disagreement count.

The individual differences report contains:

| Column            | Description                                       |
| ----------------- | ------------------------------------------------- |
| `contig`          | Contig identifier.                                |
| `position`        | One-based genomic position.                       |
| `original_base`   | Nucleotide in the original mask, including case.  |
| `generated_base`  | Nucleotide in the generated mask, including case. |
| `difference_type` | Classification of the disagreement.               |

The possible difference types are:

| Difference type         | Meaning                                                    |
| ----------------------- | ---------------------------------------------------------- |
| `NUCLEOTIDE_DIFFERENCE` | Different nucleotide identity.                             |
| `ORIGINAL_UNIQUE_ONLY`  | Only the original mask classifies the position as unique.  |
| `GENERATED_UNIQUE_ONLY` | Only the generated mask classifies the position as unique. |

The differences report contains the first five disagreement positions per compared contig by default.

This limit applies to the reported individual positions, not to the aggregate disagreement counts.

The unmatched-contig report contains the contig identifier, sequence length, comparison status and whether the contig belongs to the selected comparison scope.

When interpreting the results, distinguish the default primary-contig comparison from historical comparisons covering all shared contigs.

### K-mer mask inspection

<details markdown="1">
<summary>Output files</summary>

- `kmer/inspection/`
  - `*.kmer_inspection.txt`: inspection report for selected
    disagreement positions.

</details>

The inspection step extracts the relevant positions from the original and generated masks using `samtools faidx`.

This provides an independent extraction of the nucleotide and case annotations at the positions reported by KMERCOMPARE.

The inspection reports retain the distinction between nucleotide differences and uniqueness disagreements.

Only the positions included in the individual differences TSV are inspected.

### K-mer uniqueness checks

<details markdown="1">
<summary>Output files</summary>

- `kmer/check/`
  - `*.kmer_check.txt`: human-readable report containing extracted
    k-mers, reverse complements, genomic hit locations and
    uniqueness classifications.
  - `*.kmer_check.tsv`: machine-readable uniqueness-check results.

</details>

For selected uniqueness disagreements, the pipeline extracts the k-mer starting at the reported position from the corresponding reference genome.

The default k-mer length is 35.

The reference genome is searched for exact occurrences of both the extracted k-mer and its reverse complement.
The search covers the corresponding reference genome, not only the primary contigs selected for mask comparison.

Both forward and reverse-complement occurrences contribute to the uniqueness classification.

Self-reverse-complementary k-mers are handled without counting the same genomic occurrence twice.

The results TSV contains:

| Column               | Description                                      |
| -------------------- | ------------------------------------------------ |
| `contig`             | Contig containing the investigated position.     |
| `position`           | One-based start position of the extracted k-mer. |
| `difference_type`    | Original uniqueness disagreement classification. |
| `kmer`               | Extracted forward k-mer sequence.                |
| `reverse_complement` | Reverse complement of the extracted k-mer.       |
| `forward_hits`       | Number of exact forward occurrences.             |
| `reverse_hits`       | Number of exact reverse-complement occurrences.  |
| `total_hits`         | Total number of counted occurrences.             |
| `unique`             | Whether exactly one occurrence was detected.     |

The human-readable report lists up to 20 genomic hit locations per investigated position by default.

This limit affects only the displayed locations.
The occurrence counts include all detected hits.

A k-mer is classified as unique when exactly one occurrence is found in the reference genome.

Nucleotide identity differences are not included in this uniqueness investigation.

The uniqueness checks provide evidence for the selected disagreement positions.
They do not constitute an exhaustive investigation of all mask disagreements.

See [K-mer uniqueness masks](03_kmer.md) and the associated [investigations](investigations/) for the historical mask reproduction and discrepancy analyses.

## Exclusion filter analysis

Canvas uses filter13.bed to identify genomic regions excluded from analysis.

The pipeline reconstructs the original GRCh38 exclusion filter using GRC modelled-region annotations, compares it against the original Illumina filter and investigates its overlap with UCSC annotations.

### Exclusion filter generation

<details markdown="1">
<summary>Output files</summary>

- `filter/GRC_GRCh38/generated/`
  - `filter13.bed`: reconstructed exclusion filter.

</details>

The filter is generated once per reference assembly rather than separately for every reference genome.

By default, the generation step selects GRC modelled centromere regions.

For GRCh38, the historical reconstruction contains 24 centromere intervals corresponding to chromosomes 1–22, X and Y.

The historical coordinate convention is intentionally preserved to reproduce the original Canvas filter.

The module also supports including GRC heterochromatin regions through its optional `all_regions` setting.
This is disabled by default.

### Exclusion filter comparison

<details markdown="1">
<summary>Output files</summary>

- `filter/comparison/`
  - `*.filter_comparison_mqc.json`: comparison summary for MultiQC.
  - `*.filter_comparison.txt`: human-readable comparison report.
  - `*.filter_differences.tsv`: individual interval differences.

</details>

The reconstructed filter is compared against the original Illumina filter.

The comparison examines interval coordinates, annotations and file identity.

The differences TSV contains:

| Column                 | Description                                |
| ---------------------- | ------------------------------------------ |
| `contig`               | Contig identifier.                         |
| `start`                | Interval start coordinate.                 |
| `end`                  | Interval end coordinate.                   |
| `original_annotation`  | Original interval annotation.              |
| `generated_annotation` | Generated interval annotation.             |
| `difference_type`      | Type of interval or annotation difference. |

The comparison reports distinguish identical files from files containing interval-level or annotation differences.

### Exclusion filter annotation

<details markdown="1">
<summary>Output files</summary>

- `filter/annotation/`
  - `*.filter_annotation_mqc.json`: annotation summary for MultiQC.
  - `*.filter_annotation.txt`: human-readable annotation report.
  - `*.filter_annotation_intervals.tsv`: interval-level coverage
    results.
  - `*.filter_annotation_summary.tsv`: coverage summary by
    annotation category.

</details>

The original Illumina exclusion filter is compared against two UCSC annotation datasets:

- hg38 gap annotations.
- hg38 centromere annotations.

The annotation dataset is identified in the report filename using the `gap` or `centromeres` suffix.

The interval-level report contains:

| Column                         | Description                                          |
| ------------------------------ | ---------------------------------------------------- |
| `contig`                       | Contig identifier.                                   |
| `start`                        | Annotation interval start.                           |
| `end`                          | Annotation interval end.                             |
| `category`                     | Annotation category.                                 |
| `length`                       | Annotation interval length.                          |
| `covered_bases`                | Number of bases covered by the exclusion filter.     |
| `uncovered_bases`              | Number of bases not covered by the exclusion filter. |
| `coverage_pct`                 | Percentage of the annotation interval covered.       |
| `status`                       | Coverage classification.                             |
| `overlapping_filter_intervals` | Overlapping original filter intervals.               |

The coverage classifications are:

| Status        | Meaning                                                                   |
| ------------- | ------------------------------------------------------------------------- |
| `EXACT`       | An exclusion filter interval has exactly the same coordinates.            |
| `COVERED`     | The annotation interval is fully covered without an exact interval match. |
| `PARTIAL`     | Only part of the annotation interval is covered.                          |
| `NOT_COVERED` | No overlap with the exclusion filter.                                     |

The summary report aggregates these classifications by annotation category.

| Column        | Description                                               |
| ------------- | --------------------------------------------------------- |
| `category`    | Annotation category.                                      |
| `total`       | Total number of annotation intervals.                     |
| `exact`       | Number of exact interval matches.                         |
| `covered`     | Number of fully covered intervals without an exact match. |
| `partial`     | Number of partially covered intervals.                    |
| `not_covered` | Number of uncovered intervals.                            |

Partial coverage does not necessarily indicate an incorrectly generated filter.
The original filter and external annotations may use different coordinate conventions or region definitions.

See [Exclusion filters](04_filter.md) for the scientific
investigation of these differences.

## Ploidy analysis

Canvas uses sex-specific ploidy VCF files to describe regions where the expected copy number differs from the default diploid state.

The pipeline generates male and female ploidy VCFs for each reference and compares them against the corresponding nf-core GRCh38 templates supplied with the repository.

### Ploidy generation

<details markdown="1">
<summary>Output files</summary>

- `ploidy/<reference_id>/generated/`
  - `ploidy_male.vcf`: male reference ploidy file.
  - `ploidy_female.vcf`: female reference ploidy file.

</details>

Ploidy intervals are generated using the reference FASTA index and pseudoautosomal region (PAR) annotations.

The default GRCh38 files describe the following copy number assignments:

| Sex    | Region                        | Expected copy number |
| ------ | ----------------------------- | -------------------- |
| Male   | Chromosome X outside the PARs | 1                    |
| Male   | Chromosome Y                  | 1                    |
| Female | Chromosome Y                  | 0                    |

Regions not explicitly represented in the ploidy files retain the default expected copy number of 2.

The generated files preserve the historical VCF4.1 formatting and coordinate conventions of the nf-core reference templates, including records with `POS=0`.

This is intentional historical reproduction rather than a general-purpose conversion to modern VCF coordinate conventions.

### Ploidy comparison

<details markdown="1">
<summary>Output files</summary>

- `ploidy/comparison/`
  - `*.ploidy_comparison_mqc.json`: comparison summary for MultiQC.
  - `*.ploidy_comparison.txt`: human-readable comparison report.
  - `*.ploidy_differences.tsv`: individual ploidy differences.

</details>

The comparison is performed separately for male and female files within each reference comparison.

The reports examine:

- Original and generated record counts.
- Shared interval coordinates.
- Matching records.
- Records present in only one file.
- Copy number differences.
- Byte-level file identity.

The differences TSV contains:

| Column            | Description                                     |
| ----------------- | ----------------------------------------------- |
| `sex`             | Male or female ploidy file.                     |
| `contig`          | Contig identifier.                              |
| `start`           | Interval start coordinate.                      |
| `end`             | Interval end coordinate.                        |
| `original_cn`     | Expected copy number in the reference template. |
| `generated_cn`    | Expected copy number in the generated file.     |
| `difference_type` | Type of ploidy difference.                      |

Contig name normalisation is disabled by default.

The comparison does not merge intervals or implicitly expand unlisted regions with copy number 2. File identity and record-level agreement are reported separately.

See [Ploidy files](05_ploidy.md) for the original generation
and validation methodology.

## MultiQC

<details markdown="1">
<summary>Output files</summary>

- `multiqc/`
  - `multiqc_report.html`: standalone interactive HTML report.
  - `multiqc_data/`: parsed report data and supporting metadata.
  - `multiqc_plots/`: exported plots, when generated by MultiQC.

</details>

[MultiQC](https://multiqc.info/) aggregates the comparison summaries produced throughout the pipeline into a single interactive report.

The report includes sections for:

- FASTA index comparisons.
- Sequence dictionary comparisons.
- Contig sequence comparisons.
- GenomeSize.xml comparisons.
- K-mer mask comparisons.
- Exclusion filter comparisons.
- Exclusion filter annotations.
- Ploidy comparisons.
- Software versions and pipeline information.

The available sections depend on the analyses performed and the comparison reports produced during the run.

For example, the contig sequence comparison section may be absent when no shared contigs have mismatching dictionary MD5 checksums.

The individual `*_mqc.json` files published within the analysis directories provide the structured comparison data used by MultiQC.

The `multiqc_data/` directory contains the parsed data used to construct the report, including tabular comparison summaries.

The detailed k-mer inspection and uniqueness-checking reports are published separately under `kmer/inspection/` and `kmer/check/`.
These investigations are not currently aggregated into dedicated MultiQC sections.

## Pipeline information

<details markdown="1">
<summary>Output files</summary>

- `pipeline_info/`
  - `execution_report_<timestamp>.html`: Nextflow execution report.
  - `execution_timeline_<timestamp>.html`: task execution timeline.
  - `execution_trace_<timestamp>.txt`: task-level execution trace.
  - `pipeline_dag_<timestamp>.html`: workflow dependency graph.
  - `canvasvalidation_software_mqc_versions.yml`: collected software
    versions.
  - `params_<timestamp>.json`: parameters recorded for the run.

</details>

These files provide information about pipeline execution, configuration and software versions.

The execution report and timeline summarise task duration, resource utilisation and scheduling.

The execution trace provides task-level information, including process names, execution status and resource usage.

The workflow dependency graph describes the relationships between pipeline processes.

The parameter and software version files support reproducibility by recording the configuration and software associated with the execution.

For more information about Nextflow execution reports, see the [Nextflow reporting documentation](https://www.nextflow.io/docs/latest/reports.html).

## Interpreting comparison results

Comparison reports may contain expected scientific differences between reference genomes or between historical and modern Canvas resources.

The presence of reported differences does not necessarily indicate pipeline execution failure.

Similarly, a differences TSV containing only its header is a valid result when no differences of the reported type are found.

When interpreting the outputs, consider:

- The original and candidate resources being compared.
- The selected contig scope.
- Whether contig name or sequence normalisation was applied.
- The distinction between nucleotide identity and uniqueness
  annotation differences.
- The provenance of any precomputed resources.
- The distinction between complete comparison counts and
  selected diagnostic positions.

The standalone scientific investigations provide the context required to interpret these results.

See the [documentation index](README.md) for the historical experiments and reproduction instructions.
