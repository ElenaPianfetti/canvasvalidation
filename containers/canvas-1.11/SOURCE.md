# Source code and provenance

## Canvas FlagUniqueKmers

The Nextflow container packages the historical FlagUniqueKmers utility distributed as part of Illumina Canvas version 1.11.0, together with a locally generated historical reproduction variant.

| Property         | Value                                      |
| ---------------- | ------------------------------------------ |
| Upstream project | Illumina Canvas                            |
| Version          | 1.11.0                                     |
| Licence          | GNU General Public License version 3       |
| Release tag      | `v1.11.0`                                  |
| Source commit    | `421b37d64f1d972341eea85bfb663b6c0f81c61b` |

### Upstream resources

- Repository: https://github.com/Illumina/canvas
- Historical release: https://github.com/Illumina/canvas/releases/tag/v1.11.0
- Historical source tree: https://github.com/Illumina/canvas/tree/421b37d64f1d972341eea85bfb663b6c0f81c61b

The historical licence and copyright notices are retained in `licenses/` and installed within the Nextflow container at `/usr/share/doc/canvas/`.

## Historical application source

The FlagUniqueKmers source is located in `Tools/FlagUniqueKmers/` within the historical Canvas source tree.

The directory contains:

- `App.config`
- `Program.cs`
- `KmerChecker.cs`
- `CheckFlags.cs`
- `FlagUniqueKmers.csproj`
- `Properties/AssemblyInfo.cs`
- `packages.config`

The historical project configuration identifies the managed dependencies used to build the application.

The original historical executable is downloaded directly from the upstream release archive rather than compiled from source.

## External Illumina dependencies

The historical FlagUniqueKmers project references the following Illumina packages.

| Package              | Version | Referenced target framework |
| -------------------- | ------- | --------------------------- |
| IlluminaCommon       | 1.5.0   | net40                       |
| Isas.Shared          | 2.12.0  | net451                      |
| Isas.SequencingFiles | 2.12.0  | net451                      |

The corresponding managed assemblies distributed in the historical release are:

- `IlluminaCommon.dll`
- `Isas.Shared.dll`
- `SequencingFiles.dll`

The package versions and referenced assembly paths were identified in the historical `FlagUniqueKmers.csproj` and `packages.config` files.

### Public package availability

Requests to the public NuGet flat-container API for the exact package names and versions returned HTTP 404 responses for all three packages.

The historical Canvas NuGet configuration references the public NuGet repository.

Although the historical release contains the corresponding managed assemblies, their applicable licence terms and complete corresponding source implementations have not been established.

These findings establish a limitation in publicly reproducible dependency restoration. They do not establish that the assemblies are proprietary or that redistribution is necessarily prohibited.

The original assemblies are retained without modification.

No replacement or removal of these assemblies has been attempted as part of the container reduction.

## Public managed dependencies

The historical FlagUniqueKmers project additionally references:

| Package         | Version   | Referenced target framework |
| --------------- | --------- | --------------------------- |
| Newtonsoft.Json | 8.0.3     | net45                       |
| protobuf-net    | 2.0.0.668 | net40                       |

The package versions were established from the historical project configuration rather than inferred solely from assembly versions.

Both installed managed assemblies were independently compared against their exact public NuGet package binaries using SHA-256 checksums.

Both comparisons established byte-identical binary provenance.

The source revisions, checksums and licensing information are documented in `THIRD_PARTY.md`.

## Historical reproduction executable

The modified FlagUniqueKmers executable is generated during container construction from the original historical application assembly.

The following local patching utilities are used:

| Utility                           | Introduction commit                        | Date       |
| --------------------------------- | ------------------------------------------ | ---------- |
| `bin/patches/patchKmerLimit.cs`   | `1ccec2f855c4615f321348eca44c821e68dbc95d` | 2026-11-25 |
| `bin/patches/patchBookkeeping.cs` | `e70e088d74c036ea0c0f3c2e0afa599350606eb7` | 2026-11-25 |

The modification dates and introduction commits were identified from the repository Git history.

The patching utilities are compiled using Mono 6.14.1 and Mono.Cecil assembly version 0.11.1.0.

The patches are applied sequentially:

1. Replace the maximum dictionary size of 400,000,000 with 85,000,000.
2. Modify end-of-pass genomic position bookkeeping using an offset of zero.

The original executable remains unchanged and is retained alongside the modified executable.

The original application dependencies and configuration files are copied to the modified application directory without alteration.

Detailed modification descriptions and limitations are provided in `MODIFICATIONS.md`.

### Executable checksums

The original and regenerated modified executables were verified using SHA-256.

Original `FlagUniqueKmers.exe`:

```text
d6a0e16080aa59388599a0bce34663f86f889bafa4ccd646285e6e9638820252
```

Modified `FlagUniqueKmers.exe`:

```text
3c72b9615e079eaee445bf1d6f7baf341b74cf7c819010e2627b416aa738c97b
```

Both executable checksums matched those of the previous container configuration.

The checksum comparison establishes preservation of the previously validated executable binaries. It does not independently establish a source compilation match against the original upstream release.

## Container packaging

The original Nextflow container installed the Mono runtime and development tools in a single-stage image.

The reduced configuration uses two build stages.

### Build stage

The build stage:

- Installs the historical Mono package version.
- Downloads and extracts the upstream FlagUniqueKmers distribution.
- Compiles both local patching utilities.
- Generates the historical reproduction executable.
- Prepares the original and modified application distributions.

### Runtime stage

The runtime stage:

- Installs the same Mono runtime package version.
- Installs the required Ubuntu-packaged Mono libraries.
- Copies the prepared application distributions from the build stage.
- Installs the original licensing documentation and modification notice.
- Provides command wrappers for the original and modified applications.

The Mono development package, compiled patching utilities and temporary download files are not copied into the runtime stage.

Mono.Cecil remains present in the runtime image because it is included in the Ubuntu `mono-libraries` package.

## Functional reproducibility

### Application binary preservation

SHA-256 checksum inventories were generated for the original and modified application distributions in both the previous single-stage and reduced multi-stage images.

All 22 application distribution file checksums were identical.

The regenerated modified executable was therefore byte-identical to the modified executable from the previous container.

### Scientific output comparison

The previous and reduced containers were executed using identical synthetic FASTA input.

| Mode           | Output comparison |
| -------------- | ----------------- |
| legacy         | Byte-identical    |
| legacy_patched | Byte-identical    |

Both modes reproduced the expected k-mer uniqueness mask MD5 checksum:

`2cfe558d7952378561a7e3bbae5bf352`

Execution logs were excluded from byte-level output comparisons because they contain execution timestamps.

### Nextflow regression validation

The reduced image was tested using:

```bash
nf-test test \
    modules/local/kmercreate/tests/main.nf.test \
    --profile docker,test
```

All tests passed without modification of the expected outputs or test snapshots.

### Container size reduction

The following image sizes were reported by Docker following the initial multi-stage reduction.

| Image                       | Reported disk usage | Reported content size |
| --------------------------- | ------------------- | --------------------- |
| Original single-stage image | 666 MB              | 176 MB                |
| Reduced multi-stage image   | 333 MB              | 85.3 MB               |

The reported disk usage decreased by approximately 50%.

These measurements precede the final addition of the supplementary licensing documentation and modification notice.

## Source build status

The historical FlagUniqueKmers source and project configuration are publicly available.

However, a complete source rebuild of the historical application has not been demonstrated because the exact Illumina package dependencies could not be retrieved from the identified public NuGet endpoints.

The local patching utilities are compiled from the source code maintained in this repository.

The modified application is generated by applying these utilities to the original historical binary.

Compiling the patching utilities and reproducibly modifying the original binary is distinct from compiling the historical FlagUniqueKmers application itself from corresponding source.

No independently rebuilt historical application or complete corresponding-source archive is claimed.

## Review limitations

The following limitations remain:

- Corresponding source and licence terms for the three historical Illumina managed assemblies have not been established.
- A complete source rebuild of the historical application has not been demonstrated.
- Full-genome mask generation using the reduced multi-stage image has not been independently repeated.
- The synthetic regression fixture does not exercise every historical overflow and bookkeeping condition.
- The historical 32-bit genomic position counter and duplicate-handling behaviour remain intentionally preserved.
- The standalone container is outside the scope of the reduced container audit.
- Applicable corresponding-source delivery arrangements have not been established for public binary redistribution.

The reduced container is intended for local reproducibility workflows. Public redistribution remains deferred pending resolution of the outstanding licensing and corresponding-source questions.

## Validated container image

The final reduced Nextflow container was rebuilt and validated on 9 December 2026 following the addition of the supplementary licensing documentation and modification notice.

| Property          | Value                                           |
| ----------------- | ----------------------------------------------- |
| Registry          | GitHub Container Registry                       |
| Image             | `ghcr.io/elenapianfetti/canvas-nextflow:1.11.0` |
| Architecture      | linux/amd64                                     |
| Visibility        | Private                                         |
| Validation date   | 2026-12-09                                      |
| Validation status | Passed                                          |

Immutable image reference:

```text
ghcr.io/elenapianfetti/canvas-nextflow@sha256:2e640f004fbbeec04203518c52c3c825ab27d9991d11a0ab5ae7c74e34e4296f
```

The image was subsequently rebuilt on 9 December 2026 following restoration of the original byte-identical third-party licensing files. All installed supplementary licensing files were verified against their historical source files or official licence reference copies. The applicable Nextflow module regression tests passed without snapshot updates. The recorded immutable image reference identifies this final validated build.

The final validation confirmed:

- Byte-identical preservation of all 22 original and modified application distribution files.
- Byte-identical preservation of the seven repository licensing files and the modification notice within the container.
- Matching SHA-256 checksums for both installed Ubuntu Mono copyright files and the supplementary preserved copy.
- An unchanged Ubuntu source package inventory containing 94 distinct source package/version pairs.
- Successful execution of all six KMERCREATE regression tests.
- Matching registry digests for the local and GHCR image references.

The image remains private pending resolution of the outstanding licensing and corresponding-source questions.
