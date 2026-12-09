# Third-party software and licensing

## Scope

This document records the third-party software and licensing investigation performed for the reduced Canvas 1.40.0.1613 Nextflow container.

The standalone full Canvas distribution is outside the scope of this audit.

## Canvas

The historical Canvas release is distributed under the GNU General Public License version 3.

The original licence, copyright notices and upstream licensing statement are preserved in:

- `licenses/LICENSE.canvas.txt`
- `licenses/COPYRIGHT.canvas.txt`
- `licenses/README.upstream.md`

The retained FlagUniqueKmers application binaries are used without modification.

The container packaging excludes unrelated Canvas applications and two compression libraries that are unnecessary for the validated uncompressed FASTA processing workflow.

Historical Canvas source provenance and source availability limitations are documented in `SOURCE.md`.
The original Canvas copyright file also includes notices for zlib and the Accord.NET Framework, including the LGPL-2.1 licence applicable to the latter.

These upstream notices are preserved without modification. Their inclusion does not establish that all referenced components are present in the reduced FlagUniqueKmers distribution.

## Illumina managed dependencies

The following external Illumina managed assemblies are retained in the reduced distribution.

| Assembly                 | Package version | Licence status |
| ------------------------ | --------------- | -------------- |
| Illumina.Common.dll      | 6.2.0.419       | Unresolved     |
| Isas.Framework.dll       | 9.0.2.1010      | Unresolved     |
| Isas.SequencingFiles.dll | 7.1.4.436       | Unresolved     |

The assemblies originate from the historical Canvas release archive.

All three exact package versions were explicitly identified in the historical FlagUniqueKmers project configuration.

Requests for the corresponding public NuGet packages returned HTTP 404 responses.

The applicable licence terms and corresponding source implementations have not been identified.

The original assemblies are retained without modification. The original application dependency manifest is also preserved.

Public redistribution of these assemblies is deferred pending clarification of their licensing and corresponding-source availability.

### Excluded compression dependencies

The historical distribution includes:

- `FileCompression.dll`
- `libFileCompression.so`

The application dependency manifest declares Isas.FileCompression version 7.1.4.436 as a dependency of Isas.SequencingFiles.

Both compression files were excluded following successful synthetic functional validation and KMERCREATE regression testing.

They are excluded during archive extraction and are not intended to be included in the resulting reduced image layers.

The declared package dependency remains present in the unchanged application metadata.

## Public managed dependencies

The three remaining publicly available third-party managed assemblies were independently verified against their exact NuGet package versions.

SHA-256 checksums of the installed assemblies were compared with the assemblies extracted from the corresponding public NuGet packages.

All three comparisons established byte-identical binary provenance.

### Newtonsoft.Json

| Property         | Value                                      |
| ---------------- | ------------------------------------------ |
| Package          | Newtonsoft.Json                            |
| Version          | 9.0.1                                      |
| Target framework | netstandard1.0                             |
| Licence          | MIT                                        |
| Copyright        | 2007 James Newton-King                     |
| Release tag      | `9.0.1`                                    |
| Source commit    | `e5ac9a8473dfdefb8fe2cddae433a9aaa94a5b37` |

Upstream resources:

- Repository: https://github.com/JamesNK/Newtonsoft.Json
- Source: https://github.com/JamesNK/Newtonsoft.Json/tree/e5ac9a8473dfdefb8fe2cddae433a9aaa94a5b37
- NuGet package: https://www.nuget.org/packages/Newtonsoft.Json/9.0.1

The installed `Newtonsoft.Json.dll` matches the binary distributed in the `lib/netstandard1.0/` directory of the exact NuGet package.

Verified SHA-256:

```text
5d96ee51b2aff592039eebc2ed203d9f55fddf9c0882fb34d3f0e078374954a5
```

The historical MIT licence was retrieved from `LICENSE.md` at release tag `9.0.1`.

The original licence and copyright notice are preserved in:

`licenses/LICENSE.newtonsoft-json.txt`

### Nito.ArraySegments

| Property         | Value                                      |
| ---------------- | ------------------------------------------ |
| Package          | Nito.ArraySegments                         |
| Version          | 2.0.3                                      |
| Target framework | netstandard2.0                             |
| Licence          | MIT                                        |
| Copyright        | 2014 StephenCleary                         |
| Release tag      | `v2.0.3`                                   |
| Source commit    | `4c11c1e2a4e5936fcfbc6737dcc14ca2d720bfb2` |

Upstream resources:

- Repository: https://github.com/StephenCleary/ArraySegments
- Source: https://github.com/StephenCleary/ArraySegments/tree/4c11c1e2a4e5936fcfbc6737dcc14ca2d720bfb2
- NuGet package: https://www.nuget.org/packages/Nito.ArraySegments/2.0.3

The installed `Nito.ArraySegments.dll` matches the binary distributed in the `lib/netstandard2.0/` directory of the exact NuGet package.

Verified SHA-256:

```text
842a4ce963ac22fe76cb6860be14e7920e4c8a7b3904b0d74876c4ea4c65b091
```

The historical MIT licence was retrieved from `LICENSE` at release tag `v2.0.3`.

The historical repository filename inventory identified no additional licence or copyright files.

The original licence and copyright notice are preserved in:

`licenses/LICENSE.nito-arraysegments.txt`

### protobuf-net

| Property                   | Value                                      |
| -------------------------- | ------------------------------------------ |
| Package                    | protobuf-net                               |
| Version                    | 2.3.7                                      |
| Target framework           | netstandard2.0                             |
| Licence                    | Apache-2.0                                 |
| Copyright                  | 2008 Marc Gravell                          |
| Historical source revision | `3b750a101a8c8cfb4600e8aecd24932415d0eb0c` |
| Source revision date       | 15 February 2018                           |

Upstream resources:

- Repository: https://github.com/protobuf-net/protobuf-net
- Historical source: https://github.com/protobuf-net/protobuf-net/tree/3b750a101a8c8cfb4600e8aecd24932415d0eb0c
- NuGet package: https://www.nuget.org/packages/protobuf-net/2.3.7

The installed `protobuf-net.dll` matches the binary distributed in the `lib/netstandard2.0/` directory of the exact NuGet package.

Verified SHA-256:

```text
8b9b0cc5f8664a3a38e10e0c5f1a0053822608f44f3090d6201595d4c73eba53
```

The identified historical source revision explicitly declares version 2.3.7 in:

- `docs/releasenotes.md`
- `src/Directory.build.props`

The original historical licence was retrieved from `Licence.txt`.

The file was identical to the licence at the historical revision `6ffb0848622705d13dabfdf079c1d92b4010fa68`, dated 6 November 2008.

The original licence includes an acknowledgement of Google's Protocol Buffers technology and references its BSD licence.

The historical licence and copyright notice are preserved in:

`licenses/LICENSE.protobuf-net.txt`

The complete Apache-2.0 licence is additionally provided in:

`licenses/LICENSE.apache-2.0.txt`

Additional licensing files were identified in historical source directories associated with development tools, testing packages and website dependencies.

Their presence in the source repository does not establish incorporation into the distributed protobuf-net assembly. An exhaustive audit of embedded third-party code has not been performed.

No matching historical release tag was identified. The recorded source revision is consistent with the distributed package version, but the exact compilation commit has not been independently established.

## Microsoft .NET Core runtime

The container retains the historical Microsoft .NET Core 2.0.9 Linux x64 runtime without modification.

The original runtime licence and third-party notice files are preserved at:

- `/opt/dotnet/LICENSE.txt`
- `/opt/dotnet/ThirdPartyNotices.txt`

### Runtime licence verification

The installed runtime licensing files were compared against those used in the audited CreateGenomeSizeFile container.

Both SHA-256 checksums were identical.

| File                  | SHA-256                                                            |
| --------------------- | ------------------------------------------------------------------ |
| LICENSE.txt           | `9d32889a96a7106bb5da8e8395531fc2889c5c20c00f8442d884ad8f2c04998c` |
| ThirdPartyNotices.txt | `f2bf25b065081ac1f0b43c2405f8aa4b53db270f71fd428555b98ac0845ff8ed` |

The previous CreateGenomeSizeFile investigation established that these licensing files match the corresponding historical Core-Setup licensing resources.

The detailed runtime licensing assessment is provided in:

[CreateGenomeSizeFile third-party licensing documentation](../create-genome-size/THIRD_PARTY.md).

### Supplementary historical notices

The following supplementary files collected during the CreateGenomeSizeFile investigation are also retained in the Canvas licensing directory:

- `licenses/THIRD-PARTY-NOTICES.coreclr.txt`
- `licenses/THIRD-PARTY-NOTICES.corefx.txt`
- `licenses/LICENSE.apache-2.0.txt`

These files preserve additional historical third-party attributions as a precaution.

The exact CoreCLR and CoreFX build revisions incorporated into the distributed runtime have not been independently established.

Matching runtime licence checksums establish equivalence of the licensing files, not necessarily byte-level identity of every installed runtime binary.

The limitations of the previous runtime licensing investigation remain applicable.

## Ubuntu system packages

The reduced Nextflow Dockerfile uses Ubuntu 18.04 and installs additional Ubuntu packages without modifying their source code.

The file `ubuntu-sources.tsv` records the source package names and corresponding source versions associated with the audited reduced container.

The inventory contains 77 distinct source package/version pairs.

The inventory was compared against that of the reduced CreateGenomeSizeFile container and was identical.

Every installed Ubuntu binary package was checked for an accessible copyright file under `/usr/share/doc/`.

No missing copyright files were reported.

Ubuntu system packages remain subject to their respective licences.

Source package inventories and retained copyright notices are not substitutes for providing corresponding source where required.

The availability of every exact Ubuntu source package version has not been independently established.

Licence-appropriate corresponding-source delivery arrangements must be established before public binary redistribution.

Ubuntu source resources include:

- https://launchpad.net/ubuntu/+source
- https://archive.ubuntu.com/ubuntu/

## Licensing file inventory

The reduced Nextflow container includes the following application and supplementary licensing files under `/usr/share/doc/canvas/`:

| File                            | Purpose                                              |
| ------------------------------- | ---------------------------------------------------- |
| COPYRIGHT.canvas.txt            | Historical Canvas copyright and third-party notices  |
| LICENSE.canvas.txt              | Historical Canvas GPL licence                        |
| README.upstream.md              | Historical upstream licensing statement              |
| LICENSE.newtonsoft-json.txt     | Newtonsoft.Json MIT licence                          |
| LICENSE.nito-arraysegments.txt  | Nito.ArraySegments MIT licence                       |
| LICENSE.protobuf-net.txt        | Historical protobuf-net licence and acknowledgements |
| LICENSE.apache-2.0.txt          | Complete Apache-2.0 licence                          |
| THIRD-PARTY-NOTICES.coreclr.txt | Supplementary historical CoreCLR notices             |
| THIRD-PARTY-NOTICES.corefx.txt  | Supplementary historical CoreFX notices              |

The original .NET runtime licensing files remain separately installed under `/opt/dotnet/`.

## Redistribution status

The following investigations have been completed:

- Reduction of the original Canvas distribution to FlagUniqueKmers.
- Exclusion and functional validation of the two compression libraries.
- Investigation of the retained Illumina managed dependencies.
- Verification of public NuGet dependency binary provenance.
- Collection of historical public dependency licences.
- Verification of the original runtime licensing checksums.
- Ubuntu source package inventory and copyright-file presence checks.

The following limitations remain:

- Licence terms and corresponding source for the three retained Illumina managed assemblies are unresolved.
- A complete source rebuild of the historical FlagUniqueKmers application has not been demonstrated.
- The exact protobuf-net compilation commit has not been independently established.
- The exact incorporated CoreCLR and CoreFX source revisions remain unresolved.
- An exhaustive audit of embedded third-party code has not been performed.
- Applicable corresponding-source delivery arrangements for Ubuntu and other covered components have not been established.

The Dockerfile supports local builds from historical upstream downloads.

Public redistribution of the prebuilt image remains deferred pending resolution of the outstanding licensing and corresponding-source questions.

The licensing documentation does not constitute a legal determination of redistribution compliance.
