# Canvasvalidation: Usage

## Introduction

Canvasvalidation is an independent nf-core-style Nextflow pipeline for the generation, comparison and validation of reference-specific inputs for Canvas germline copy number variant (CNV) detection.

The pipeline currently supports GRCh38 and performs:

- Reference genome preparation and comparison.
- GenomeSize.xml generation, annotation and comparison.
- K-mer uniqueness mask generation, comparison and investigation.
- Exclusion filter generation, comparison and annotation.
- Ploidy VCF generation and comparison.

The pipeline does not perform read alignment, Canvas CNV calling or GIAB functional validation.
These analyses are available through the original standalone Bash/Python implementation described in the [scientific documentation](README.md).

## Requirements

The pipeline has been validated locally using:

- A Linux environment on x86-64 (linux/amd64).
- Nextflow >= 25.10.4.
- Docker.
- Sufficient storage and memory for the selected analyses.

An internet connection is required to download software containers and reference resources that are not already available locally.

### Software containers

Modern k-mer mask generation uses the publicly available nf-core Canvas container (`quay.io/nf-core/canvas:1.40.0`), which provides Canvas version 1.40.0.1613.
Nextflow retrieves this container automatically when required.

The custom CreateGenomeSizeFile container must be built locally before running the pipeline.

From the repository root:

```bash
docker build --platform linux/amd64 \
    -f containers/create-genome-size/Dockerfile.nextflow \
    -t localhost:5000/create-genome-size-nextflow:5.2.10.49 \
    containers/create-genome-size
```

The historical Canvas 1.11 container is required when testing the legacy and legacy_patched modes of the KMERCREATELEGACY module:

```bash
docker build --platform linux/amd64 \
    -f containers/canvas-1.11/Dockerfile.nextflow \
    -t localhost:5000/canvas-nextflow:1.11.0 \
    containers/canvas-1.11
```

This container is not required by the main pipeline workflow.

The custom image tags correspond to those specified in the Nextflow modules.
A running registry at localhost:5000 is not required when the images are already available in the local Docker image store.

For software provenance, build instructions, modifications and redistribution limitations, see the individual container documentation:

- [CreateGenomeSizeFile](../containers/create-genome-size/README.md)
- [Canvas 1.11](../containers/canvas-1.11/README.md)

The [historical Canvas 1.40 container](../containers/canvas-1.40/README.md) is retained for the original standalone analyses but is no longer required by the Nextflow pipeline.

## Samplesheet input

The pipeline requires a CSV samplesheet describing the reference genomes to analyse.
Unlike sequencing analysis pipelines, each row represents a reference genome rather than a biological sample.

Provide the samplesheet using `--input`.

### Samplesheet format

A samplesheet for the four GRCh38 references investigated in this project is shown below:

```csv
reference_id,assembly,role,source
illumina_GRCh38,GRCh38,original,illumina
igenomes_hg38,GRCh38,candidate,igenomes
ncbi_GRCh38,GRCh38,candidate,ncbi
1000genomes_GRCh38,GRCh38,candidate,1000genomes
```

| Column          | Required | Description                                                                                 |
| --------------- | -------- | ------------------------------------------------------------------------------------------- |
| `reference_id`  | Yes      | Unique identifier for the reference. May contain letters, numbers, underscores and hyphens. |
| `assembly`      | Yes      | Reference assembly. Currently restricted to `GRCh38`.                                       |
| `role`          | Yes      | Reference role: `original` or `candidate`.                                                  |
| `source`        | Yes      | Reference source: `illumina`, `igenomes`, `ncbi` or `1000genomes`.                          |
| `kmer_original` | No       | Path to an existing original Canvas k-mer mask. Used for the original reference.            |
| `kmer_1_40`     | No       | Path to an existing k-mer mask generated using Canvas 1.40.                                 |

The samplesheet must contain:

- Unique reference identifiers.
- Exactly one original reference.
- At least one candidate reference.
- An original reference with `source` set to `illumina`.

The samplesheet format is defined in [`assets/schema_input.json`](../assets/schema_input.json).

### Reference sources

The supported reference sources are configured in
[`conf/references.config`](../conf/references.config).

| Source        | Reference                                             | Download method |
| ------------- | ----------------------------------------------------- | --------------- |
| `illumina`    | Original Canvas GRCh38 reference                      | AWS S3 sync     |
| `igenomes`    | iGenomes UCSC hg38 reference                          | AWS S3 copy     |
| `ncbi`        | NCBI GRCh38 analysis set                              | HTTPS           |
| `1000genomes` | GRCh38 full analysis set with decoy and HLA sequences | AWS S3 copy     |

The original Illumina reference provides the original Canvas inputs against which generated resources are compared.

See [Reference genomes](01_reference_genomes.md) for the scientific background and differences between these references.

### Precomputed k-mer masks

K-mer uniqueness mask generation for complete human reference genomes is computationally expensive.

Existing masks can be supplied through the optional `kmer_original` and `kmer_1_40` columns.

For example:

```csv
reference_id,assembly,role,source,kmer_original,kmer_1_40
illumina_GRCh38,GRCh38,original,illumina,references/illumina_GRCh38/kmer.fa,results/kmer_creation/1.40/illumina_GRCh38/kmer.fa
igenomes_hg38,GRCh38,candidate,igenomes,,results/kmer_creation/1.40/igenomes_hg38/kmer.fa
```

The `kmer_original` column overrides the original mask obtained from the Illumina reference resources.

The `kmer_1_40` column allows the pipeline to reuse a previously generated mask instead of executing KMERCREATE for that reference.

If `kmer_1_40` is not provided, the pipeline generates a mask using Canvas 1.40.

Precomputed and newly generated masks are processed together by the same comparison, inspection and uniqueness-checking modules.

Precomputed masks are labelled as modern masks by the workflow.
Their generation software, version and provenance are not independently verified by the pipeline.
Users must ensure that the supplied masks correspond to the correct reference genomes and software version.

Relative paths in the examples assume that the pipeline is launched from the repository root.

The supplied [`assets/samplesheet.csv`](../assets/samplesheet.csv) is the reproduction samplesheet used for the full-genome regression analysis.
It contains paths to existing local masks and therefore cannot be used directly on a clean checkout without preparing those files.

## Reference resources

The pipeline supports two approaches to obtaining reference resources:

- Automatic downloading from the configured sources.
- Reuse of previously downloaded local resources.

### Automatic downloading

When `--ref_dir` is not provided, the pipeline downloads the selected reference genomes and the required original Canvas inputs.

The pipeline also downloads:

- GRC GRCh38 modelled regions.
- UCSC hg38 gap annotations.
- UCSC hg38 centromere annotations.

PAR annotations and reference ploidy VCFs are supplied with the repository under [`bin/data/`](../bin/data/).

Download locations are defined in [`conf/references.config`](../conf/references.config).

To perform a full-genome analysis without precomputed masks, create a samplesheet containing only the four required columns.

### Existing reference resources

Previously downloaded reference resources can be reused by providing `--ref_dir`.

When this parameter is supplied, the reference and auxiliary resource download processes are skipped.

The directory must follow the structure below.
Reference directory names must match the corresponding `reference_id` values in the samplesheet.

```text
references/
├── illumina_GRCh38/
│   ├── Sequence/
│   │   └── WholeGenomeFasta/
│   │       ├── genome.fa
│   │       └── GenomeSize.xml
│   ├── kmer.fa
│   └── filter13.bed
├── igenomes_hg38/
│   └── Sequence/
│       └── WholeGenomeFasta/
│           └── genome.fa
├── ncbi_GRCh38/
│   └── Sequence/
│       └── WholeGenomeFasta/
│           └── genome.fa
├── 1000genomes_GRCh38/
│   └── Sequence/
│       └── WholeGenomeFasta/
│           └── genome.fa
├── GRC_GRCh38/
│   ├── Modeled_regions_for_GRCh38.tsv
│   └── PAR_GRCh38.tsv
├── UCSC_hg38/
│   ├── gap.txt
│   └── centromeres.txt
└── nf-core_ploidy/
    ├── male.vcf
    └── female.vcf
```

Only reference genomes included in the samplesheet are required.

The original reference must contain GenomeSize.xml, kmer.fa and filter13.bed.
If `kmer_original` is provided in the samplesheet, the local kmer.fa file is not required at the default location.

Candidate references require only their genome FASTA files.

The following local auxiliary files are optional:

| File                        | Repository fallback                  |
| --------------------------- | ------------------------------------ |
| `GRC_GRCh38/PAR_GRCh38.tsv` | `bin/data/PAR_GRCh38.tsv`            |
| `nf-core_ploidy/male.vcf`   | `bin/data/nf-core_ploidy/male.vcf`   |
| `nf-core_ploidy/female.vcf` | `bin/data/nf-core_ploidy/female.vcf` |

FASTA indexes and sequence dictionaries are generated by the pipeline regardless of whether the reference genomes are downloaded or reused.

## Running the pipeline

Run the following commands from the repository root.

### Test dataset

To run the pipeline using the bundled synthetic reference fixtures:

```bash
nextflow run . \
    -profile test,docker \
    --outdir test_results
```

The test profile provides the input samplesheet and reference directory
automatically:

- `tests/fixtures/samplesheet.csv`
- `tests/fixtures/ref_dir/`

The test profile limits process resource requests to 4 CPUs, 15 GB of memory and one hour of execution time per task.

The k-mer uniqueness-checking module uses a k-mer length of 4 for the synthetic test dataset instead of the full-genome default of 35.

The test dataset is intended to validate pipeline execution and module integration, not to reproduce the full-genome scientific findings.

### Full-genome analysis with automatic downloading

Create a samplesheet without precomputed mask paths, as described in the [samplesheet format](#samplesheet-format) section.

```bash
nextflow run . \
    -profile docker \
    --input references.csv \
    --outdir nextflow_results
```

The pipeline downloads the required resources and generates modern k-mer masks for the selected references.

Full-genome mask generation requires substantial computational resources.
See [Computational requirements](#computational-requirements) before launching this analysis.

### Full-genome analysis with existing resources

To reproduce the reference-resource analysis using the locally prepared references and precomputed masks:

```bash
nextflow run . \
    -profile docker \
    --input assets/samplesheet.csv \
    --ref_dir references \
    --outdir nextflow_results \
    -resume
```

This is the execution approach used for the full-genome regression validation against the standalone implementation.

### Resuming an analysis

Nextflow can reuse previously completed tasks when an analysis is resumed using `-resume`.

```bash
nextflow run . \
    -profile docker \
    --input assets/samplesheet.csv \
    --ref_dir references \
    --outdir nextflow_results \
    -resume
```

Keep the Nextflow working directory and execution cache if the analysis needs to be resumed.

The published output directory alone is not sufficient to resume previously completed tasks.

## Pipeline configuration

### Profiles

The following profiles are relevant to the current implementation:

| Profile     | Description                                                                      |
| ----------- | -------------------------------------------------------------------------------- |
| `docker`    | Run processes in Docker containers. Validated for the complete pipeline.         |
| `test`      | Use bundled synthetic reference fixtures and reduced resource limits.            |
| `test_full` | Use the full-genome reproduction samplesheet with automatic reference downloads. |

The `test_full` profile requires the precomputed mask files referenced by `assets/samplesheet.csv`.
It is not a self-contained test for a clean checkout.

The standard nf-core template also provides profiles for alternative software environments and container runtimes, including Conda, Singularity, Apptainer and Podman.

These profiles have not been validated for complete pipeline execution.
The custom historical software modules currently rely on locally built Docker images.

Use the Docker profile for the validated execution environment.

### Computational requirements

Computational requirements depend on the reference genomes and whether existing k-mer masks are supplied.

Full-genome analyses require storage for:

- Reference genome FASTA files.
- FASTA indexes and sequence dictionaries.
- Original and generated k-mer masks.
- Nextflow intermediate files.
- Published resources and comparison reports.

KMERCREATE uses the `process_high_memory` label, which requests 200 GB of memory on the first attempt under the default configuration.

For retryable failures, the memory request increases with the task attempt number.
The default configuration permits one retry.

These values are configured resource requests, rather than measured peak memory consumption for every reference.

Supplying precomputed masks avoids the high-memory mask generation step, while retaining the downstream comparisons and investigations.

See [`conf/base.config`](../conf/base.config) for resource requirements and retry behaviour.

### Custom configuration

Additional Nextflow configuration can be supplied using `-c`.

```bash
nextflow run . \
    -profile docker \
    -c custom.config \
    --input references.csv \
    --outdir nextflow_results
```

Custom configuration can be used to adjust computational resources, execution environments and process-specific settings.

The default scientific comparison settings should be preserved when reproducing the results described in the project documentation.

Changes to comparison scope, coordinate conventions or k-mer length may affect the resulting scientific conclusions.

## Pipeline parameters

The main pipeline parameters are:

| Parameter                       | Description                                                                   |
| ------------------------------- | ----------------------------------------------------------------------------- |
| `--input`                       | Reference samplesheet in CSV format.                                          |
| `--outdir`                      | Directory in which results are published.                                     |
| `--ref_dir`                     | Directory containing previously downloaded reference and auxiliary resources. |
| `--multiqc_title`               | Custom title for the MultiQC report.                                          |
| `--email`                       | Email address for the pipeline completion summary.                            |
| `--multiqc_methods_description` | Custom methods description for the MultiQC report.                            |

The `--input` and `--outdir` parameters are required unless provided by the selected configuration profile or a custom configuration.

Additional generic pipeline options are defined in [`nextflow_schema.json`](../nextflow_schema.json).

Pipeline help can be displayed using:

```bash
nextflow run . --help
```

Nextflow execution options, such as `-profile`, `-resume` and `-c`, use a single leading hyphen. Pipeline parameters use two leading hyphens.

## Results

The pipeline publishes generated reference-specific resources, comparison reports, diagnostic results and a MultiQC report.

See the [output documentation](output.md) for the directory structure and interpretation of individual results.

## Validation and limitations

The pipeline has been tested using module, subworkflow and full-pipeline tests with synthetic reference fixtures.

Full-genome regression validation was performed by comparing Nextflow outputs against the historical Bash/Python results.

The full-genome validation reused precomputed k-mer masks rather than independently repeating full-genome mask generation.

K-mer uniqueness investigations examine selected disagreement positions and do not exhaustively validate every disagreement.

Only GRCh38 is currently supported. Hybrid mask generation, Canvas CNV calling and GIAB functional validation are outside the current Nextflow implementation.

The original scientific investigations and standalone reproduction instructions remain available through the [project documentation](README.md).
