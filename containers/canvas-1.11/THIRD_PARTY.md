# Third-party software and licensing

## Scope

This document records the third-party software and licensing investigation performed for the reduced Canvas 1.11.0 Nextflow container.

The audit covers the original historical FlagUniqueKmers application, the locally generated reproduction variant and the retained runtime dependencies.

The standalone container is outside the scope of this audit.

## Canvas

The historical Canvas v1.11.0 release is distributed under the GNU General Public License version 3.

The original licence, copyright notices and upstream licensing statement are preserved in:

- `licenses/LICENSE.canvas.txt`
- `licenses/COPYRIGHT.canvas.txt`
- `licenses/README.upstream.md`

The original FlagUniqueKmers executable is retained without modification.

The reproduction variant is generated during container construction using the local Mono.Cecil patching utilities.

The modified application remains subject to the applicable GPLv3 terms.

The original upstream copyright and licensing notices are preserved for both application variants.

The upstream copyright file also includes notices relating to zlib. These notices are retained without modification. Their inclusion does not establish that every referenced upstream component is present in the reduced application distribution.

Historical source provenance and source availability limitations are documented in `SOURCE.md`.

The dated modification notices and descriptions of the applied patches are provided in `MODIFICATIONS.md`.

## Illumina managed dependencies

The following historical Illumina managed assemblies are retained in both application distributions.

| Assembly            | Package              | Package version | Licence status |
| ------------------- | -------------------- | --------------- | -------------- |
| IlluminaCommon.dll  | IlluminaCommon       | 1.5.0           | Unresolved     |
| Isas.Shared.dll     | Isas.Shared          | 2.12.0          | Unresolved     |
| SequencingFiles.dll | Isas.SequencingFiles | 2.12.0          | Unresolved     |

The assemblies originate from the historical Canvas release archive.

All three exact package versions were identified in the historical FlagUniqueKmers project configuration.

The corresponding assembly references identify the following target frameworks:

- IlluminaCommon: net40
- Isas.Shared: net451
- Isas.SequencingFiles: net451

Requests for the corresponding public NuGet packages returned HTTP 404 responses.

The applicable licence terms and complete corresponding source implementations have not been established.

The original assemblies are retained without modification in both application distributions.

Public redistribution of these assemblies is deferred pending clarification of their licensing and corresponding-source availability.

## Public managed dependencies

The two publicly available third-party managed assemblies were independently verified against their exact NuGet package versions.

SHA-256 checksums of the installed assemblies were compared with the assemblies extracted from the corresponding public NuGet packages.

Both comparisons established byte-identical binary provenance.

The managed dependencies are retained without modification in both the original and modified application distributions.

### Newtonsoft.Json

| Property         | Value                                      |
| ---------------- | ------------------------------------------ |
| Package          | Newtonsoft.Json                            |
| Version          | 8.0.3                                      |
| Assembly version | 8.0.0.0                                    |
| Target framework | net45                                      |
| Licence          | MIT                                        |
| Copyright        | 2007 James Newton-King                     |
| Release tag      | `8.0.3`                                    |
| Source commit    | `310769995af0078fbc6eed4886de32e46f2d6acc` |

Upstream resources:

- Repository: https://github.com/JamesNK/Newtonsoft.Json
- Source: https://github.com/JamesNK/Newtonsoft.Json/tree/310769995af0078fbc6eed4886de32e46f2d6acc
- NuGet package: https://www.nuget.org/packages/Newtonsoft.Json/8.0.3

The installed `Newtonsoft.Json.dll` matches the binary distributed in the `lib/net45/` directory of the exact NuGet package.

Verified SHA-256:

```text
df8ec2e0245829ddec5b79f1918c3ae3a3fa540a5a0e3c410e2b6ef0bebc7927
```

The historical MIT licence was retrieved from `LICENSE.md` at release tag `8.0.3`.

Additional licence files were identified under the historical `Doc/` and `Tools/7-zip/` source directories.

Their presence in the repository does not establish incorporation of the associated components into the distributed Newtonsoft.Json assembly.

The original licence and copyright notice are preserved in:

`licenses/LICENSE.newtonsoft-json.txt`

### protobuf-net

| Property                   | Value                                      |
| -------------------------- | ------------------------------------------ |
| Package                    | protobuf-net                               |
| Version                    | 2.0.0.668                                  |
| Assembly version           | 2.0.0.668                                  |
| Target framework           | net40                                      |
| Licence                    | Apache-2.0                                 |
| Copyright                  | 2008 Marc Gravell                          |
| Historical source revision | `5e0a138e0e7248d31bed9a2952245c001c74f2bc` |
| Source revision date       | 30 September 2013                          |

Upstream resources:

- Repository: https://github.com/protobuf-net/protobuf-net
- Historical source: https://github.com/protobuf-net/protobuf-net/tree/5e0a138e0e7248d31bed9a2952245c001c74f2bc
- NuGet package: https://www.nuget.org/packages/protobuf-net/2.0.0.668

The historical NuGet metadata references the original Google Code project and licence location.

The historical source is available through the subsequent Git repository.

The installed `protobuf-net.dll` matches the binary distributed in the `lib/net40/` directory of the exact NuGet package.

Verified SHA-256:

```text
66653d787ab796a55c55afdfa35d2fd9ad78c89bbd51e0d01965214399fa56b6
```

The identified historical source revision explicitly declares version 2.0.0.668 in:

- `Nuget/protobuf-net.nuspec`
- `precompile/Properties/AssemblyInfo.cs`
- `protobuf-net/Properties/AssemblyInfo.cs`

The historical source revision also contains the corresponding release notes in its NuGet package configuration.

The original licence was retrieved from `Licence.txt`.

The historical licence was compared against the licence associated with the protobuf-net 2.3.7 source revision used during the Canvas 1.40 investigation.

The two historical licence files were identical.

The original licence includes an acknowledgement of Google's Protocol Buffers technology and references its BSD licence.

The historical licence and copyright notice are preserved in:

`licenses/LICENSE.protobuf-net.txt`

The complete Apache-2.0 licence is additionally provided in:

`licenses/LICENSE.apache-2.0.txt`

Additional licensing files were identified in the historical source directories associated with development tools and testing packages.

Their presence in the source repository does not establish incorporation into the distributed protobuf-net assembly.

An exhaustive audit of embedded third-party code has not been performed.

No matching historical release tag was identified. The recorded source revision is consistent with the distributed package version, but the exact compilation commit has not been independently established.

## Mono runtime

The container uses the Ubuntu-packaged Mono runtime and libraries.

| Property                      | Value        |
| ----------------------------- | ------------ |
| Runtime version               | 6.14.1       |
| Ubuntu source package         | mono         |
| Ubuntu source package version | 6.14.1+ds2-2 |
| Runtime architecture          | amd64        |

The following Mono binary packages are retained in the final runtime image:

- `mono-runtime`
- `mono-libraries`

Both packages originate from the same Ubuntu source package and version.

The `mono-devel` package is used during container construction but is excluded from the final runtime image.

The installed Mono libraries are retained as distributed by Ubuntu rather than individually removed or modified.

### Mono licensing

The Ubuntu Mono packages include a Debian-format copyright file identifying upstream components, copyright holders and applicable licences.

The original copyright documentation remains installed at:

- `/usr/share/doc/mono-runtime/copyright`
- `/usr/share/doc/mono-libraries/copyright`

The two copyright files were verified to be byte-identical.

Verified SHA-256:

```text
350409af02f8c66b5f88749a78551408f69254f300f89c457424d0b1df5082e6
```

An additional byte-identical copy is preserved in:

`licenses/COPYRIGHT.mono.txt`

The Mono source package copyright documentation contains multiple licence declarations, including:

- Expat (MIT)
- Apache-2.0
- BSD-3-clause
- GPL-2 and GPL-2+
- GPL-3+
- MPL-1.1
- Ms-PL
- ISC
- OpenSSL and SSLeay
- zlib-related licences
- Additional component-specific terms and licence combinations

The complete copyright file is authoritative for the recorded source package licensing declarations.

The presence of these declarations in the source package documentation does not establish that every referenced source component is incorporated into the final runtime image.

The Mono distribution is therefore not characterised as being subject exclusively to a single permissive licence.

### Mono source availability

The exact Ubuntu source package identity was established from installed package metadata.

Relevant source resources include:

- https://launchpad.net/ubuntu/+source/mono
- https://archive.ubuntu.com/ubuntu/
- http://download.mono-project.com/sources/mono/

The complete Ubuntu source archive for version `6.14.1+ds2-2` has not been independently retrieved or rebuilt.

The Ubuntu source package identity and supplied copyright documentation do not constitute a complete corresponding-source delivery mechanism.

Applicable corresponding-source obligations remain subject to further assessment before public redistribution.

## Mono.Cecil

Mono.Cecil is used by the local patching utilities to generate the historical FlagUniqueKmers reproduction executable.

The patching utilities reference the following assembly:

`/usr/lib/mono/gac/Mono.Cecil/0.11.1.0__0738eb9f132ed756/Mono.Cecil.dll`

Although the compiled patching utilities are excluded from the runtime image, Mono.Cecil remains present as part of the retained Ubuntu `mono-libraries` package.

The runtime image contains:

| Assembly version | Providing package |
| ---------------- | ----------------- |
| 0.9.5.0          | mono-libraries    |
| 0.11.1.0         | mono-libraries    |

Assembly version 0.11.1.0 is used during container construction.

The legacy assembly version 0.9.5.0 is retained as part of the Ubuntu package and is not used by the local patching procedure.

### Mono.Cecil licensing

The Ubuntu Mono copyright documentation includes the following source component declarations:

| Source component                                | Declared licence |
| ----------------------------------------------- | ---------------- |
| `external/cecil/`                               | Expat            |
| `external/cecil/symbols/pdb/Microsoft.Cci.Pdb/` | Ms-PL            |

The Mono.Cecil copyright declaration identifies Ximian, Motus Technologies, Novell, Jb Evain and Juerg Billeter.

The Microsoft PDB source component carries a separate Microsoft copyright declaration.

These notices are preserved through the original Ubuntu package copyright documentation and the additional copy in `licenses/COPYRIGHT.mono.txt`.

The source package copyright documentation also references `external/cecil-legacy/` among its source archive exclusions.

The separately incorporated source revision and complete component-specific licensing provenance of the legacy Mono.Cecil 0.9.5.0 assembly have not been independently established.

The exact incorporated upstream source revisions of the two Mono.Cecil assemblies have not been independently verified.

Both assemblies are retained without modification as part of the Ubuntu package.

No standalone Mono.Cecil NuGet package is downloaded during container construction.

## Local patching utilities

The following source files are maintained in this repository:

- `bin/patches/patchKmerLimit.cs`
- `bin/patches/patchBookkeeping.cs`

The utilities are compiled during the temporary build stage using Mono.Cecil.

They are used to modify the original historical FlagUniqueKmers application assembly.

The compiled patching utility executables are not copied into the final runtime image.

The generated modified FlagUniqueKmers executable remains subject to the applicable upstream GPLv3 terms.

The repository's licensing of independently authored pipeline code does not replace the applicable licensing terms of the modified historical application or its third-party dependencies.

The modification history and build procedure are documented in `MODIFICATIONS.md` and `BUILD.md`.

## Ubuntu system packages

The reduced Nextflow Dockerfile uses Ubuntu 26.04 and installs additional Ubuntu packages without modifying their source code.

The file `ubuntu-sources.tsv` records the source package names and corresponding source versions associated with the audited reduced runtime container.

The inventory contains 94 distinct source package/version pairs.

The inventory explicitly excludes known but uninstalled packages.

Every installed Ubuntu binary package in the reduced runtime image was checked for an accessible copyright file under `/usr/share/doc/`.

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

| File                        | Purpose                                              |
| --------------------------- | ---------------------------------------------------- |
| COPYRIGHT.canvas.txt        | Historical Canvas copyright and third-party notices  |
| LICENSE.canvas.txt          | Historical Canvas GPL licence                        |
| README.upstream.md          | Historical upstream licensing statement              |
| LICENSE.newtonsoft-json.txt | Newtonsoft.Json MIT licence                          |
| LICENSE.protobuf-net.txt    | Historical protobuf-net licence and acknowledgements |
| LICENSE.apache-2.0.txt      | Complete Apache-2.0 licence                          |
| COPYRIGHT.mono.txt          | Ubuntu Mono copyright and licensing documentation    |

The modification notice is additionally installed at:

`/usr/share/doc/canvas/MODIFICATIONS.md`

The original Ubuntu package copyright documentation remains installed separately under `/usr/share/doc/`.

## Redistribution status

The following investigations have been completed:

- Separation of the build-time and runtime environments.
- Verification of original and modified application binary preservation.
- Synthetic functional validation of both legacy execution modes.
- Investigation of historical Illumina managed dependency availability.
- Verification of public NuGet dependency binary provenance.
- Collection of historical public dependency licences.
- Identification of the retained Ubuntu Mono packages and their source package.
- Inspection and preservation of the Ubuntu Mono copyright documentation.
- Identification of the retained Mono.Cecil assemblies.
- Documentation of the locally applied binary modifications.
- Ubuntu source package inventory and copyright-file presence checks.

The following limitations remain:

- Licence terms and corresponding source for the three retained Illumina managed assemblies are unresolved.
- A complete source rebuild of the historical FlagUniqueKmers application has not been demonstrated.
- A complete corresponding-source distribution for the modified FlagUniqueKmers application has not been prepared.
- The exact protobuf-net compilation commit has not been independently established.
- The exact incorporated Mono.Cecil source revisions have not been independently established.
- An exhaustive audit of embedded third-party code has not been performed.
- Applicable corresponding-source delivery arrangements for Mono, Ubuntu and other covered components have not been established.

The Dockerfile supports local builds from historical upstream downloads and locally maintained patching source code.

Public redistribution of the prebuilt image remains deferred pending resolution of the outstanding licensing and corresponding-source questions.

The licensing documentation does not constitute a legal determination of redistribution compliance.
