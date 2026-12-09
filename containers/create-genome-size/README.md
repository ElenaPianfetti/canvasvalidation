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
- Historical source tree: https://github.com/Illumina/Pisces/tree/be8830fbffc15425335e42bcdb016328bf1fe484

## Licensing

The historical Pisces release v5.2.10.49 is distributed under the GNU General Public License version 3 or later (GPL-3.0-or-later).

The original licence and copyright notices are preserved in the `licenses/` directory and included in the container.

The Pisces application binaries are used without modification. Container adaptations provide compatibility with Nextflow.

The upstream project's current licensing terms may differ from those applicable to this historical release.

Other software and runtime dependencies remain subject to their respective licences.

### Native compression library exclusion

The original CreateGenomeSizeFile distribution includes `libFileCompression.so`, a native compression library inherited from the Pisces dependencies.

This library is excluded during container construction because it is not required for the uncompressed FASTA processing performed by CreateGenomeSizeFile.

Inspection of the historical `GenomeMetadata.cs` implementation confirms that FASTA reading, sequence checksum calculation, index generation and XML serialisation use managed .NET methods.

Regression validation using identical synthetic FASTA input with the original and reduced containers produced byte-identical outputs:

- `GenomeSize.xml`
- `genome.fa.fai`
- `genome.dict`

No modifications have been made to the original CreateGenomeSizeFile application binaries or scientific algorithms.

## Building the container

```bash
docker build --platform linux/amd64 \
    -f containers/create-genome-size/Dockerfile.nextflow \
    -t localhost:5000/create-genome-size-nextflow:5.2.10.49 \
    containers/create-genome-size
```

The standalone `Dockerfile` provides the same reduced application and runtime with a direct application entrypoint. Both Dockerfiles preserve the collected licence notices.

## Documentation and distribution status

- [SOURCE.md](SOURCE.md): historical source provenance, archive and validation results.
- [BUILD.md](BUILD.md): verified source build procedure.
- [THIRD_PARTY.md](THIRD_PARTY.md): licences, dependencies and outstanding redistribution considerations.
- [genomesize-ubuntu-sources.tsv](genomesize-ubuntu-sources.tsv): source package inventory from the audited reduced image.

The historical runtime and Ubuntu release are retained for reproducibility, not general-purpose or security-sensitive deployment. The Dockerfiles support local builds; public prebuilt image redistribution remains deferred pending the source-distribution arrangements and remaining qualifications documented above. The final image has not yet been rebuilt or tested with the collected supplementary notices.
