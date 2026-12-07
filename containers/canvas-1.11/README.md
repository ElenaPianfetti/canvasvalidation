# Canvas 1.11 FlagUniqueKmers container

This container provides the historical Canvas FlagUniqueKmers utility and a reproducibly patched variant used to investigate and reproduce the distributed Illumina k-mer uniqueness mask.

## Software versions

- Canvas: 1.11.0
- Mono: 6.14.1
- Mono.Cecil assembly: 0.11.1.0
- Base operating system: Ubuntu 26.04

## Upstream source

- Repository: https://github.com/Illumina/canvas
- Release: https://github.com/Illumina/canvas/releases/tag/v1.11.0
- Git tag: `v1.11.0`
- Git commit: `421b37d64f1d972341eea85bfb663b6c0f81c61b`
- Corresponding source: https://github.com/Illumina/canvas/tree/421b37d64f1d972341eea85bfb663b6c0f81c61b

## Executables

The container provides two commands:

- `FlagUniqueKmers`: original, unmodified historical executable.
- `FlagUniqueKmers-patched`: historical reproduction executable generated during the container build.

## Modifications

The patched executable is produced using the existing Mono.Cecil patching utilities in `bin/patches/`.

The modifications are applied in the following order:

1. `patchKmerLimit.cs`: reduces the maximum dictionary size from 400,000,000 to 85,000,000 entries.
2. `patchBookkeeping.cs`: corrects end-of-pass genomic position bookkeeping using an initial genomic position offset of zero.

The bookkeeping modification preserves the historical 32-bit genomic position overflow and duplicate-handling behaviour.

The patched executable is intended for historical reproduction, rather than as a general correction of k-mer uniqueness calculation.

No precompiled patched executable is required to build the container.

## Licensing

The historical Canvas v1.11.0 release is distributed under the GNU General Public License version 3, as explicitly stated in the upstream README associated with this release.

The original licensing statement, GPLv3 licence text and third-party copyright notices are preserved in the `licenses/` directory and included in the container.

The upstream project's current licensing terms may differ from those applicable to this historical release.

Other software and runtime dependencies remain subject to their respective licences.

## Building the container

Run from the repository root:

```bash
docker build \
    -f containers/canvas-1.11/Dockerfile.nextflow \
    -t localhost:5000/canvas-nextflow:1.11.0 \
    .
```

The image is intended for local Nextflow execution. No local container registry is required.
