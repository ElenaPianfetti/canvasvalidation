# Canvasvalidation: Workflow architecture

## Overview

Canvasvalidation is implemented as a modular Nextflow DSL2 pipeline following the nf-core architecture and development conventions.

The pipeline separates reference preparation, reference genome comparison and Canvas input analysis into three local subworkflows.
Individual processes are implemented as reusable modules, while subworkflows define the relationships between processes and their data.

The main workflow coordinates these subworkflows and collects their comparison summaries into a MultiQC report.

```mermaid
flowchart TD
    LOCAL["Existing reference resources"]
    INPUT["Reference samplesheet"]
    REMOTE["Remote reference resources"]

    INPUT --> INIT["Pipeline initialisation"]

    LOCAL --> PREPARE["PREPARE_REFERENCES"]
    INIT --> PREPARE
    REMOTE --> PREPARE

    PREPARE --> COMPARE["COMPARE_REFERENCES"]
    PREPARE --> ANALYSE["ANALYSE_CANVAS_INPUTS"]

    COMPARE --> REF_RESULTS["Reference comparison reports"]
    COMPARE --> REPORT["MultiQC"]
    ANALYSE --> REPORT
    ANALYSE --> INPUT_RESULTS["Canvas resources and analysis reports"]

    REPORT --> COMPLETE["Pipeline completion"]
```

Reference comparison and Canvas input analysis both consume the resources produced by reference preparation.
Neither subworkflow depends on the results of the other, allowing independent tasks to execute concurrently when computational resources are available.

## Repository architecture

The Nextflow implementation is organised into the following components:

| Path                            | Responsibility                                                                         |
| ------------------------------- | -------------------------------------------------------------------------------------- |
| `main.nf`                       | Pipeline entry point, initialisation and completion.                                   |
| `workflows/canvasvalidation.nf` | Main analysis workflow and MultiQC integration.                                        |
| `subworkflows/local/`           | Project-specific subworkflows and pipeline utilities.                                  |
| `subworkflows/nf-core/`         | Imported nf-core utility subworkflows.                                                 |
| `modules/local/`                | Project-specific process definitions and associated tests.                             |
| `modules/nf-core/`              | Imported reusable nf-core modules.                                                     |
| `conf/`                         | Resource requirements, reference sources, execution profiles and module configuration. |
| `assets/`                       | Input schema, samplesheet and MultiQC configuration.                                   |
| `containers/`                   | Custom software environments and provenance documentation.                             |
| `tests/`                        | Pipeline-level tests and synthetic reference fixtures.                                 |
| `bin/`                          | Standalone Bash/Python scripts and auxiliary reference resources.                      |

The original standalone implementation remains available alongside the Nextflow pipeline.
The historical scientific investigations are documented separately from the workflow implementation.

## Pipeline initialisation

The pipeline entry point is defined in `main.nf`.

The `PIPELINE_INITIALISATION` subworkflow handles parameter validation, samplesheet parsing and initialisation tasks using the nf-core utility subworkflows and the nf-schema plugin.

Pipeline parameters are defined in [`nextflow_schema.json`](../../nextflow_schema.json).
The reference samplesheet structure is defined in [`assets/schema_input.json`](../../assets/schema_input.json).

Additional samplesheet validation enforces the relationships required by the scientific comparisons:

- Reference identifiers must be unique.
- Each assembly must have exactly one original reference.
- Each assembly must have at least one candidate reference.
- The original reference must use the Illumina source.

The current input schema restricts the supported assembly to GRCh38.

Each validated samplesheet record is represented by a metadata map containing the reference identifier, assembly, role, source and any supplied precomputed mask paths.

The samplesheet channel is passed to the main `CANVASVALIDATION` workflow.

## Reference preparation

The [`PREPARE_REFERENCES`](../../subworkflows/local/prepare_references/main.nf) subworkflow obtains the reference genomes, original Canvas inputs and auxiliary genomic annotations required by the downstream analyses.

Reference resources can either be downloaded from the configured sources or loaded from an existing reference directory.

```mermaid
flowchart TD
    INPUT["Validated reference samplesheet"] --> SOURCE{"Existing reference directory?"}

    SOURCE -->|Yes| LOCAL["Load local resources"]
    SOURCE -->|No| DOWNLOAD["Download resources"]

    DOWNLOAD --> S3SYNC["AWS_S3SYNC"]
    DOWNLOAD --> S3CP["AWS_S3CP"]
    DOWNLOAD --> WGET["WGET"]
    WGET --> GUNZIP["GUNZIP"]

    LOCAL --> FASTA["Reference FASTAs"]
    S3SYNC --> FASTA
    S3CP --> FASTA
    GUNZIP --> FASTA

    FASTA --> FAIDX["SAMTOOLS_FAIDX"]
    FASTA --> DICT["SAMTOOLS_DICT"]

    FASTA --> REFERENCES["Prepared references"]
    FAIDX --> REFERENCES
    DICT --> REFERENCES

    LOCAL --> ORIGINAL["Original Canvas inputs"]
    S3SYNC --> ORIGINAL

    LOCAL --> AUXILIARY["Auxiliary annotations"]
    WGET --> AUXILIARY
    GUNZIP --> AUXILIARY
    BUNDLED["Bundled PAR annotations and ploidy templates"] --> AUXILIARY
```

### Resource acquisition

Reference download locations and auxiliary resources are defined in [`conf/references.config`](../../conf/references.config).

The download strategy depends on the reference source.

| Reference source | Download modules |
| ---------------- | ---------------- |
| Illumina         | `AWS_S3SYNC`     |
| iGenomes         | `AWS_S3CP`       |
| NCBI             | `WGET`, `GUNZIP` |
| 1000 Genomes     | `AWS_S3CP`       |
| GRC annotations  | `WGET`           |
| UCSC annotations | `WGET`, `GUNZIP` |

Separate aliases of the AWS synchronisation module retrieve the Illumina reference genome and the original Canvas resources.

The original Canvas inputs comprise:

- GenomeSize.xml.
- K-mer uniqueness mask.
- Exclusion filter BED.

An explicitly supplied `kmer_original` samplesheet value overrides the default original k-mer mask.

The auxiliary resources comprise:

- GRC modelled regions.
- UCSC gap annotations.
- UCSC centromere annotations.
- Pseudoautosomal region (PAR) annotations.
- Male and female nf-core ploidy templates.

PAR annotations and ploidy templates are available within the repository under `bin/data/`.
When an existing reference directory is supplied, corresponding local files can be used instead.

### Reference indexing

FASTA indexes and sequence dictionaries are generated using the imported nf-core SAMtools modules.

| Module           | Responsibility                                                                     |
| ---------------- | ---------------------------------------------------------------------------------- |
| `SAMTOOLS_FAIDX` | Generate a FASTA index containing contig lengths and sequence access information.  |
| `SAMTOOLS_DICT`  | Generate a sequence dictionary containing contig names, lengths and MD5 checksums. |

Both modules operate on the prepared reference FASTA channel.

Their outputs are joined with the corresponding FASTA files to produce a complete reference tuple for each reference identifier.

### Output channels

The subworkflow emits three principal data channels.

```text
references:
    [meta, fasta, fai, dict]

original_inputs:
    [meta, xml, kmer, filter]

auxiliary:
    [assembly, grc, gap, centromeres, par, male_ploidy, female_ploidy]
```

The `references` channel contains one tuple per reference genome.

The `original_inputs` channel contains the original Illumina Canvas resources.

The `auxiliary` channel contains assembly-specific annotations and reference ploidy templates.

Software version information is emitted separately for collection by the main workflow.

## Reference genome comparison

The [`COMPARE_REFERENCES`](../../subworkflows/local/compare_references/main.nf) subworkflow assesses structural and sequence differences between the original Illumina reference and each candidate reference.

The original reference is selected using its metadata role and reused as the comparison baseline.

```mermaid
flowchart TD
    REFERENCES["Prepared references"] --> ORIGINAL["Original reference"]
    REFERENCES --> CANDIDATES["Candidate references"]

    ORIGINAL --> FAI["COMPAREFAI"]
    CANDIDATES --> FAI

    ORIGINAL --> DICT["COMPAREDICT"]
    CANDIDATES --> DICT

    DICT --> MISMATCH["Shared contigs with MD5 mismatches"]

    MISMATCH --> CHR["COMPARECHR"]
    ORIGINAL --> CHR
    CANDIDATES --> CHR

    FAI --> REPORTS["Comparison reports"]
    DICT --> REPORTS
    CHR --> REPORTS

    REPORTS --> MULTIQC["MultiQC summaries"]
```

### Structural comparison

`COMPAREFAI` compares FASTA indexes to determine contig composition, sequence lengths and the relative order of shared contigs.

The comparison identifies differences in reference composition without requiring direct examination of the complete FASTA sequences.

### Dictionary comparison

`COMPAREDICT` compares the sequence dictionaries of the original and candidate references.

Sequence MD5 checksums are used to identify shared contigs with differing nucleotide sequences.

The resulting differences report is used to select contigs requiring further investigation.

### Targeted sequence comparison

`COMPARECHR` is executed only for shared contigs reported as having mismatching MD5 checksums.

Each selected contig is associated with its original and candidate FASTA files and their indexes using the corresponding reference identifiers.

The module compares extracted sequences before and after nucleotide normalisation.

This targeted approach avoids repeating direct sequence comparisons for contigs that already have matching dictionary MD5 checksums.

The scientific background and historical findings are described in [Reference genomes](../01_reference_genomes.md).

## Canvas input analysis

The [`ANALYSE_CANVAS_INPUTS`](../../subworkflows/local/analyse_canvas_inputs/main.nf) subworkflow generates and validates the reference-specific resources required by Canvas.

It consumes all three principal output channels from `PREPARE_REFERENCES`.

The analysis is divided into four independent branches:

- GenomeSize.xml analysis.
- K-mer mask analysis.
- Exclusion filter analysis.
- Ploidy analysis.

```mermaid
flowchart TD
    REFERENCES["Prepared references"]
    ORIGINAL["Original Canvas inputs"]
    AUXILIARY["Assembly-specific annotations"]

    REFERENCES --> XML["GenomeSize.xml analysis"]
    ORIGINAL --> XML

    REFERENCES --> KMER["K-mer mask analysis"]
    ORIGINAL --> KMER

    ORIGINAL --> FILTER["Exclusion filter analysis"]
    AUXILIARY --> FILTER

    REFERENCES --> PLOIDY["Ploidy analysis"]
    AUXILIARY --> PLOIDY

    XML --> REPORTS["Generated resources and comparison reports"]
    KMER --> REPORTS
    FILTER --> REPORTS
    PLOIDY --> REPORTS
```

### GenomeSize.xml analysis

The GenomeSize.xml analysis generates reference-specific XML files and reproduces the annotations found in the original Illumina resource.

```mermaid
flowchart TD
    FASTA["Reference FASTA"] --> CREATE["GENOMESIZECREATE"]
    CREATE --> ANNOTATE["GENOMESIZEANNOTATE"]

    ORIGINAL["Original GenomeSize.xml"] --> ANNOTATE
    ORIGINAL --> COMPARE["GENOMESIZECOMPARE"]

    ANNOTATE --> COMPARE

    CREATE --> GENERATED["Generated XML"]
    ANNOTATE --> ANNOTATED["Annotated XML"]
    COMPARE --> REPORT["Comparison reports"]
```

| Module               | Responsibility                                                |
| -------------------- | ------------------------------------------------------------- |
| `GENOMESIZECREATE`   | Generate GenomeSize.xml using Illumina CreateGenomeSizeFile.  |
| `GENOMESIZEANNOTATE` | Reproduce contig annotations using the original Illumina XML. |
| `GENOMESIZECOMPARE`  | Compare the annotated XML against the original resource.      |

All reference genomes, including the original Illumina reference, are processed through this analysis.

The original GenomeSize.xml is reused as the annotation source and comparison baseline for every reference.

See [GenomeSize.xml](../02_genome_size.md) for the scientific methodology.

### K-mer mask analysis

The k-mer analysis compares modern Canvas uniqueness masks against the original Illumina mask and investigates selected disagreements.

The workflow supports both newly generated and precomputed masks.

```mermaid
flowchart TD
    REFERENCES["Prepared references"] --> EXISTING{"Precomputed modern mask?"}

    EXISTING -->|Yes| REUSE["Load existing mask"]
    EXISTING -->|No| CREATE["KMERCREATE"]

    CREATE --> MASKS["Modern masks"]
    REUSE --> MASKS

    ORIGINAL["Original Illumina mask"] --> COMPARE["KMERCOMPARE"]
    MASKS --> COMPARE

    COMPARE --> COUNTS["Comparison summaries and per-contig statistics"]
    COMPARE --> DIFF["Selected disagreement positions"]

    DIFF --> INSPECT["KMERINSPECT"]
    MASKS --> INSPECT
    ORIGINAL --> INSPECT

    DIFF --> CHECK["KMERCHECK"]
    REFERENCES --> CHECK

    INSPECT --> INSPECTION["Mask inspection reports"]
    CHECK --> UNIQUENESS["K-mer occurrence and uniqueness reports"]
```

| Module        | Responsibility                                                                                                           |
| ------------- | ------------------------------------------------------------------------------------------------------------------------ |
| `KMERCREATE`  | Generate k-mer uniqueness masks using the selected Canvas version and generation mode.                                   |
| `KMERCOMPARE` | Compare nucleotide identity and uniqueness annotations between masks.                                                    |
| `KMERINSPECT` | Extract and verify nucleotide annotations at selected disagreement positions.                                            |
| `KMERCHECK`   | Investigate selected uniqueness disagreements by counting exact k-mer occurrences in the corresponding reference genome. |

The workflow separates references with a supplied `kmer_1_40` value from those requiring mask generation.

References without precomputed masks are processed using KMERCREATE in `modern` mode.

Precomputed masks are assigned the same mode label and combined with the newly generated masks into a common channel.

```text
[meta, mode, kmer]
```

The main workflow does not independently verify the software version or provenance of supplied precomputed masks.

Each mask is compared directly against the original Illumina mask, including the modern mask associated with the Illumina reference itself.

By default, KMERCOMPARE calculates disagreement counts across the primary contigs and reports a limited number of individual disagreement positions per contig.

The differences reports are associated with their corresponding generated masks using a composite key consisting of the reference identifier and generation mode.

KMERINSPECT receives the original mask, generated mask and selected disagreement positions.

KMERCHECK receives the corresponding reference FASTA and selected disagreement positions.
It counts exact occurrences of the extracted k-mers and their reverse complements across the reference genome.

The two diagnostic modules consume the comparison results independently.
KMERCHECK does not depend on the output of KMERINSPECT.

The KMERCREATE module also implements `legacy` and `legacy_patched` modes for Canvas 1.11.
These modes support historical reproduction and module-level testing but are not invoked by the current main workflow.

See [K-mer uniqueness masks](../03_kmer.md) and the associated [investigations](../investigations/) for the scientific background.

### Exclusion filter analysis

The exclusion filter analysis reconstructs the original Canvas filter using GRC modelled-region annotations and assesses its overlap with UCSC annotation datasets.

```mermaid
flowchart TD
    GRC["GRC modelled regions"] --> CREATE["FILTERCREATE"]
    CREATE --> GENERATED["Generated exclusion filter"]

    GENERATED --> COMPARE["FILTERCOMPARE"]
    ORIGINAL["Original Illumina filter"] --> COMPARE

    ORIGINAL --> ANNOTATE["FILTERANNOTATE"]
    GAP["UCSC gap annotations"] --> ANNOTATE
    CEN["UCSC centromere annotations"] --> ANNOTATE

    COMPARE --> COMPARISON["Filter comparison reports"]
    ANNOTATE --> COVERAGE["Annotation and coverage reports"]
```

| Module           | Responsibility                                                              |
| ---------------- | --------------------------------------------------------------------------- |
| `FILTERCREATE`   | Reconstruct the Canvas exclusion filter using GRC annotations.              |
| `FILTERCOMPARE`  | Compare the reconstructed filter against the original Illumina filter.      |
| `FILTERANNOTATE` | Assess the coverage of external genomic annotations by the original filter. |

The original filter and its corresponding auxiliary annotations are associated using the assembly identifier.

The exclusion filter is generated once per assembly rather than once per reference genome.

By default, FILTERCREATE selects GRC modelled centromere regions and preserves the historical coordinate convention required to reproduce the original Canvas filter.

FILTERANNOTATE runs separately for the UCSC gap and centromere datasets.

The original Illumina filter is used for both annotation comparisons, independently of the reconstructed filter.

See [Exclusion filters](../04_filter.md) for the historical reconstruction and interpretation of annotation coverage.

### Ploidy analysis

The ploidy analysis generates male and female ploidy VCF files for every reference genome.

```mermaid
flowchart TD
    FAI["Reference FASTA index"] --> CREATE["PLOIDYCREATE"]
    PAR["Assembly-specific PAR annotations"] --> CREATE

    CREATE --> MALE["Male ploidy VCF"]
    CREATE --> FEMALE["Female ploidy VCF"]

    MALE --> COMPARE["PLOIDYCOMPARE"]
    FEMALE --> COMPARE

    TEMPLATES["Male and female nf-core ploidy templates"] --> COMPARE

    COMPARE --> REPORT["Ploidy comparison reports"]
```

| Module          | Responsibility                                                                        |
| --------------- | ------------------------------------------------------------------------------------- |
| `PLOIDYCREATE`  | Generate sex-specific ploidy VCFs using reference contig lengths and PAR coordinates. |
| `PLOIDYCOMPARE` | Compare generated ploidy VCFs against the corresponding reference templates.          |

Reference FASTA indexes are associated with their assembly-specific PAR annotations using the assembly identifier.

The generated male and female VCFs are compared against the nf-core templates supplied with the repository or provided in the local reference directory.

These templates are separate from the original Illumina Canvas resources.

The generation process preserves the historical ploidy intervals, copy number assignments, VCF formatting and coordinate conventions.

See [Ploidy files](../05_ploidy.md) for the scientific methodology.

## Channel design

Nextflow channels carry data and metadata between the workflow components.

The pipeline uses reference identifiers to associate reference-specific resources and assembly identifiers to associate assembly-specific annotations.

Metadata is retained alongside files throughout the analysis to preserve their identity and provenance within the workflow.

### Principal channel contracts

| Channel                | Tuple structure                                                      |
| ---------------------- | -------------------------------------------------------------------- |
| Samplesheet            | `meta`                                                               |
| Reference FASTA        | `[meta, fasta]`                                                      |
| Prepared reference     | `[meta, fasta, fai, dict]`                                           |
| Original Canvas inputs | `[meta, xml, kmer, filter]`                                          |
| Auxiliary resources    | `[assembly, grc, gap, centromeres, par, male_ploidy, female_ploidy]` |
| GenomeSize.xml         | `[meta, xml]`                                                        |
| K-mer mask             | `[meta, mode, kmer]`                                                 |
| K-mer differences      | `[meta, meta2, mode, differences]`                                   |
| Exclusion filter       | `[meta, filter]`                                                     |
| Ploidy files           | `[meta, male, female]`                                               |

For comparisons involving two references or resources, `meta` describes the original resource and `meta2` describes the candidate or generated resource.

The metadata assigned to generated assembly-specific resources identifies the resource and its associated assembly.

### Resource associations

Different association keys are used according to the type of resource.

| Key                                      | Purpose                                                                       |
| ---------------------------------------- | ----------------------------------------------------------------------------- |
| Reference metadata                       | Associate reference FASTAs with their generated indexes and dictionaries.     |
| Reference identifier                     | Associate comparison results with the corresponding reference files.          |
| Reference identifier and generation mode | Associate k-mer differences with the correct generated mask.                  |
| Assembly identifier                      | Associate references and original filters with assembly-specific annotations. |

The workflow uses keyed channel operations rather than relying on the order in which tasks complete.

Selected joins explicitly reject duplicate or unmatched records where a one-to-one association is required.

This is particularly important for k-mer masks and assembly-specific filter annotations.

### Current assembly restriction

Although assembly identifiers are retained throughout the workflow, the current implementation supports only GRCh38.

Several analyses select a single original resource or template set and reuse it across candidate comparisons.

Supporting multiple assemblies in the same execution would therefore require additional workflow changes and validation.
Changing the input schema alone would not be sufficient.

## Software environments and configuration

The pipeline combines imported nf-core modules with locally developed modules.

Imported modules provide general-purpose functionality such as file downloads, decompression, SAMtools indexing and MultiQC reporting.

Local modules implement the Canvas-specific generation and comparison processes.

Modern k-mer mask generation uses the publicly available nf-core Canvas container.
Custom Docker containers provide the remaining historical Illumina software required by the generation modules.

| Module             | Software                       | Container                       |
| ------------------ | ------------------------------ | ------------------------------- |
| `GENOMESIZECREATE` | CreateGenomeSizeFile 5.2.10.49 | Custom                          |
| `KMERCREATE`       | Canvas 1.40.0.1613             | `quay.io/nf-core/canvas:1.40.0` |
| `KMERCREATELEGACY` | Canvas 1.11.0                  | Custom                          |

The original standalone software environments are retained separately from the Nextflow-specific containers.

Resource allocation and retry behaviour are defined in [`conf/base.config`](../../conf/base.config).

Module-specific configuration, arguments and publication paths are defined in [`conf/modules.config`](../../conf/modules.config).

These configuration files separate workflow orchestration from computational resource requests and output organisation.

Local Docker execution is the validated environment for the complete pipeline.

See the [usage documentation](../usage.md) for container build instructions, supported profiles and computational requirements.

## Reporting and traceability

The main `CANVASVALIDATION` workflow collects the comparison summaries and software version information emitted by the analysis subworkflows.

```mermaid
flowchart TD
    PREPARE["PREPARE_REFERENCES"] --> VERSIONS["Software versions"]
    COMPARE["COMPARE_REFERENCES"] --> VERSIONS
    ANALYSE["ANALYSE_CANVAS_INPUTS"] --> VERSIONS

    COMPARE --> SUMMARIES["Comparison summaries"]
    ANALYSE --> SUMMARIES

    TOPIC["Software version topic"] --> VERSIONS
    VERSIONS --> YAML["Collected software versions"]

    YAML --> MULTIQC["MULTIQC"]
    SUMMARIES --> MULTIQC
    PARAMS["Pipeline parameter summary"] --> MULTIQC
    METHODS["Methods description"] --> MULTIQC
    CONFIG["MultiQC configuration"] --> MULTIQC

    MULTIQC --> REPORT["Interactive HTML report"]
    MULTIQC --> DATA["Parsed report data"]
```

MultiQC integrates the structured comparison summaries into a single interactive report.

Detailed differences, generated resources and diagnostic reports remain available as separate published files.

Software versions are collected from both explicit version outputs and the Nextflow software version topic.

The pipeline parameter summary and methods description are included in the MultiQC inputs.

Additional execution information is recorded through the Nextflow report, timeline, trace and workflow dependency graph.

The `PIPELINE_COMPLETION` subworkflow handles the execution summary and optional email notifications.

See the [output documentation](../output.md) for the published file structure and report interpretation.

## Testing architecture

The testing strategy uses nf-test to validate individual modules, subworkflow integration and complete pipeline execution.

### Module tests

Module tests validate individual process behaviour using controlled inputs.

The locally developed scientific modules include tests for expected outputs, edge cases and invalid inputs.

Deterministic outputs are compared using snapshots where appropriate.

The original generation logs are retained, while sanitised versions are used where variable timestamp information would otherwise prevent deterministic testing.

### Subworkflow tests

Subworkflow tests validate the relationships between modules and the expected input and output channel contracts.

These tests cover reference preparation, reference comparison and Canvas input analysis.

They use synthetic reference resources to exercise workflow behaviour without requiring complete human reference genomes.

### Pipeline tests

Pipeline-level tests validate the integration of the main workflow and its subworkflows.

The synthetic test profile uses reduced resource limits and a k-mer length of 4 for uniqueness investigations.

This enables small reference fixtures to exercise behaviours that would otherwise require full-genome sequences.

The synthetic tests validate pipeline behaviour rather than reproducing the full-genome scientific findings.

Some tests require the custom locally built Docker images and are excluded from hosted GitHub Actions execution.

The CI configuration and local test suite therefore provide complementary validation rather than identical test coverage.

## Scientific regression validation

The full-genome Nextflow results were compared against the historical Bash/Python implementation.

The regression validation examines generated resources, reference comparison reports, mask disagreement statistics, diagnostic investigations and annotation results.

The full-genome execution reused precomputed k-mer masks, so it validates the integration and analysis of those masks rather than independently repeating their generation.

See [Regression validation](regression.md) for the comparison methodology, results and limitations.

## Current implementation scope

The Nextflow workflow covers the preparation, generation, comparison and validation of GRCh38 reference-specific Canvas inputs.

The original standalone implementation also contains historical software reproduction, hybrid mask generation, Canvas CNV calling and GIAB functional validation experiments.

Those experiments remain part of the repository but are not currently integrated into the main Nextflow workflow.

Their scientific conclusions and reproduction instructions are preserved in the [historical documentation](../README.md).
