# Canvas 1.40 container

This directory provides container build configurations for the historical Illumina Canvas 1.40.0.1613 release, used to reproduce and investigate Canvas reference genome input files.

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

## Container configurations

Two Dockerfiles are provided for distinct purposes.

### Nextflow container

`Dockerfile.nextflow` provides a reduced distribution containing the historical FlagUniqueKmers utility and its retained runtime dependencies.

The following components are excluded:

- Canvas applications other than FlagUniqueKmers.
- The legacy libpng12 system package.
- `libFileCompression.so`.
- `FileCompression.dll`.

The original FlagUniqueKmers application binaries and scientific implementation are retained without modification. The original application dependency manifest is also preserved.

The container is intended for processing uncompressed FASTA files.

### Standalone container

`Dockerfile` retains the historical full Canvas distribution for functional validation experiments.

The standalone configuration has not been modified as part of the Nextflow container reduction and is outside the scope of the reduced container licensing and packaging audit.

## Functional validation

The original and reduced Nextflow containers were compared using identical synthetic FASTA input.

The following checks passed:

- Byte-level comparison of retained application files.
- Byte-level comparison of generated k-mer uniqueness masks.
- Independent exclusion tests for the compression libraries.
- Existing KMERCREATE nf-test regression tests.

No changes to the existing expected outputs or test snapshots were required.

The validated synthetic k-mer mask MD5 checksum is:

`2cfe558d7952378561a7e3bbae5bf352`

The container size reported by Docker decreased from 504 MB to 266 MB following the initial reduction to FlagUniqueKmers.

## Licensing

The historical Canvas 1.40.0.1613 release is distributed under the GNU General Public License version 3, as stated in the upstream README associated with this release.

The original licensing statement, GPLv3 licence text and third-party copyright notices are preserved in `licenses/`.

Other software and runtime dependencies remain subject to their respective licences.

The licence and corresponding-source availability of three external Illumina managed assemblies remain unresolved. Consequently, public redistribution of the prebuilt container is deferred.

## Building the Nextflow container

Run from the repository root:

```bash
docker build --platform linux/amd64 \
    -f containers/canvas-1.40/Dockerfile.nextflow \
    -t localhost:5000/canvas-nextflow:1.40.0.1613 \
    containers/canvas-1.40
```

The image is intended for local Nextflow execution. No running local container registry is required when the image is available in the local Docker image store.

## Documentation

- [SOURCE.md](SOURCE.md): historical source provenance, dependency investigation and functional validation.
- [BUILD.md](BUILD.md): container build and validation procedures, and source build limitations.
- [THIRD_PARTY.md](THIRD_PARTY.md): third-party dependencies, licensing and outstanding redistribution considerations.
- [ubuntu-sources.tsv](ubuntu-sources.tsv): Ubuntu source package inventory.

The historical operating system and runtime are retained for reproducibility. They are not intended for general-purpose or security-sensitive deployment.
