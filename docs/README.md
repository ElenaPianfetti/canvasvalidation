# Canvasvalidation: Documentation

The Canvasvalidation documentation covers both the Nextflow pipeline and the original standalone Bash/Python implementation.

The Nextflow documentation describes pipeline execution, architecture, outputs and regression validation.

The scientific documentation describes the original investigations, historical software reproduction and functional validation experiments.

## Nextflow pipeline

| Document                                     | Description                                                                                                             |
| -------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------- |
| [Usage](usage.md)                            | Pipeline requirements, container builds, samplesheet format, reference resources, execution profiles and configuration. |
| [Output](output.md)                          | Published resources, comparison reports, diagnostic results and their interpretation.                                   |
| [Workflow architecture](usage/workflow.md)   | Pipeline structure, subworkflows, modules, channel contracts and data flow.                                             |
| [Regression validation](usage/regression.md) | Comparison against the original standalone implementation, quantitative results and validation limitations.             |

## Scientific investigations and standalone reproduction

| Document                                                | Description                                                                           |
| ------------------------------------------------------- | ------------------------------------------------------------------------------------- |
| [01. Reference genomes](01_reference_genomes.md)        | Reference genome acquisition, contig composition and sequence comparisons.            |
| [02. GenomeSize.xml](02_genome_size.md)                 | Generation, annotation and validation of GenomeSize.xml files.                        |
| [03. K-mer uniqueness masks](03_kmer.md)                | Historical and modern mask generation, reproduction and discrepancy analysis.         |
| [04. Exclusion filters](04_filter.md)                   | Reconstruction and annotation of Canvas exclusion filters.                            |
| [05. Ploidy files](05_ploidy.md)                        | Generation and validation of sex-specific ploidy VCF files.                           |
| [06. GIAB functional validation](06_GIAB_validation.md) | Functional evaluation of reference-specific Canvas inputs using GIAB sequencing data. |

### Technical investigations

Additional investigations provide a more detailed examination of specific scientific and software-related discrepancies.

| Document                                                                           | Description                                                                                 |
| ---------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------- |
| [Reference sequence differences](investigations/reference_sequence_differences.md) | Investigation of sequence differences between reference distributions.                      |
| [K-mer integer overflow](investigations/kmer_integer_overflow.md)                  | Investigation of integer overflow and historical Canvas k-mer generation behaviour.         |
| [Historical exclusion filters](investigations/historical_exclusion_filters.md)     | Investigation of the composition and reconstruction of historical Canvas exclusion filters. |

See the [technical investigations index](investigations/README.md) for additional context.

## Software environments and provenance

The custom container documentation describes software versions, build instructions, modifications, upstream sources, third-party dependencies and redistribution limitations.

- [Canvas 1.11](../containers/canvas-1.11/README.md)
- [Canvas 1.40](../containers/canvas-1.40/README.md)
- [CreateGenomeSizeFile](../containers/create-genome-size/README.md)

## Project development

- [Contributing](CONTRIBUTING.md)
- [Changelog](../CHANGELOG.md)
- [Citations](../CITATIONS.md)

## Implementation scope

The current Nextflow pipeline implements GRCh38 reference preparation, reference comparison and reference-specific Canvas input analysis.

Historical mask reproduction, hybrid mask generation, Canvas CNV calling and GIAB functional validation remain available through the standalone implementation.

See the [project README](../README.md) for the project objectives, principal scientific findings and current implementation status.
