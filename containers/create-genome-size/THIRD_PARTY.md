# Third-party software and licences

The CreateGenomeSizeFile container redistributes historical Illumina Pisces application binaries, third-party managed assemblies, the Microsoft .NET Core runtime and Ubuntu system packages.

The container packaging does not alter the applicable upstream software licences.

## Software inventory

| Component                            | Version     | Licence                                 |
| ------------------------------------ | ----------- | --------------------------------------- |
| Illumina Pisces CreateGenomeSizeFile | 5.2.10.49   | GPL-3.0-or-later                        |
| MathNet.Numerics                     | 4.5.1       | MIT                                     |
| Newtonsoft.Json                      | 9.0.2-beta2 | MIT                                     |
| Microsoft .NET Core runtime          | 2.0.9       | MIT and additional third-party licences |
| Ubuntu                               | 18.04       | Multiple                                |

## Pisces CreateGenomeSizeFile

- Upstream project: https://github.com/Illumina/Pisces
- Release tag: `v5.2.10.49`
- Source commit: `be8830fbffc15425335e42bcdb016328bf1fe484`
- Copyright holder: Illumina
- Licence: GPL-3.0-or-later

The historical licence and copyright notices are retained in:

- `licenses/LICENSE.pisces.txt`
- `licenses/COPYRIGHT.pisces.txt`

These files are installed within the container at `/usr/share/doc/pisces/`.

Source provenance, source archive preparation and functional reproducibility validation are documented in `SOURCE.md`.

The original managed application binaries are redistributed without modification. The native compression library `libFileCompression.so` is excluded during container construction.

## MathNet.Numerics

| Property      | Value                                      |
| ------------- | ------------------------------------------ |
| Package       | MathNet.Numerics                           |
| Version       | 4.5.1                                      |
| Assembly      | `MathNet.Numerics.dll`                     |
| Licence       | MIT                                        |
| Copyright     | Copyright (c) 2002-2018 Math.NET           |
| Release tag   | `v4.5.1`                                   |
| Source commit | `ed599334d76c33468510892e1f7fca545717b345` |

### Upstream resources

- Project: https://numerics.mathdotnet.com/
- Repository: https://github.com/mathnet/mathnet-numerics
- Historical source: https://github.com/mathnet/mathnet-numerics/tree/ed599334d76c33468510892e1f7fca545717b345
- NuGet package: https://www.nuget.org/packages/MathNet.Numerics/4.5.1

### Binary provenance

The assembly distributed with the historical CreateGenomeSizeFile release was compared against the assembly restored from the MathNet.Numerics 4.5.1 NuGet package.

The assemblies were byte-identical.

SHA-256:

`e6d2487817d5a8c5c21adc07a253603c5006c109eb9a64bf85c95b4a535ad433`

### Licence notice

The complete historical MIT licence and copyright notice were retrieved from `LICENSE.md` at the verified upstream release commit.

The notice is retained in `licenses/LICENSE.mathnet-numerics.txt` and installed within the container at:

`/usr/share/doc/pisces/LICENSE.mathnet-numerics.txt`

The assembly is redistributed without modification.

## Newtonsoft.Json

| Property                | Value                                      |
| ----------------------- | ------------------------------------------ |
| Package                 | Newtonsoft.Json                            |
| Version                 | 9.0.2-beta2                                |
| Assembly                | `Newtonsoft.Json.dll`                      |
| Embedded version        | `9.0.2.20519`                              |
| Licence                 | MIT                                        |
| Copyright               | Copyright (c) 2007 James Newton-King       |
| Candidate source commit | `e1ec6e9a18920f1981eb0213a7c44516de6fbe38` |

### Upstream resources

- Project: https://www.newtonsoft.com/json
- Repository: https://github.com/JamesNK/Newtonsoft.Json
- Candidate historical source: https://github.com/JamesNK/Newtonsoft.Json/tree/e1ec6e9a18920f1981eb0213a7c44516de6fbe38
- NuGet package: https://www.nuget.org/packages/Newtonsoft.Json/9.0.2-beta2

### Binary provenance

The assembly distributed with the historical CreateGenomeSizeFile release was compared against the assembly restored from the Newtonsoft.Json 9.0.2-beta2 NuGet package.

The assemblies were byte-identical.

SHA-256:

`a69af56ca6a5349a63afc669b106160309e358942a07ab6199e9fe9282a13a62`

Inspection of the historical assembly confirmed the embedded version strings `9.0.2-beta2` and `9.0.2.20519`.

### Historical source identification

No dedicated upstream Git tag for version 9.0.2-beta2 was identified.

The upstream commit history contains the following relevant commits, both dated 19 January 2017:

- `b35988c31fdc158ba2b707a7360484bb2fcda651`: updates the NuGet pre-release version from beta1 to beta2.
- `e1ec6e9a18920f1981eb0213a7c44516de6fbe38`: subsequent build commit containing XML documentation corrections.

The latter commit is considered a likely source revision for the historical NuGet package.

The exact correspondence between this source commit and the distributed assembly has not been conclusively established. No embedded Git revision was identified, and deterministic binary reproduction was not attempted.

### Licence notice

The historical MIT licence was retrieved from `LICENSE.md` at the candidate source commit.

The licence was verified to be identical to the licence present in the preceding tagged release, 9.0.1.

The notice is retained in `licenses/LICENSE.newtonsoft-json.txt` and installed within the container at:

`/usr/share/doc/pisces/LICENSE.newtonsoft-json.txt`

The assembly is redistributed without modification.

## Microsoft .NET Core runtime

The unmodified Linux x64 runtime 2.0.9 is installed under `/opt/dotnet/`. Its primary licence is MIT (Copyright (c) 2015 .NET Foundation). The validation SDK is not included in the production image.

The embedded `.version` file identifies Core-Setup commit `1632fa1589b0eee3277a8841ce1770e554ece037`, matching release tag `v2.0.9`.

- Historical source: https://github.com/dotnet/core-setup/tree/1632fa1589b0eee3277a8841ce1770e554ece037
- Runtime downloads: https://dotnet.microsoft.com/en-us/download/dotnet/2.0

The original runtime notices remain in place. Their recorded SHA-256 checksums are:

| File                                | SHA-256                                                            |
| ----------------------------------- | ------------------------------------------------------------------ |
| `/opt/dotnet/LICENSE.txt`           | `9d32889a96a7106bb5da8e8395531fc2889c5c20c00f8442d884ad8f2c04998c` |
| `/opt/dotnet/ThirdPartyNotices.txt` | `f2bf25b065081ac1f0b43c2405f8aa4b53db270f71fd428555b98ac0845ff8ed` |

### Runtime component source provenance

The historical Core-Setup dependency configuration identifies the following runtime component package versions:

| Component                           | Version                  |
| ----------------------------------- | ------------------------ |
| Core-Setup                          | 2.0.9                    |
| CoreCLR                             | 2.0.8                    |
| Microsoft.Private.CoreFx.NETCoreApp | 4.4.4-servicing-26614-01 |
| Microsoft.NETCore.Platforms         | 2.0.2                    |
| NETStandard.Library                 | 2.0.3                    |

The upstream CoreCLR release tag `v2.0.8` resolves to commit `a536e7eec55c538c94639cefe295aa672996bf9b`.

Historical CoreCLR release source:

https://github.com/dotnet/coreclr/tree/a536e7eec55c538c94639cefe295aa672996bf9b

The Core-Setup dependency configuration references the following commits in the `dotnet/versions` repository:

| Component | Dependency metadata revision               |
| --------- | ------------------------------------------ |
| CoreCLR   | `bf7e5dc53ea4dc9d7bcfcb1122af6d3b08441fac` |
| CoreFX    | `1329252b9b4e7b5baa657c52feca3cb9253281b7` |

These are dependency metadata revisions rather than component source commits.

The historical component build metadata could not be retrieved, and the installed runtime does not contain the `Microsoft.NETCore.App.versions.txt` file generated by the historical packaging project.

Consequently, the exact CoreCLR and CoreFX source revisions incorporated into the distributed runtime have not been independently established.

### Historical licence verification

The installed runtime licence and third-party notice files were compared against the licensing resources in the verified Core-Setup source revision.

The following files were byte-identical:

| Installed runtime file              | Historical upstream file          |
| ----------------------------------- | --------------------------------- |
| `/opt/dotnet/LICENSE.txt`           | `resources/LICENSE-MIT.txt`       |
| `/opt/dotnet/ThirdPartyNotices.txt` | `resources/ThirdPartyNotices.txt` |

Both original files are retained unchanged in the container.

### Supplementary CoreCLR third-party notices

The third-party notice file from the historical CoreCLR release v2.0.8 was reviewed and retained as supplementary licensing documentation.

The file was retrieved from `THIRD-PARTY-NOTICES.TXT` at upstream commit `a536e7eec55c538c94639cefe295aa672996bf9b`.

The additional notices cover:

- RFC 3492 punycode implementation.
- UUID and GUID algorithms.
- RFC 4122 UUID implementation.
- LLVM Compiler Infrastructure.
- Bit Twiddling Hacks by Sean Eron Anderson.
- Algorithms by Bob Jenkins.
- Code by Greg Parker.

The complete original notice file is retained in `licenses/THIRD-PARTY-NOTICES.coreclr.txt` and installed within the container at `/usr/share/doc/pisces/`.

The supplementary notices are included as a precaution based on the historical CoreCLR package version declared by Core-Setup.

The exact CoreCLR build revision incorporated into the distributed runtime has not been independently established.

### Supplementary CoreFX third-party notices

The third-party notice file from the historical CoreFX release v2.0.8 was reviewed and retained as supplementary licensing documentation.

The upstream release tag resolves to commit `454cf1856cabdd56269c8c978c9f8b3dcec7a553`.

Historical source:

https://github.com/dotnet/corefx/tree/454cf1856cabdd56269c8c978c9f8b3dcec7a553

The historical notice file includes attributions and licence terms for:

- Slicing-by-8.
- Unicode data.
- zlib.
- Mono.
- International Organization for Standardization.
- Intel.
- Xamarin and Novell.
- W3C.
- Bit Twiddling Hacks.

The complete original notice file is retained in `licenses/THIRD-PARTY-NOTICES.corefx.txt` and installed within the container at `/usr/share/doc/pisces/`.

The supplementary notices are included as a precaution. The exact correspondence between this CoreFX source revision and the runtime package version `4.4.4-servicing-26614-01` has not been independently established.

### Native compression dependencies

Inspection of the dynamic library dependencies of `System.IO.Compression.Native.so` confirmed linkage against Ubuntu-provided zlib, GCC runtime libraries and glibc.

These system libraries are covered separately by the Ubuntu system package inventory and licensing review.

The Microsoft native compression library is retained without modification. It is distinct from the Illumina native compression library `libFileCompression.so`, which is excluded from the CreateGenomeSizeFile distribution during container construction.

No standalone libuv or C++ REST SDK libraries were identified during the runtime filename inventory. This does not exclude the presence of embedded or statically linked implementations.

### Runtime licensing review

The original Microsoft runtime licence and third-party notices have been preserved without modification.

Supplementary third-party notices from the historical CoreCLR and CoreFX v2.0.8 releases are also retained.

Inspection of the historical CoreFX CRC32 implementation identified the Intel Slicing-by-8 copyright attribution and BSD licence reference.

The managed CRC32 implementation is conditionally compiled. The historical source indicates that CoreFX uses the native zlib implementation. Inspection of the distributed native compression library confirmed dynamic linkage against Ubuntu's zlib library.

The identified historical Intel notices are retained as part of the supplementary CoreFX licensing documentation.

Neither standalone libuv nor C++ REST SDK libraries were identified in the runtime filesystem inventory or dependency manifest.

The original upstream attributions for these components are retained. The exact libuv version and applicability of its additional BSD and ISC notices remain unresolved. The complete Apache 2.0 licence is additionally provided in `licenses/LICENSE.apache-2.0.txt` as a precaution.

The presence of embedded or statically linked implementations has not been conclusively excluded.

### Review limitations

The runtime licensing review establishes the provenance and preservation of the original licensing resources and supplements them with notices from relevant historical upstream releases.

The following limitations remain:

- The exact incorporated CoreCLR and CoreFX build revisions have not been independently established.
- The precise compile-time configuration of the historical runtime has not been reconstructed.
- The applicability of every notice in the general runtime attribution file has not been independently established.
- An exhaustive audit of embedded third-party implementations has not been performed.

The historical runtime is redistributed without modification. The validation SDK is not included in the production container.

## Ubuntu system packages

Both Dockerfiles use the official Ubuntu 18.04 base image and install additional Ubuntu packages without modifying their source code.

The reduced Nextflow image was inventoried after native Illumina library exclusion. The supplied inventory, `genomesize-ubuntu-sources.tsv`, records 77 distinct source package/version pairs (two tab-separated columns, without a header). All installed packages were reported to have accessible copyright files under `/usr/share/doc/`, including files reached through symbolic links.

Ubuntu package licences remain applicable to binary redistribution. The inventory and retained notices are not a substitute for providing corresponding source where required. Refresh the inventory for the final image and establish a licence-appropriate source delivery mechanism for the exact redistributed package versions before public binary publication. Ubuntu source references can be researched through https://launchpad.net/ubuntu/+source and https://archive.ubuntu.com/ubuntu/; availability of each exact source version has not been verified.

The base image and runtime are historical and no longer suitable as a general-purpose supported environment. Use them only for the intended reproducibility workflow.

## Redistribution status

The Pisces source build, synthetic functional comparisons, managed dependency provenance and historical notice collection have been completed as documented. The runtime review is limited as described above.

The Dockerfiles are intended for local builds from upstream downloads. Public binary publication remains deferred until the applicable corresponding-source materials and delivery arrangements are established, including Ubuntu packages and the unresolved dependency questions described in `SOURCE.md`. The final image must be rebuilt, checked and regression-tested before publication.
