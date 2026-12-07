# CreateGenomeSizeFile container

This container provides the historical Illumina Pisces CreateGenomeSizeFile utility for reproducing Canvas reference genome input files.

## Software versions

- Pisces: 5.2.10.49
- .NET Core runtime: 2.0.9
- Base operating system: Ubuntu 18.04

## Upstream source

- Repository: https://github.com/Illumina/Pisces
- Release: https://github.com/Illumina/Pisces/releases/tag/v5.2.10.49
- Git commit: `be8830fbffc15425335e42bcdb016328bf1fe484`
- Corresponding source: https://github.com/Illumina/Pisces/tree/be8830fbffc15425335e42bcdb016328bf1fe484

## Licensing

The historical Pisces release v5.2.10.49 is distributed under the GNU General Public License version 3.

The original licence and copyright notices are preserved in the `licenses/` directory and included in the container.

The Pisces executable is used without modification. Container adaptations provide compatibility with Nextflow.

The upstream project's current licensing terms may differ from those applicable to this historical release.

Other software and runtime dependencies remain subject to their respective licences.

## Building the container

```bash
docker build \
    -f containers/create-genome-size/Dockerfile.nextflow \
    -t localhost:5000/create-genome-size-nextflow:5.2.10.49 \
    containers/create-genome-size
```
