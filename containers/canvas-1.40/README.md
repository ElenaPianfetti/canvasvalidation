# Canvas 1.40 container

This directory provides the standalone container build configuration for the historical Illumina Canvas 1.40.0.1613 release, retained for the reproduction of the original GIAB functional validation experiments.

Modern k-mer mask generation now uses the publicly available nf-core Canvas container.

## Software versions

- Canvas: 1.40.0.1613
- .NET Core runtime: 2.0.9
- Base operating system: Ubuntu 18.04
- Architecture: linux/amd64

## Upstream source

- Repository: https://github.com/Illumina/canvas
- Release: https://github.com/Illumina/canvas/releases/tag/1.40.0.1613%2Bmaster
- Git tag: `1.40.0.1613+master`
- Git commit: `5d187fcaeff0a5edecbfd0bc6ac5038f6ec34e07`
- Historical source tree: https://github.com/Illumina/canvas/tree/5d187fcaeff0a5edecbfd0bc6ac5038f6ec34e07

## Standalone container

`Dockerfile` retains the historical full Canvas distribution for functional validation experiments.

Build the container from the repository root:

```bash
docker build --platform linux/amd64 \
    -t canvas:1.40.0.1613 \
    containers/canvas-1.40
```

This container is required by the original standalone CNV calling and GIAB validation scripts.

It is no longer required for modern k-mer mask generation or execution of the current Nextflow pipeline.

Replacement of this container remains pending comparative validation of CNV calling using the nf-core Canvas container.

## Modern k-mer generation

Both the Nextflow KMERCREATE module and the standalone k-mer generation script now use:

`quay.io/nf-core/canvas:1.40.0`

The nf-core container provides Canvas version 1.40.0.1613.

### Functional validation

The FlagUniqueKmers application assemblies in the former custom Nextflow container and the nf-core container have identical SHA-256 checksums:

`878dff977cd6390f190a0f35ce10577fcdff668e065c251a1b8536e85eae5394`

The following validation checks passed:

- Local KMERCREATE nf-test regression tests.
- Hosted KMERCREATE nf-test regression tests.
- Nextflow pipeline test execution.
- Standalone k-mer generation using the synthetic reference FASTA fixture.
- Comparison against the expected synthetic k-mer mask checksum.

The validated synthetic k-mer mask MD5 checksum remains:

`2cfe558d7952378561a7e3bbae5bf352`

No changes to the scientific implementation, expected outputs or regression test snapshots were required.

Full-genome regeneration and CNV calling equivalence have not yet been validated using the nf-core container.

See the [k-mer generation documentation](../../docs/03_kmer.md) for execution instructions.

## Licensing

The historical Canvas 1.40.0.1613 release is distributed under the GNU General Public License version 3, as stated in the upstream README associated with this release.

The original licensing statement, GPLv3 licence text and third-party copyright notices are preserved in `licenses/`.

Other software and runtime dependencies remain subject to their respective licences.

The licence and corresponding-source availability of three external Illumina managed assemblies remain unresolved.
Consequently, public redistribution of the custom prebuilt container remains deferred.

## Historical container documentation

The former reduced Nextflow container configuration and its build instructions remain available in the [v1.0.0 release](https://github.com/ElenaPianfetti/canvasvalidation/tree/v1.0.0/containers/canvas-1.40).

The following documents are retained for historical provenance and reproducibility:

- [SOURCE.md](SOURCE.md): historical source provenance, dependency investigation and functional validation.
- [BUILD.md](https://github.com/ElenaPianfetti/canvasvalidation/blob/v1.0.0/containers/canvas-1.40/BUILD.md): historical reduced container build and validation procedures.
- [THIRD_PARTY.md](THIRD_PARTY.md): third-party dependencies, licensing and outstanding redistribution considerations.
- [ubuntu-sources.tsv](ubuntu-sources.tsv): historical Ubuntu source package inventory.

These investigations concern the former reduced Nextflow container and do not constitute an audit of the full standalone container or the nf-core container.

The historical operating system and runtime are retained for reproducibility.
They are not intended for general-purpose or security-sensitive deployment.
