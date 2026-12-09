# Source code and provenance

## Pisces CreateGenomeSizeFile

The container packages the historical CreateGenomeSizeFile utility distributed as part of Illumina Pisces version 5.2.10.49.

| Property         | Value                                      |
| ---------------- | ------------------------------------------ |
| Upstream project | Illumina Pisces                            |
| Version          | 5.2.10.49                                  |
| Copyright holder | Illumina                                   |
| Licence          | GPL-3.0-or-later                           |
| Release tag      | `v5.2.10.49`                               |
| Source commit    | `be8830fbffc15425335e42bcdb016328bf1fe484` |

### Upstream resources

- Repository: https://github.com/Illumina/Pisces
- Historical release: https://github.com/Illumina/Pisces/releases/tag/v5.2.10.49
- Historical source tree: https://github.com/Illumina/Pisces/tree/be8830fbffc15425335e42bcdb016328bf1fe484

The correspondence between the historical release tag and the source commit was verified using the upstream Git repository.

The historical licence and copyright notices are retained in the `licenses/` directory and installed within the container at `/usr/share/doc/pisces/`.

## Container packaging

The original CreateGenomeSizeFile application binaries are used without modification.

The native compression library `libFileCompression.so`, included in the original distribution, is excluded during container construction.

Inspection of the historical `GenomeMetadata.cs` implementation established that FASTA reading, sequence checksum calculation, index generation, sequence dictionary generation and XML serialisation use managed .NET methods.

The native compression library is therefore unnecessary for the uncompressed FASTA processing performed by this workflow.

The exclusion is performed during archive extraction to prevent the native library from being retained in a distributed container layer.

The container build instructions are provided in `Dockerfile.nextflow`.

## Corresponding-source archive

A filtered source archive was generated from the verified historical source commit.

| Property         | Value                                                              |
| ---------------- | ------------------------------------------------------------------ |
| Archive          | `Pisces-5.2.10.49-source.tar.gz`                                   |
| Source commit    | `be8830fbffc15425335e42bcdb016328bf1fe484`                         |
| SHA-256          | `eb377a1c7c178920786fe26f8249d8f9593193bd871754a557e6b25ae4cefa2c` |
| Approximate size | 41 MiB                                                             |

### Archive contents

The archive retains the historical source code, licence and copyright notices, project configuration, build configuration, documentation and test data.

The following paths are excluded:

- `binaries/`
- `redist/FileCompression.dll`
- `redist/libFileCompression.so`
- `src/lib/Gemini/FileCompression.dll`
- `src/lib/Gemini/libFileCompression.so`

The `binaries/` directory contains historical precompiled Pisces distributions that are not required for rebuilding CreateGenomeSizeFile.

The native FileCompression binaries are excluded because they are not redistributed in the reduced CreateGenomeSizeFile container and are not required for compiling or executing the utility for the supported workflow inputs.

No modifications have been made to the retained upstream source files.

### Archive verification

The generated archive was inspected to confirm that the excluded compiled binaries and historical release archives were absent.

The presence of the historical licence, copyright notices and principal build configuration files was also verified, including:

- `COPYRIGHT.txt`
- `LICENSE.txt`
- `global.json`
- `Directory.Build.targets`
- `src/tools/CreateGenomeSizeFile/CreateGenomeSizeFile.csproj`

A SHA-256 checksum was generated to support archive integrity verification.

## Source build validation

The filtered source archive was successfully restored, compiled and published using the following environment:

| Component            | Version                             |
| -------------------- | ----------------------------------- |
| Operating system     | Ubuntu 18.04                        |
| Architecture         | linux/amd64                         |
| .NET Core SDK        | 2.1.202                             |
| .NET Core runtime    | 2.0.9                               |
| MSBuild              | 15.7.179.6572                       |
| NuGet package source | https://api.nuget.org/v3/index.json |

The build targeted the CreateGenomeSizeFile project and its managed project dependencies rather than the complete Pisces solution.

### Managed project dependencies

All eleven required projects were successfully compiled:

- CreateGenomeSizeFile
- Alignment.Domain
- Alignment.IO
- CommandLine.Options
- CommandLine.Util
- Common.IO
- Pisces.Calculators
- Pisces.Domain
- Pisces.Genotyping
- Pisces.IO
- Pisces.Processing

All required managed package dependencies were successfully restored from the public NuGet package repository.

No modifications to the historical source code or project configuration were required.

### Compilation results

| Validation                                          | Result     |
| --------------------------------------------------- | ---------- |
| Dependency restoration                              | Successful |
| Project compilation                                 | Successful |
| Application publishing                              | Successful |
| Compilation errors                                  | 0          |
| Compilation warnings                                | 1          |
| Native FileCompression binaries in published output | Absent     |
| Upstream source modifications                       | None       |

The compiler warning, CS0109, concerns a redundant `new` keyword in `Pisces.Genotyping/Adaptive/MixtureModel.cs`. The historical implementation was retained unchanged.

The published application contained all eleven managed Pisces assemblies, the expected third-party assemblies, runtime configuration, dependency manifest and debugging symbols.

The successful build demonstrates that the filtered source archive contains the Pisces source and project configuration necessary to rebuild CreateGenomeSizeFile using the identified publicly available managed dependencies.

The verified build procedure is documented in `BUILD.md`.

## Functional reproducibility

Two independent regression comparisons were performed to evaluate the effect of excluding the native compression library and to establish functional equivalence between the historical and rebuilt applications.

### Original and reduced container comparison

The original historical distribution and the reduced distribution without `libFileCompression.so` were executed using identical synthetic FASTA input.

The following outputs were byte-identical:

- `GenomeSize.xml`
- `genome.fa.fai`
- `genome.dict`

The existing GENOMESIZECREATE nf-test tests also passed following the container modification, without requiring changes to the expected outputs or test snapshots.

### Historical and rebuilt application comparison

The historical application and the application rebuilt from the filtered source archive were executed using identical synthetic FASTA input and the same .NET Core 2.0.9 runtime.

The synthetic reference contained two contigs and included both canonical and unknown nucleotide bases.

All three generated scientific outputs were byte-identical.

| Output              | Regression result |
| ------------------- | ----------------- |
| GenomeSize XML      | Identical         |
| FASTA index         | Identical         |
| Sequence dictionary | Identical         |

Execution logs were excluded from byte-level comparisons because they may contain execution-specific information, including timestamps.

### Validation scope

These results demonstrate successful source compilation and functional equivalence for the tested input and supported workflow operations.

Deterministic reproduction of the original compiled application binaries was not attempted.

The production container continues to use the original historical CreateGenomeSizeFile application binaries rather than the rebuilt assemblies.

The source build was performed to validate source availability and functional reproducibility, not to replace or modify the historical scientific implementation.

The validation does not establish that the complete Pisces suite can be rebuilt or executed without the excluded native libraries.

## Third-party binary provenance

The two third-party managed assemblies bundled in the historical CreateGenomeSizeFile distribution were compared against the corresponding assemblies restored from the public NuGet package repository during source build validation.

Both assemblies were verified to be byte-identical.

### MathNet.Numerics

| Property           | Value                                                 |
| ------------------ | ----------------------------------------------------- |
| Package            | MathNet.Numerics                                      |
| Version            | 4.5.1                                                 |
| Release tag        | `v4.5.1`                                              |
| Source commit      | `ed599334d76c33468510892e1f7fca545717b345`            |
| Licence            | MIT                                                   |
| Assembly           | `MathNet.Numerics.dll`                                |
| Package repository | https://www.nuget.org/packages/MathNet.Numerics/4.5.1 |
| Binary comparison  | Identical                                             |

SHA-256:

`e6d2487817d5a8c5c21adc07a253603c5006c109eb9a64bf85c95b4a535ad433`

### Newtonsoft.Json

| Property                | Value                                                      |
| ----------------------- | ---------------------------------------------------------- |
| Package                 | Newtonsoft.Json                                            |
| Version                 | 9.0.2-beta2                                                |
| Candidate source commit | `e1ec6e9a18920f1981eb0213a7c44516de6fbe38`                 |
| Licence                 | MIT                                                        |
| Assembly                | `Newtonsoft.Json.dll`                                      |
| Package repository      | https://www.nuget.org/packages/Newtonsoft.Json/9.0.2-beta2 |
| Binary comparison       | Identical                                                  |

SHA-256:

`a69af56ca6a5349a63afc669b106160309e358942a07ab6199e9fe9282a13a62`

These checksum comparisons establish the correspondence between the third-party assemblies in the historical distribution and the identified NuGet package versions.

The candidate historical source commit was identified through inspection of the upstream commit history, including the beta2 version update and subsequent build commit.

The exact correspondence between the candidate source commit and the distributed assembly has not been conclusively established.

Applicable third-party licence notices and dependency information are documented separately in `THIRD_PARTY.md`.

## Source distribution

The historical Pisces source archive and its SHA-256 checksum are currently retained locally.

The intention is to make the verified source archive available alongside any future public container distribution, together with the build instructions and applicable licence notices. The filtered archive is validated for the targeted build, not certified as complete corresponding source for every redistributed component.

Public container redistribution remains pending completion of the third-party licence and system dependency review.

In particular, the remaining review includes:

- Establishing public availability of the Pisces source archive and applicable dependency source materials.
- Resolving or assessing the remaining exact-source and runtime notice uncertainties documented in `THIRD_PARTY.md`, including the retained native compression interfaces in Common.IO.
- Establishing licence-appropriate corresponding-source delivery for the redistributed Ubuntu packages.
- Rebuilding and verifying the final image before publication.

Successful compilation and functional regression validation do not, on their own, establish complete licensing compliance for every component distributed within the container.

The container remains private pending completion of this review.

## Validated container image

- Registry: GitHub Container Registry (GHCR)
- Image: `ghcr.io/elenapianfetti/create-genome-size-nextflow@sha256:ae32315aafb23285cc27fa15963eb268156f38a98e120debb13c336e113192fc`
- Tag: `5.2.10.49`
- Digest: `sha256:INSERT_DIGEST_HERE`
- Architecture: `linux/amd64`
- Validation date: 2026-12-09
- GENOMESIZECREATE regression tests: all passed
- Native FileCompression library: excluded
- Licence files: verified
- Visibility: private

The image was subsequently rebuilt on 9 December 2026 following restoration of the original byte-identical third-party licensing files. All installed supplementary licensing files were verified against their historical source files or official licence reference copies. The applicable Nextflow module regression tests passed without snapshot updates. The recorded immutable image reference identifies this final validated build.
