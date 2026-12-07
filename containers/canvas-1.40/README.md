# Canvas 1.40 container

This container provides the Canvas FlagUniqueKmers utility and associated Canvas software for reference resource generation and functional validation.

## Software versions

- Canvas: 1.40.0.1613
- .NET Core runtime: 2.0.9
- Base operating system: Ubuntu 18.04

## Upstream source

- Repository: https://github.com/Illumina/canvas
- Release: https://github.com/Illumina/canvas/releases/tag/1.40.0.1613%2Bmaster
- Git tag: `1.40.0.1613+master`
- Git commit: `5d187fcaeff0a5edecbfd0bc6ac5038f6ec34e07`
- Corresponding source: https://github.com/Illumina/canvas/tree/5d187fcaeff0a5edecbfd0bc6ac5038f6ec34e07

## Executable

The container exposes the original FlagUniqueKmers utility through the `FlagUniqueKmers` command.

The upstream executable is used without modification. Container adaptations provide compatibility with Nextflow.

The container also retains the other utilities bundled with the historical Canvas release for subsequent functional validation.

## Licensing

The historical Canvas 1.40.0.1613 release is distributed under the GNU General Public License version 3, as explicitly stated in the upstream README associated with this release.

The original licensing statement, GPLv3 licence text and third-party copyright notices are preserved in the `licenses/` directory and included in the container.

The upstream project's current licensing terms may differ from those applicable to this historical release.

Other software and runtime dependencies remain subject to their respective licences.

## Building the container

Run from the repository root:

```bash
docker build \
    -f containers/canvas-1.40/Dockerfile.nextflow \
    -t localhost:5000/canvas-nextflow:1.40.0.1613 \
    containers/canvas-1.40
```

The image is intended for local Nextflow execution. No local container registry is required.
