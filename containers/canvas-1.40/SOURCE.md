# Source code and provenance

## Canvas FlagUniqueKmers

The reduced Nextflow container packages the historical FlagUniqueKmers utility distributed as part of Illumina Canvas version 1.40.0.1613.

| Property         | Value                                      |
| ---------------- | ------------------------------------------ |
| Upstream project | Illumina Canvas                            |
| Version          | 1.40.0.1613                                |
| Copyright holder | Illumina                                   |
| Licence          | GNU General Public License version 3       |
| Release tag      | `1.40.0.1613+master`                       |
| Source commit    | `5d187fcaeff0a5edecbfd0bc6ac5038f6ec34e07` |

### Upstream resources

- Repository: https://github.com/Illumina/canvas
- Historical release: https://github.com/Illumina/canvas/releases/tag/1.40.0.1613%2Bmaster
- Historical source tree: https://github.com/Illumina/canvas/tree/5d187fcaeff0a5edecbfd0bc6ac5038f6ec34e07

The correspondence between the historical release tag and source commit was verified using the upstream Git repository.

The historical licence and copyright notices are retained in `licenses/` and installed within the Nextflow container at `/usr/share/doc/canvas/`.

## Historical application source

The FlagUniqueKmers source is located in `Tools/FlagUniqueKmers/` within the historical Canvas source tree.

The directory contains:

- `Program.cs`
- `KmerChecker.cs`
- `CheckFlags.cs`
- `FlagUniqueKmers.csproj`
- `Properties/AssemblyInfo.cs`
- `packages.config`

Inspection of `Program.cs` confirms that normal execution invokes `KmerChecker.Main()` with the input and output FASTA paths.

The calls to the developer debugging functionality in `CheckFlags.cs` are commented out.

### Scientific implementation

The principal scientific implementation is contained in `KmerChecker.cs`.

The publicly available source implements:

- The fixed k-mer length of 35 bases.
- The maximum dictionary size of 400,000,000 entries.
- Forward and reverse complement k-mer encoding.
- Canonical k-mer selection.
- Handling of ambiguous and non-canonical nucleotide bases.
- Detection of repeated k-mers.
- Genome position bookkeeping.
- Multiple-pass processing to manage dictionary size.
- Uppercase and lowercase uniqueness marking.

The scientific implementation is retained unchanged, including the historical boundary handling and position bookkeeping behaviour.

### External FASTA functionality

The historical implementation imports the following namespaces:

```csharp
using Illumina.Common.FileSystem;
using Isas.SequencingFiles;
```

The normal execution path uses the following external types:

| Type           | Purpose                                   |
| -------------- | ----------------------------------------- |
| `FileLocation` | Input and output file path representation |
| `FastaReader`  | FASTA entry reading                       |
| `FastaWriter`  | FASTA entry writing                       |
| `GenericRead`  | Sequence name and base representation     |

The debugging implementation additionally calls `Illumina.Common.SequenceUtilities.GetReverseComplement()`.

This debugging functionality is not invoked during normal FlagUniqueKmers execution.

Searches of the historical Canvas source tree did not identify implementations of the imported external namespaces.

## External Illumina dependencies

The historical `FlagUniqueKmers.csproj` explicitly references the following Illumina packages.

| Package              | Version    |
| -------------------- | ---------- |
| Illumina.Common      | 6.2.0.419  |
| Isas.Framework       | 9.0.2.1010 |
| Isas.SequencingFiles | 7.1.4.436  |

The original release distribution contains the corresponding managed assemblies.

### Public package availability

Requests to the public NuGet flat-container API for the exact package names and versions returned HTTP 404 responses for all three packages.

The historical Canvas NuGet configuration also references Illumina Artifactory package sources.

The corresponding source repositories and applicable licence terms for these packages have not been identified.

These findings establish a limitation in publicly reproducible dependency restoration. They do not establish that the assemblies are proprietary or that redistribution is necessarily prohibited.

### Isas.Framework exclusion experiment

An experimental removal of `Isas.Framework.dll` from the reduced FlagUniqueKmers distribution was performed inside a disposable container.

The application failed during .NET dependency resolution because the assembly is explicitly declared in `FlagUniqueKmers.deps.json`.

The runtime reported:

```text
An assembly specified in the application dependencies manifest
(FlagUniqueKmers.deps.json) was not found:
  package: 'Isas.Framework', version: '9.0.2.1010'
  path: 'lib/netstandard1.5/Isas.Framework.dll'
```

The assembly and original dependency manifest are therefore retained without modification.

The experiment does not establish whether the scientific implementation directly exercises functionality provided by Isas.Framework.

## Container packaging

The original Canvas release archive is downloaded directly from the historical upstream release.

The reduced Nextflow container extracts only the FlagUniqueKmers distribution.

The following components are excluded:

- All other Canvas applications and associated files.
- The legacy libpng12 system package.
- `libFileCompression.so`.
- `FileCompression.dll`.

The compression libraries are excluded during archive extraction to prevent them from being retained in the resulting image layers.

The original FlagUniqueKmers executable assembly and retained dependency assemblies are used without modification.

The original dependency manifest and runtime configuration are also retained.

### Compression library exclusion

The historical distribution contains the following compression-related files:

- `libFileCompression.so`
- `FileCompression.dll`

The original dependency manifest declares `Isas.FileCompression` version 7.1.4.436 as a dependency of `Isas.SequencingFiles`.

The Isas.FileCompression package entry in the application target section contains no declared runtime assets.

Independent experiments were performed using the reduced container:

1. Remove `libFileCompression.so` only.
2. Remove both `libFileCompression.so` and `FileCompression.dll`.

Both experiments completed successfully and reproduced the expected synthetic k-mer uniqueness mask.

The original application dependency manifest remains unchanged.

The exclusion is validated for the tested uncompressed FASTA workflow. Support for compressed input and other untested execution paths is not established.

## Functional reproducibility

### Application binary preservation

SHA-256 checksums were generated for the FlagUniqueKmers distribution files in the original and initially reduced images.

The checksum inventories were identical.

The subsequent removal of the two compression libraries did not modify the retained application files.

### Scientific output comparison

The original and reduced distributions were executed using identical synthetic FASTA input.

| Container configuration                                 | Result           |
| ------------------------------------------------------- | ---------------- |
| Original full Canvas distribution                       | Reference output |
| Reduced FlagUniqueKmers distribution                    | Byte-identical   |
| Reduced distribution without native compression library | Byte-identical   |
| Reduced distribution without either compression library | Byte-identical   |

All four configurations generated the following k-mer mask MD5 checksum:

`2cfe558d7952378561a7e3bbae5bf352`

This checksum also matches the expected output of the existing KMERCREATE regression test.

Execution logs were excluded from byte-level output comparisons because they contain execution timestamps.

### Nextflow regression validation

The reduced image was rebuilt with both compression libraries excluded and tested using:

```bash
nf-test test \
    modules/local/kmercreate/tests/main.nf.test \
    --profile docker,test
```

All tests passed without modification of the expected outputs or test snapshots.

### Container size reduction

The following image sizes were reported by Docker after the initial reduction to FlagUniqueKmers.

| Image                         | Reported size |
| ----------------------------- | ------------- |
| Original full Canvas image    | 504 MB        |
| Reduced FlagUniqueKmers image | 266 MB        |

The initial reduction corresponds to approximately 47.2% of the original reported image size.

## Source build status

The historical FlagUniqueKmers source and project configuration are publicly available.

However, a complete source rebuild has not been attempted or demonstrated because the exact Illumina package dependencies could not be restored from the identified public NuGet endpoints.

No independently rebuilt FlagUniqueKmers application or complete corresponding-source archive is claimed.

The container instead packages the original historical binaries downloaded directly from the upstream release.

The public third-party managed dependencies have been verified independently against their exact NuGet package binaries, as documented in `THIRD_PARTY.md`.

## Review limitations

The following limitations remain:

- Corresponding source and licence terms for the three retained Illumina managed assemblies have not been established.
- A complete source rebuild has not been demonstrated.
- Full-genome mask generation using the final reduced container has not been independently repeated.
- Compression library exclusion has been validated for the tested uncompressed FASTA inputs, not every possible application execution path.
- The standalone full Canvas container is outside the scope of this reduction audit.
- Applicable corresponding-source delivery arrangements have not been established for public binary redistribution.

The reduced container is intended for local reproducibility workflows. Public redistribution remains deferred pending resolution of the outstanding licensing and corresponding-source questions.

## Validated container image

The reduced Nextflow container was rebuilt, functionally validated
and pushed to the private GitHub Container Registry.

- Image: `ghcr.io/elenapianfetti/canvas-nextflow:1.40.0.1613`
- Architecture: `linux/amd64`
- Validation date: 2026-12-09
- Registry visibility: private

### Immutable image reference

`ghcr.io/elenapianfetti/canvas-nextflow@sha256:2739abfc9497b7b772553f501faf9818cd184c155aa8667a44b7d1e833368ca4`

The image was subsequently rebuilt on 9 December 2026 following restoration of the original byte-identical third-party licensing files. All installed supplementary licensing files were verified against their historical source files or official licence reference copies. The applicable Nextflow module regression tests passed without snapshot updates. The recorded immutable image reference identifies this final validated build.

### Validation results

- Local and GHCR image IDs: identical.
- KMERCREATE regression tests: all passed.
- Expected application files: 11.
- Expected application licensing files: 9.
- Ubuntu source package inventory: 77 entries, unchanged.
- Compression libraries: absent.
- Full Canvas distribution: absent.
- Legacy libpng12 package: absent.

Public redistribution remains deferred pending resolution of
the outstanding licensing and corresponding-source questions.
