# ElenaPianfetti/canvasvalidation: Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/) and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## v1.0.0 - 2026-12-10

First stable release of Canvasvalidation, introducing a modular Nextflow implementation of the historical Canvas reference input investigation using the [nf-core](https://nf-co.re/) pipeline template.

### Added

- Nextflow DSL2 pipeline for reference genome preparation, comparison and Canvas reference input validation.
- Support for GRCh38 references from Illumina, iGenomes, NCBI and the 1000 Genomes Project.
- Reference FASTA indexing and sequence dictionary generation.
- Reference sequence, contig and checksum comparisons.
- Generation, annotation and comparison of GenomeSize XML files.
- Modern and legacy Canvas k-mer uniqueness mask generation modules.
- Detailed k-mer disagreement inspection and exact occurrence analysis.
- Reconstruction and annotation of genomic exclusion filters.
- Generation and comparison of sex-specific reference ploidy VCFs.
- MultiQC reporting of reference and Canvas input comparisons.
- Parameter schema and samplesheet validation.
- Local execution profile with resource limits.
- Automated module, subworkflow and pipeline testing using nf-test.
- GitHub Actions continuous integration and pipeline download validation.
- Pipeline usage, output, architecture and regression validation documentation.
- Regression comparison against the historical Bash/Python implementation.

### Fixed

- Conda dependency channel for AWS CLI.
- Container discovery through static modern and legacy k-mer generation modules.
- Compatibility issues introduced by upstream nf-core utility updates.
- Hosted CI configuration for modules requiring private Canvas containers.
- Software version representation and deterministic regression snapshots.

### Changed

- Refactored historical reference input generation and comparison into reusable Nextflow modules and subworkflows.
- Preserved the standalone Bash/Python implementation and historical scientific results.
- Removed third-party Canvas binaries and compiled patching executables from the distributed repository.
- Retained source code for the custom experimental patching utilities.

### Known limitations

- Custom Canvas and CreateGenomeSizeFile containers must be built or obtained separately.
- Complete pipeline execution has been validated locally using Docker.
- Hosted CI does not execute processes requiring private containers.
- Full offline execution of the downloaded pipeline has not been validated.
- Full-genome regression validation reused precomputed k-mer masks.
- Hybrid k-mer generation, Canvas CNV calling and GIAB functional validation remain outside the current Nextflow implementation.
- Historical GRCh37 reference input reconstruction remains incomplete.

## [Unreleased]

### Changed

- Replaced the custom Canvas 1.40 container with `quay.io/nf-core/canvas:1.40.0` for Nextflow and standalone modern k-mer mask generation.
- Enabled hosted CI regression testing for the KMERCREATE module.
- Updated software requirements, container setup instructions and reproducibility documentation.
- Standardised Conda dependency ordering in local module environment definitions.

### Fixed

- Corrected COMPARECHR input tuple formatting to prevent an exception during nf-core module linting.
- Improved FlagUniqueKmers execution error reporting.
