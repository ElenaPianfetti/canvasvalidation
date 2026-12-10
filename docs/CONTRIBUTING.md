---
title: Contributing
markdownPlugin: checklist
---

# Canvasvalidation: Contributing guidelines

## Overview

Canvasvalidation is an independent project developed using the nf-core pipeline template and development conventions.

The repository contains both a modular Nextflow DSL2 pipeline and the original standalone Bash/Python implementation used for the scientific investigations.

Contributions should preserve the scientific methodology, reproducibility and historical results of the project.

## Development workflow

### Getting started

- Install Nextflow, nf-core/tools, nf-test and Docker.
- Clone or fork the [repository](https://github.com/ElenaPianfetti/canvasvalidation).
- Create a development branch for the proposed changes.
- Build the required custom containers as described in the [usage documentation](usage.md).
- Implement and test changes locally.
- Update the relevant documentation.
- Run the appropriate tests and lint checks before submitting a pull request.

Keep changes focused on a specific purpose.
Separate scientific methodology changes, code refactoring, dependency updates and documentation changes into meaningful commits where practical.

## Development conventions

### General coding conventions

- Use descriptive snake_case filenames, variables and function names.
- Use four spaces for indentation in locally developed scripts and Nextflow code.
- Use British English in project-authored documentation, comments and reports.
- Prefer straightforward, readable implementations over unnecessary abstractions.
- Remove unused variables, imports, parameters and obsolete comments.
- Write comments explaining scientific assumptions and non-obvious implementation decisions.
- Avoid modifying functioning code without a specific reason.

Preserve external software identifiers, command-line options and established output filenames.

Follow the existing language-specific conventions when modifying Bash, Python, Nextflow, JSON and YAML files.

### Scientific methodology

Scientific behaviour must not change unintentionally during refactoring.

Preserve the following unless a change is explicitly intended and documented:

- Reference genome definitions.
- Coordinate conventions.
- Nucleotide and contig name normalisation.
- K-mer lengths and comparison scopes.
- Scientific thresholds and default parameters.
- Copy number assignments.
- Historical software versions and modifications.
- Established output formats.

Changes affecting scientific results must be accompanied by appropriate validation and an explanation of their impact.

### Nextflow conventions

Follow the existing nf-core-style modular architecture.

- Keep individual processes focused on a single task.
- Use subworkflows to organise related processes.
- Reuse existing modules where appropriate.
- Preserve imported nf-core modules unless a specific modification is required.
- Use descriptive channel names with the `ch_` prefix.
- Declare closure parameters explicitly.
- Prefix deliberately unused closure parameters with an underscore.
- Preserve channel tuple structure, metadata and resource associations.
- Use existing process labels and configuration mechanisms for resource allocation.

Inspect both the producing and consuming processes before modifying channel contracts.

See [Workflow architecture](usage/workflow.md) for the current pipeline structure and data flow.

## Adding or modifying pipeline functionality

When introducing a new module or modifying an existing workflow:

- [ ] Define the required inputs, outputs and metadata.
- [ ] Implement or reuse the appropriate module.
- [ ] Configure process resource requirements.
- [ ] Define module-specific arguments and publication paths in `conf/modules.config`.
- [ ] Update workflow and subworkflow channel associations.
- [ ] Collect software version information.
- [ ] Integrate relevant comparison summaries into MultiQC.
- [ ] Add parameter definitions and validation where required.
- [ ] Add or update module and integration tests.
- [ ] Update the relevant documentation and citations.
- [ ] Run applicable tests and lint checks.

### Pipeline parameters

Define pipeline parameter defaults in the `params` block of `nextflow.config`.

Document and validate parameters in `nextflow_schema.json`.

The schema can be edited using nf-core/tools:

```bash
nf-core pipelines schema build
```

Samplesheet column definitions and validation rules are maintained separately in `assets/schema_input.json`.

Additional validation involving relationships between samplesheet records must be implemented in the appropriate pipeline initialisation logic.

### Process configuration

Default computational resource requirements are defined in `conf/base.config`.

Use existing process labels where appropriate rather than introducing hard-coded resource requirements in individual modules.

Module-specific arguments, settings and publication paths are defined in `conf/modules.config`.

Reference download locations are maintained in `conf/references.config`.

## Testing and validation

### Automated tests

The pipeline uses nf-test to validate individual modules, subworkflows and complete pipeline execution.

Run the local test suite using:

```bash
nf-test test --profile +docker
```

To test an individual module:

```bash
nf-test test modules/local/kmercreate/tests/main.nf.test --profile +docker
```

Use `--verbose` when additional Nextflow execution information is required.

The custom Docker containers must be available locally before running tests that depend on them.

Tests should cover expected outputs, relevant scientific edge cases and invalid inputs.

Stub tests should validate output channel contracts without unnecessarily duplicating scientific tests.

### Snapshot validation

Deterministic outputs are validated using nf-test snapshots where appropriate.

Unexpected snapshot differences must be investigated before updating the expected results.

Update snapshots only when the corresponding output changes are intentional and understood.

Preserve raw scientific diagnostic logs.
Where necessary, generate separate sanitised outputs for deterministic testing.

### Continuous integration

GitHub Actions runs automated tests and lint checks for the repository.

Tests requiring custom locally built containers are currently excluded from hosted CI.

The exclusions are defined in `nf-test.config` and must not be removed without providing a suitable execution environment.

Hosted CI may run only selected tests according to the changed files and workflow configuration.
A successful CI run does not necessarily indicate that the complete local test suite has been executed.

Local Docker testing remains necessary for validating the complete pipeline.

### Regression validation

Changes affecting scientific outputs should be compared against the existing validated results.

Use byte-level comparisons when generated resources are expected to remain identical.
Use appropriate structured or semantic comparisons when reporting formats differ.

Account for differences in comparison scope, reference distributions, resource provenance and normalisation before interpreting discrepancies.

Reuse existing full-genome resources and results where appropriate instead of repeating expensive calculations unnecessarily.

See [Regression validation](usage/regression.md) for the established comparison methodology and validation limitations.

### Lint checks

Run nf-core pipeline linting from the repository root:

```bash
nf-core pipelines lint .
```

Investigate lint failures rather than disabling checks indiscriminately.

Intentional deviations from the nf-core template must be narrowly defined and justified in `.nf-core.yml`.

Preserve the original template metadata where required for template integrity checks.

## Reproducibility and software provenance

### Software environments

Preserve the validated software versions and container configurations unless an update is explicitly intended.

Declare software dependencies in the appropriate environment or container definition.

Changes to custom containers should include appropriate functional tests and updates to their provenance documentation.

The container documentation records upstream sources, software versions, modifications, dependencies and applicable redistribution limitations.

### Third-party files

Third-party licence and copyright files must be preserved byte-for-byte, including whitespace, line endings and the presence or absence of final newlines.

Retain the existing Git text normalisation and formatting-hook exclusions protecting `containers/*/licenses/`.

Do not apply automatic formatting to these files.

Custom container images must remain private while the documented upstream redistribution questions remain unresolved.

### Reference resources and generated data

Preserve the established repository directory layout.

Downloaded full-genome references, large intermediate files and GIAB datasets should remain outside version control.

Retain meaningful historical result summaries and scientific evidence under `results/`.

Do not regenerate or download large datasets unnecessarily.

Validate required inputs and their compatibility before performing computationally expensive operations.

## Documentation

Update the documentation whenever changes affect pipeline execution, configuration, outputs or scientific interpretation.

| Document                   | Responsibility                                           |
| -------------------------- | -------------------------------------------------------- |
| `README.md`                | Project overview, scientific findings and quick start.   |
| `docs/usage.md`            | Pipeline requirements, inputs and execution.             |
| `docs/output.md`           | Published files and report interpretation.               |
| `docs/usage/workflow.md`   | Workflow architecture and data flow.                     |
| `docs/usage/regression.md` | Regression methodology and validation results.           |
| `docs/01_*` to `docs/06_*` | Original scientific investigations.                      |
| `docs/investigations/`     | Detailed scientific and software-related investigations. |
| `CITATIONS.md`             | Software and reference resource citations.               |

Use British English and a maximum Markdown heading depth of three levels.

Keep individual sentences on single source lines without manual wrapping within sentences.
Start a new source line after each complete sentence.

Use relative links for repository documentation.

Workflow diagrams should follow the established Mermaid conventions and, where appropriate, the [nf-core workflow schematic guidelines](https://nf-co.re/docs/community/brand/workflow-schematics).

Preserve the distinction between the current Nextflow implementation and the historical standalone investigations.

## Review checklist

Before submitting changes for review:

- [ ] Review the complete Git diff.
- [ ] Check that scientific behaviour is preserved or that intentional changes are documented.
- [ ] Check input validation and failure handling.
- [ ] Review channel contracts and metadata associations.
- [ ] Run relevant module, subworkflow and pipeline tests.
- [ ] Investigate unexpected snapshot changes.
- [ ] Run nf-core lint checks.
- [ ] Update documentation and citations where required.
- [ ] Verify that third-party licence files remain unchanged.
- [ ] Ensure that large datasets, temporary files and unintended generated artefacts are not included.
- [ ] Record any tests that could not be performed and remaining validation limitations.

## Additional resources

- [Nextflow documentation](https://www.nextflow.io/docs/latest/)
- [nf-core documentation](https://nf-co.re/docs/)
- [nf-core pipeline specifications](https://nf-co.re/docs/specifications/overview)
- [nf-test documentation](https://www.nf-test.com/)
