# Historical source build validation

## Purpose

This document describes the procedure used to rebuild Illumina Pisces CreateGenomeSizeFile version 5.2.10.49 from its historical source code.

The objectives are to:

- Verify the availability of the historical source code and build configuration.
- Establish that the required managed dependencies remain publicly available.
- Demonstrate successful compilation without the native FileCompression binaries.
- Confirm functional equivalence between the historical and rebuilt applications.

The rebuilt application is used exclusively for source build and reproducibility validation. The production container continues to use the original historical application binaries.

## Build environment

| Component         | Version       |
| ----------------- | ------------- |
| Operating system  | Ubuntu 18.04  |
| Architecture      | linux/amd64   |
| .NET Core SDK     | 2.1.202       |
| .NET Core runtime | 2.0.9         |
| MSBuild           | 15.7.179.6572 |
| Pisces            | 5.2.10.49     |
| MathNet.Numerics  | 4.5.1         |
| Newtonsoft.Json   | 9.0.2-beta2   |

The historical SDK was selected based on its compatibility with the .NET Core 2.0.9 runtime. The exact SDK originally used by Illumina has not been established.

Docker, Git, curl and standard Linux command-line utilities are required.

## Source preparation

### Retrieve the historical source

Clone the upstream Pisces repository into a separate audit directory:

```bash
mkdir -p upstream-license-audit
cd upstream-license-audit

git clone --no-checkout \
    https://github.com/Illumina/Pisces.git
```

Verify the historical release tag:

```bash
git -C Pisces rev-parse 'v5.2.10.49^{commit}'
```

Expected commit:

```text
be8830fbffc15425335e42bcdb016328bf1fe484
```

### Generate the filtered source archive

Create a source archive excluding historical compiled releases and native FileCompression binaries:

```bash
git -C Pisces archive \
    --format=tar.gz \
    --prefix=Pisces-5.2.10.49/ \
    --output="$PWD/Pisces-5.2.10.49-source.tar.gz" \
    be8830fbffc15425335e42bcdb016328bf1fe484 \
    -- . \
    ':(exclude)binaries' \
    ':(exclude)redist/FileCompression.dll' \
    ':(exclude)redist/libFileCompression.so' \
    ':(exclude)src/lib/Gemini/FileCompression.dll' \
    ':(exclude)src/lib/Gemini/libFileCompression.so'
```

No retained upstream source files are modified.

The excluded native binaries are not required for compiling or executing CreateGenomeSizeFile for the uncompressed FASTA processing supported by this workflow.

### Verify the source archive

Inspect the archive for compiled binaries and historical release archives:

```bash
tar -tzf Pisces-5.2.10.49-source.tar.gz \
    | grep -Ei '\.(exe|dll|so|nupkg|tar\.gz|tgz|zip)$'
```

No matching entries were found during validation.

Verify the presence of the historical licence, copyright notices and principal build configuration files:

```bash
tar -tzf Pisces-5.2.10.49-source.tar.gz \
    | grep -E '(LICENSE.txt|COPYRIGHT.txt|global.json|Directory.Build.targets|CreateGenomeSizeFile.csproj)$'
```

Generate the archive checksum:

```bash
sha256sum Pisces-5.2.10.49-source.tar.gz \
    > Pisces-5.2.10.49-source.tar.gz.sha256
```

The archive generated during validation had the following SHA-256 checksum:

```text
eb377a1c7c178920786fe26f8249d8f9593193bd871754a557e6b25ae4cefa2c
```

The checksum identifies the validated archive. Independently generated compressed archives may differ at the byte level depending on the archival environment.

## Temporary build container

### Extract the source archive

```bash
mkdir -p pisces-build-validation

tar -xzf Pisces-5.2.10.49-source.tar.gz \
    -C pisces-build-validation
```

### Start the build environment

The validation uses the reduced CreateGenomeSizeFile production image as the base environment.

The .NET SDK is installed only within a temporary container. The production image is not modified.

```bash
docker run --rm -it \
    --platform linux/amd64 \
    --entrypoint /bin/bash \
    -v "$PWD/pisces-build-validation:/audit" \
    ghcr.io/elenapianfetti/create-genome-size-nextflow:5.2.10.49
```

The image must be available locally or accessible through the container registry.

All subsequent build and regression commands are executed inside the temporary container unless otherwise indicated.

### Install the historical .NET SDK

```bash
mkdir -p /opt/dotnet-sdk

curl -fL \
    https://builds.dotnet.microsoft.com/dotnet/Sdk/2.1.202/dotnet-sdk-2.1.202-linux-x64.tar.gz \
    -o /tmp/dotnet-sdk.tar.gz

tar -xzf /tmp/dotnet-sdk.tar.gz \
    -C /opt/dotnet-sdk

rm /tmp/dotnet-sdk.tar.gz

export DOTNET_ROOT=/opt/dotnet-sdk
export PATH="/opt/dotnet-sdk:$PATH"
export DOTNET_CLI_TELEMETRY_OPTOUT=1
```

Verify the installed SDK:

```bash
dotnet --info
```

The validated environment reported:

```text
.NET Command Line Tools (2.1.202)

Product Information:
 Version:            2.1.202
 Commit SHA-1 hash:  281caedada

Runtime Environment:
 OS Name:     ubuntu
 OS Version:  18.04
 OS Platform: Linux
 RID:         ubuntu.18.04-x64
 Base Path:   /opt/dotnet-sdk/sdk/2.1.202/

Microsoft .NET Core Shared Framework Host

 Version:     2.0.9
 Build:       1632fa1589b0eee3277a8841ce1770e554ece037
```

## Dependency restoration

Navigate to the extracted source directory:

```bash
cd /audit/Pisces-5.2.10.49
```

Restore the CreateGenomeSizeFile project and its dependencies from the public NuGet package repository:

```bash
dotnet restore \
    src/tools/CreateGenomeSizeFile/CreateGenomeSizeFile.csproj \
    --source https://api.nuget.org/v3/index.json
```

The restoration targets the CreateGenomeSizeFile utility rather than the complete Pisces solution.

All eleven required projects were successfully restored:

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

The required historical managed dependencies, including MathNet.Numerics 4.5.1 and Newtonsoft.Json 9.0.2-beta2, were successfully retrieved.

No private NuGet package repositories were explicitly required by the validation procedure.

## Compilation and publishing

### Compile the application

```bash
dotnet build \
    src/tools/CreateGenomeSizeFile/CreateGenomeSizeFile.csproj \
    --configuration Release \
    --no-restore
```

The build completed successfully:

```text
Build succeeded.

    1 Warning(s)
    0 Error(s)
```

The compiler warning was CS0109 in:

```text
src/lib/Pisces.Genotyping/Adaptive/MixtureModel.cs
```

The warning concerns a redundant `new` keyword in the `MixtureModel.ReadModelsFile(string)` method.

No source changes were made to resolve the warning.

### Publish the application

```bash
dotnet publish \
    src/tools/CreateGenomeSizeFile/CreateGenomeSizeFile.csproj \
    --configuration Release \
    --no-restore \
    --output /audit/published
```

Inspect the published application:

```bash
ls -lh /audit/published
```

The published application contained:

- CreateGenomeSizeFile.dll
- Alignment.Domain.dll
- Alignment.IO.dll
- CommandLine.Options.dll
- CommandLine.Util.dll
- Common.IO.dll
- Pisces.Calculators.dll
- Pisces.Domain.dll
- Pisces.Genotyping.dll
- Pisces.IO.dll
- Pisces.Processing.dll
- MathNet.Numerics.dll
- Newtonsoft.Json.dll
- CreateGenomeSizeFile.deps.json
- CreateGenomeSizeFile.runtimeconfig.json
- Debugging symbols (`.pdb` files)

Verify the absence of the native compression binaries:

```bash
find /audit/published -iname '*FileCompression*'
```

No matching files were found.

The successful build and publishing steps demonstrate that the native FileCompression binaries are not required to compile the targeted CreateGenomeSizeFile application.

## Third-party binary verification

Compare the third-party managed assemblies from the historical distribution against those restored during the source build:

```bash
for library in MathNet.Numerics.dll Newtonsoft.Json.dll
do
    echo "Comparing ${library}"

    sha256sum \
        "/opt/CreateGenomeSizeFile/${library}" \
        "/audit/published/${library}"

    cmp \
        "/opt/CreateGenomeSizeFile/${library}" \
        "/audit/published/${library}"
done
```

Both assemblies were byte-identical.

### MathNet.Numerics 4.5.1

```text
e6d2487817d5a8c5c21adc07a253603c5006c109eb9a64bf85c95b4a535ad433
```

### Newtonsoft.Json 9.0.2-beta2

```text
a69af56ca6a5349a63afc669b106160309e358942a07ab6199e9fe9282a13a62
```

These comparisons establish the binary provenance of the third-party managed assemblies distributed with the historical CreateGenomeSizeFile release.

Additional source and licence information is provided in `SOURCE.md` and `THIRD_PARTY.md`.

## Functional regression validation

### Generate a synthetic reference

Create a synthetic FASTA reference containing two contigs, including canonical and unknown nucleotide bases:

```bash
mkdir -p /audit/regression/{reference,historical,rebuilt}

printf '>chr1\nACGTACGTNNNN\n>chrX\nACGTACGTACGT\n' \
    > /audit/regression/reference/genome.fa
```

### Execute the historical and rebuilt applications

Both applications are executed using the same .NET Core 2.0.9 runtime.

```bash
for mode in historical rebuilt
do
    if [[ "${mode}" == "historical" ]]; then
        application="/opt/CreateGenomeSizeFile"
    else
        application="/audit/published"
    fi

    /opt/dotnet/dotnet \
        "${application}/CreateGenomeSizeFile.dll" \
        -s "Homo sapiens (NCBI GRCh38)" \
        -g /audit/regression/reference \
        -out "/audit/regression/${mode}"
done
```

The historical species designation is retained because it is supported by the application's argument parser.

### Compare scientific outputs

```bash
for file in GenomeSize.xml genome.fa.fai genome.dict
do
    echo "Comparing ${file}"

    diff -u \
        "/audit/regression/historical/${file}" \
        "/audit/regression/rebuilt/${file}"
done
```

The validation produced the following output:

```text
Comparing GenomeSize.xml
Comparing genome.fa.fai
Comparing genome.dict
```

No differences were reported.

Execution logs are excluded from byte-level comparisons because they may contain execution-specific information, including timestamps.

### Regression results

| Output         | Comparison     |
| -------------- | -------------- |
| GenomeSize.xml | Byte-identical |
| genome.fa.fai  | Byte-identical |
| genome.dict    | Byte-identical |

The application rebuilt from the filtered historical source archive produced the same scientific outputs as the historical application for the tested synthetic reference.

## Validation summary

| Validation                                  | Result    |
| ------------------------------------------- | --------- |
| Historical source commit verification       | PASS      |
| Filtered source archive creation            | PASS      |
| Historical SDK installation                 | PASS      |
| Public NuGet dependency restoration         | PASS      |
| Compilation of all eleven required projects | PASS      |
| Application publishing                      | PASS      |
| Absence of native FileCompression binaries  | PASS      |
| MathNet.Numerics binary comparison          | IDENTICAL |
| Newtonsoft.Json binary comparison           | IDENTICAL |
| GenomeSize XML comparison                   | IDENTICAL |
| FASTA index comparison                      | IDENTICAL |
| Sequence dictionary comparison              | IDENTICAL |
| Upstream source modifications               | None      |

## Validation artefacts

The temporary build container can be removed after validation:

```bash
exit
```

The extracted source, compilation outputs, published application and regression results remain in the mounted `pisces-build-validation/` directory.

The source archive and checksum are retained separately in the audit directory.

Temporary build outputs are not required by the production workflow and should not be committed to the pipeline repository.

## Limitations

This procedure establishes successful source compilation, dependency restoration and functional reproducibility for the tested CreateGenomeSizeFile functionality.

The following limitations apply:

- Deterministic reproduction of the original compiled Pisces application binaries was not attempted.
- The exact historical SDK originally used by Illumina has not been established.
- Functional regression validation of the rebuilt application was performed using a synthetic reference.
- The complete Pisces solution was not rebuilt or tested.
- The managed Common.IO implementation retains native compression interfaces that are not exercised by the supported workflow operations.
- The exact source revision corresponding to Newtonsoft.Json 9.0.2-beta2 has not been conclusively established.
- Future source builds depend on continued availability of the historical SDK and required NuGet packages.
- Successful compilation and functional reproducibility do not independently establish complete licensing compliance for every redistributed component.

The production container continues to use the original historical CreateGenomeSizeFile application binaries.

Source provenance, applicable licence notices and redistribution considerations are documented separately in `SOURCE.md` and `THIRD_PARTY.md`.
