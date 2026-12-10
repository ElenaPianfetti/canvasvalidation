# Canvas 1.11 FlagUniqueKmers container

This directory provides container build configurations for the historical Canvas FlagUniqueKmers utility and a reproducibly patched variant used to investigate and reproduce the distributed Illumina k-mer uniqueness mask.

## Software versions

- Canvas: 1.11.0
- Mono: 6.14.1
- Ubuntu Mono package version: 6.14.1+ds2-2
- Mono.Cecil assembly used for patching: 0.11.1.0
- Base operating system: Ubuntu 26.04
- Architecture: linux/amd64

## Upstream source

- Repository: https://github.com/Illumina/canvas
- Release: https://github.com/Illumina/canvas/releases/tag/v1.11.0
- Git tag: `v1.11.0`
- Git commit: `421b37d64f1d972341eea85bfb663b6c0f81c61b`
- Historical source tree: https://github.com/Illumina/canvas/tree/421b37d64f1d972341eea85bfb663b6c0f81c61b

## Container configurations

Two Dockerfiles are provided for distinct purposes.

### Nextflow container

`Dockerfile.nextflow` provides two commands:

- `FlagUniqueKmers`: original, unmodified historical executable.
- `FlagUniqueKmers-patched`: historical reproduction executable generated during the container build.

The container uses a multi-stage build to separate the download and patching environment from the runtime environment.

The final image retains the original and modified FlagUniqueKmers distributions, the Mono runtime and its packaged libraries.

Mono development tools, the patching utility executables and the temporary download archives are not included in the final image.

No precompiled patched executable is required to build the container.

The container is intended for processing uncompressed FASTA files.

### Standalone container

`Dockerfile` retains the original standalone configuration for executing the historical, unmodified FlagUniqueKmers utility.

The standalone configuration has not been modified as part of the Nextflow container reduction and is outside the scope of the reduced container licensing and packaging audit.

## Modifications

The patched executable is produced using the Mono.Cecil patching utilities in `bin/patches/`.

The modifications are applied in the following order:

1. `patchKmerLimit.cs`: reduces the maximum dictionary size from 400,000,000 to 85,000,000 entries.
2. `patchBookkeeping.cs`: modifies end-of-pass genomic position bookkeeping using an offset of zero, matching the original counter initialisation.

The bookkeeping modification preserves the historical 32-bit genomic position counter and duplicate-handling behaviour.

The patched executable is intended for historical reproduction rather than as a general correction of k-mer uniqueness calculation.

The modifications were introduced on 25 November 2026.

Detailed modification notices and implementation limitations are provided in [MODIFICATIONS.md](MODIFICATIONS.md).

## Functional validation

The original single-stage and reduced multi-stage Nextflow containers were compared using identical synthetic FASTA input.

The following checks passed:

- Byte-level comparison of all 22 application distribution files.
- Byte-level comparison of the original executable.
- Byte-level comparison of the regenerated patched executable.
- Byte-level comparison of generated k-mer uniqueness masks in both legacy modes.
- Existing KMERCREATE nf-test regression tests.

No changes to the existing expected outputs or test snapshots were required.

Both legacy modes reproduced the expected synthetic k-mer mask MD5 checksum:

`2cfe558d7952378561a7e3bbae5bf352`

The container size reported by Docker decreased from 666 MB to 333 MB following the separation of the build and runtime stages.

## Licensing

The historical Canvas v1.11.0 release is distributed under the GNU General Public License version 3, as explicitly stated in the upstream README associated with this release.

The original licensing statement, GPLv3 licence text and third-party copyright notices are preserved in `licenses/`.

The modified FlagUniqueKmers executable remains subject to the applicable GPLv3 terms.

Other software and runtime dependencies remain subject to their respective licences.

The licence and corresponding-source availability of three historical Illumina managed assemblies remain unresolved. Consequently, public redistribution of the prebuilt container is deferred.

The upstream project's current licensing terms may differ from those applicable to this historical release.

## Building the Nextflow container

Run from the repository root:

```bash
docker build --platform linux/amd64 \
    -f containers/canvas-1.11/Dockerfile.nextflow \
    -t localhost:5000/canvas-nextflow:1.11.0 \
    .
```

The build context must be the repository root because the patching source files are located under `bin/patches/`.

The image is intended for local Nextflow execution. No running local container registry is required when the image is available in the local Docker image store.

## Documentation

- [SOURCE.md](SOURCE.md): historical source provenance, dependency investigation and functional validation.
- [BUILD.md](BUILD.md): container build, patching and validation procedures.
- [MODIFICATIONS.md](MODIFICATIONS.md): dated modification notices and descriptions of the historical reproduction patches.
- [THIRD_PARTY.md](THIRD_PARTY.md): third-party dependencies, licensing and outstanding redistribution considerations.
- [ubuntu-sources.tsv](ubuntu-sources.tsv): Ubuntu runtime source package inventory.

The historical application is retained for scientific reproducibility and is not intended for general-purpose or security-sensitive deployment.
