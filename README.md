# Canvasvalidation

Independent generation and validation of reference-specific inputs for Canvas germline copy number variant (CNV) detection.

This project provides an nf-core-style Nextflow pipeline alongside the original Bash/Python implementation used for the scientific investigations and functional validation experiments.

## Background and objectives

[Canvas](https://github.com/Illumina/canvas) detects copy number variants (CNVs) from DNA sequencing data.
The [nf-core module](https://nf-co.re/modules/canvas_germline/) uses its `SmallPedigree-WGS` mode for germline CNV detection.

This project investigates how to regenerate the reference files distributed by Illumina, explain discrepancies and enable analysis using alternative or custom references.

## Nextflow pipeline

The Nextflow DSL2 pipeline automates the preparation, generation and validation of Canvas reference-specific inputs using an nf-core-style modular architecture.

The current implementation supports GRCh38 references from Illumina, iGenomes, NCBI and the 1000 Genomes Project.

The workflow comprises three main stages:

1. **Reference preparation:** download or reuse reference genomes original Illumina inputs and auxiliary genomic annotations. Generate FASTA indexes and sequence dictionaries.
2. **Reference comparison:** compare contig composition, sequence lengths, sequence checksums and nucleotide differences between references.
3. **Canvas input analysis:** generate, annotate and compare GenomeSize.xml files, k-mer uniqueness masks, exclusion filters and ploidy VCFs. Investigate individual k-mer disagreements through sequence extraction and uniqueness checks.

Comparison results are collected into structured reports and an interactive MultiQC report.

The pipeline currently focuses on reference-specific inputs.
Historical Canvas reproduction and GIAB functional validation remain available through the standalone Bash/Python implementation.

## Key findings

| Component                   | Result                                                                                                                                                                                                                                                                                                                                                                                     |
| --------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Reference genomes           | All 195 Illumina GRCh38 contigs match the three alternative GRCh38 references after sequence normalisation.                                                                                                                                                                                                                                                                                |
| GenomeSize.xml              | Exact compared attributes for the original Illumina references; sequence metadata and annotations reproduced for shared GRCh38 contigs across alternative references.                                                                                                                                                                                                                      |
| K-mer mask                  | Canvas 1.40 differs at 19,043,054 case annotations. Historical Canvas 1.11 with an 85M binary-level bookkeeping patch reproduces all 195 contigs with zero differences.                                                                                                                                                                                                                    |
| Exclusion filter            | Exact GRCh38 reproduction from GRC annotations; historical hg19/GRCh37 filters remain partially explained.                                                                                                                                                                                                                                                                                 |
| Ploidy                      | GRCh38 male/female files match the supplied nf-core templates byte-for-byte.                                                                                                                                                                                                                                                                                                               |
| HG002 functional validation | All twelve configurations completed at 10× and 30×. Historical reproduction yields identical VCF data records and intermediate outputs; matched modern Illumina and iGenomes configurations yield identical VCF data records. Crossed masks demonstrate reference-context-dependent coverage and CNV effects. See [validation results](docs/06_GIAB_validation.md#functional-experiments). |

## Technical investigations

The [investigations directory](docs/investigations/README.md) contains the main technical contributions of this project.

- **[Historical integer overflow in FlagUniqueKmers](docs/investigations/kmer_integer_overflow.md)** — investigation of a historical software defect through sequence analysis, binary inspection, controlled experiments and full-genome reproduction.
- [Reference-specific sequence differences](docs/investigations/reference_sequence_differences.md) — ambiguous bases, additional contigs, mitochondrial sequences and chromosome Y PAR masking.
- [Historical Illumina exclusion filters](docs/investigations/historical_exclusion_filters.md) — assembly annotations, coordinate conventions and exclusion strategies.

## Canvas input requirements

| Sample-specific input | Purpose                              |
| --------------------- | ------------------------------------ |
| BAM and BAI           | Aligned WGS reads and index          |
| Germline SNV VCF      | Allelic ratios at heterozygous sites |

| Reference-specific input | Purpose                             |
| ------------------------ | ----------------------------------- |
| `genome.fa`              | Alignment reference                 |
| `GenomeSize.xml`         | Contig metadata and classifications |
| `kmer.fa`                | 35-mer uniqueness annotations       |
| `filter13.bed`           | Excluded genomic regions            |
| Ploidy VCF               | Expected regional copy number       |

## Nextflow quick start

### Requirements

- Linux environment on x86-64 (linux/amd64).
- Nextflow >= 25.10.4.
- Docker.
- Sufficient storage and memory for the selected reference genomes
  and analyses.

The pipeline has been validated locally using the Docker profile.
The custom containers must be built locally before execution.

### Build the containers

From the repository root:

```bash
docker build --platform linux/amd64 \
    -f containers/create-genome-size/Dockerfile.nextflow \
    -t localhost:5000/create-genome-size-nextflow:5.2.10.49 \
    containers/create-genome-size

docker build --platform linux/amd64 \
    -f containers/canvas-1.40/Dockerfile.nextflow \
    -t localhost:5000/canvas-nextflow:1.40.0.1613 \
    containers/canvas-1.40
```

The container tags correspond to those used by the Nextflow modules.
A running local container registry is not required when the images are already available in the local Docker image store.

The historical Canvas 1.11 container is required for the legacy KMERCREATELEGACY module modes but is not used by the main workflow.
See the [container documentation](containers/) for build instructions, software provenance and redistribution limitations.

### Run the test dataset

```bash
nextflow run . -profile test,docker --outdir test_results
```

The test profile uses small reference fixtures included in the repository and reduced resource limits.
It is intended to validate pipeline execution, not to reproduce the full-genome scientific results.

### Run the full-genome analysis

To reuse previously downloaded references and precomputed k-mer masks:

```bash
nextflow run . -profile docker \
    --input assets/samplesheet.csv \
    --ref_dir references \
    --outdir nextflow_results \
    -resume
```

The supplied samplesheet describes the four GRCh38 references used in the original investigations and assumes that the referenced k-mer masks are already available locally.

Full-genome k-mer mask generation is computationally expensive.
The default memory request for KMERCREATE is 200 GB, increasing on retry.
Precomputed masks can be supplied to avoid regeneration.
The `local` profile provides resource limits for execution on memory-constrained local systems.

See the [usage documentation](docs/usage.md) for samplesheet requirements, reference directory layout, configuration and execution options, and the [output documentation](docs/output.md) for the generated files and comparison reports.

## Standalone reproduction

Run commands from the repository root on a Linux host with Conda, Docker and standard command-line utilities (including Git, wget, gzip, unzip and tar).
The shared environment defines Python, SAMtools, bcftools, SeqKit and AWS CLI dependencies.

```bash
conda env create -f env.yml
conda activate canvas-input-files
```

The Bash entry points activate the project environment automatically.
Activate it explicitly before running Python scripts directly.
Dedicated Docker images isolate the legacy Pisces and Canvas runtimes; the reproduction scripts build these images when missing.
Docker must be running for the container-based experiments.

A general-purpose Dockerfile is also provided for non-container-launching operations.
Build it using `docker build -t canvas-input-files:latest .`.
Run the full reproduction workflow on the host rather than inside this image.

### Reproduce the experiments

```bash
bash reproduce_project.sh
```

Full-genome downloads and mask generation require substantial disk space, memory and time.
To reuse downloaded references and avoid full-genome mask generation:

```bash
bash reproduce_project.sh --skip downloads --skip kmer-fullgenome
```

| Skip target            | Behaviour                                                              |
| ---------------------- | ---------------------------------------------------------------------- |
| `downloads`            | Skip reference, source and release downloads                           |
| `reference_comparison` | Skip reference comparisons and PAR masking                             |
| `genome_size`          | Skip XML generation, annotation and comparison                         |
| `kmer`                 | Skip the entire k-mer investigation                                    |
| `kmer-fullgenome`      | Skip full-genome mask generation only                                  |
| `kmer-creation`        | Skip synthetic and full-genome mask generation; analyse existing masks |
| `filter13`             | Skip filter generation and comparison                                  |
| `ploidy`               | Skip ploidy generation and comparison                                  |

Repeat `--skip` for multiple targets.
Both k-mer generation skip modes retain patch preparation and comparisons of available masks.
Missing masks are reported with absolute paths and existing reports are retained.

Generation scripts reuse nonempty outputs by default.
Use `--force` to regenerate them; skip options take precedence.
Comparisons are rerun, and patch preparation and the synthetic timeout experiment run whenever their respective sections are enabled.
Use `--help` to see the supported arguments of individual scripts.

The historical full-genome workflow uses the Canvas 1.11 binary with an 85-million-entry dictionary limit and corrected multipass bookkeeping, preserving the original duplicate-handling behaviour.

### Reports

Comparison reports are saved under `results/`.
Comparison exit status 1 indicates differences, not an execution error; handled errors use status 2.
Raw historical execution logs (`run.log`) are local, while `run_sanitized.log` and `overflow_summary.txt` omit timestamps.
The timeout summary still contains execution-dependent pass counts.

### GIAB functional validation

GIAB validation is performed separately from the reference reproduction workflow.
Run the standalone script from the repository root after preparing the reference inputs:

```bash
bash bin/GIAB_validation/reproduce_GIAB_validation.sh --fastqs /path/to/fastqs
```

This mode checks available disk space, downloads the original FASTQs, calculates statistics and downsamples the reads.
Allow approximately 310 GiB of free space for a fresh preparation on a single filesystem; actual requirements depend on existing files and compression.
Preprocessing and alignment remain external steps.

Once the eight marked BAMs are available, run:

```bash
bash bin/GIAB_validation/reproduce_GIAB_validation.sh
```

This mode prepares variant and benchmark inputs, checks compatibility, calculates alignment statistics, runs or reuses the Canvas baseline and generates comparison and evaluation reports.
See [GIAB functional validation](docs/06_GIAB_validation.md) for prerequisites, storage checks and individual commands.
All twelve configurations have completed at both depths, including historical reproduction, corrections, alternative references and crossed mask/alignment experiments.
Run `bash bin/GIAB_validation/compare_canvas_experiments.sh` to regenerate the reports from completed outputs.
A fresh end-to-end FASTQ preparation with the new storage checks has not yet been validated.
Canvas reports are grouped by scientific comparison, sequencing depth and benchmark under [`results/GIAB_validation/canvas/`](results/GIAB_validation/canvas/).

## Regression validation

The Nextflow outputs were compared against the results of the original Bash/Python implementation.

| Component             | Regression result                                               |
| --------------------- | --------------------------------------------------------------- |
| FASTA indexes         | Byte-identical across all four references                       |
| Sequence dictionaries | Identical sequence names, lengths and MD5 checksums             |
| GenomeSize.xml        | Byte-identical generated and annotated files                    |
| K-mer comparisons     | Equivalent disagreement counts on shared primary contigs        |
| K-mer diagnostics     | Historical targeted investigation reproduced and extended       |
| Exclusion filter      | Byte-identical generated BED                                    |
| Filter annotation     | Equivalent classifications for all 712 intervals                |
| Ploidy VCFs           | Byte-identical male and female files across all four references |

The regression comparison supports preservation of the historical scientific findings within the implemented pipeline scope.

The full-genome Nextflow execution reused precomputed k-mer masks.
Consequently, this comparison validates the analysis of those masks rather than independently repeating full-genome mask generation.

Historical GIAB functional validation was not repeated through Nextflow.

## Documentation

### Nextflow pipeline

| Topic                   | Documentation                          |
| ----------------------- | -------------------------------------- |
| Usage and configuration | [Usage](docs/usage.md)                 |
| Published outputs       | [Output](docs/output.md)               |
| Workflow architecture   | [Workflow](docs/usage/workflow.md)     |
| Regression validation   | [Regression](docs/usage/regression.md) |

### Scientific investigations and standalone reproduction

| Component                             | Documentation                                                 |
| ------------------------------------- | ------------------------------------------------------------- |
| Reference downloads and compatibility | [01 — Reference genomes](docs/01_reference_genomes.md)        |
| XML generation and annotation         | [02 — GenomeSize](docs/02_genome_size.md)                     |
| Uniqueness masks                      | [03 — K-mer masks](docs/03_kmer.md)                           |
| Exclusion intervals                   | [04 — Filters](docs/04_filter.md)                             |
| Ploidy templates                      | [05 — Ploidy](docs/05_ploidy.md)                              |
| GIAB functional validation            | [06 — GIAB functional validation](docs/06_GIAB_validation.md) |

## Repository structure

```text
assets/          Pipeline input schemas, samplesheets and reporting configuration
bin/             Standalone generation, comparison and experimental patch utilities
conf/            Nextflow execution and module configuration
containers/      Standalone and Nextflow software environments
docs/            Pipeline documentation and scientific investigations
modules/         Nextflow process definitions
subworkflows/    Modular Nextflow workflow components
workflows/       Main Nextflow workflow
tests/           Pipeline tests and synthetic reference fixtures
releases/        Historical executables for inspection (local)
references/      Downloaded and prepared input references (local)
GIAB/            Sample data, benchmark inputs and Canvas outputs (local)
results/         Historical generated files and comparison reports
patches/         Patched executables (local, experimental)
```

## Current status and limitations

The Nextflow implementation currently supports GRCh38 reference preparation, comparison and reference-specific Canvas input analysis.

The main workflow uses Canvas 1.40 for k-mer mask generation.
Historical Canvas 1.11 and patched generation modes are implemented and tested at module level but are not invoked by the main workflow.

Local Docker execution is supported.
Alternative container runtimes and Conda execution have not been validated for the complete pipeline.
Custom container redistribution remains restricted pending clarification of upstream dependencies.

Hybrid mask generation, Canvas CNV calling and GIAB functional validation are outside the current Nextflow implementation.

The historical k-mer mask has been reproduced exactly using the Mono.Cecil binary-level patch, which preserves the original integer overflow behaviour during duplicate handling.

Extended references require their own uniqueness masks.

Historical GRCh37 exclusion filter reconstruction and GRCh37 ploidy generation remain incomplete.

Historical regenerated inputs reproduce the baseline VCF data records and intermediate outputs at both depths.
Alternative-reference and crossed mask/alignment experiments are complete.
The 1000 Genomes alignment combined with Illumina primary uniqueness annotations exhibits increased coverage dispersion and fragmentation; the precise read-level mechanism remains unverified.
An upstream partition visualization defect was identified and worked around by comparing `HG002.partitioned` directly; patching Canvas remains future work.
The GIAB evaluation is restricted to eligible autosomal deletions and does not establish duplication accuracy or precision.
The external read preprocessing and alignment workflow is not yet fully documented in this repository.

## References

- [Illumina Canvas](https://github.com/Illumina/canvas)
- [Public Canvas reference files](https://canvas-cnv-public.s3.amazonaws.com/)
- [nf-core canvas_germline](https://nf-co.re/modules/canvas_germline/)
