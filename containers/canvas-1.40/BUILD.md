# Container build and validation

## Build environment

The historical FlagUniqueKmers utility is packaged using the following environment.

| Component         | Version      |
| ----------------- | ------------ |
| Operating system  | Ubuntu 18.04 |
| Architecture      | linux/amd64  |
| .NET Core runtime | 2.0.9        |
| Canvas            | 1.40.0.1613  |

The production container does not require the .NET SDK or compilation of the historical Canvas source.

## Upstream downloads

### .NET Core runtime

The historical Linux x64 runtime archive is downloaded from:

https://builds.dotnet.microsoft.com/dotnet/Runtime/2.0.9/dotnet-runtime-2.0.9-linux-x64.tar.gz

The runtime is extracted into `/opt/dotnet/`.

The original runtime licence and third-party notice files are retained unchanged.

### Canvas release

The historical Canvas release archive is downloaded from:

https://github.com/Illumina/canvas/releases/download/1.40.0.1613%2Bmaster/Canvas-1.40.0.1613.master_x64.tar.gz

Only the FlagUniqueKmers directory is extracted into `/opt/FlagUniqueKmers/`.

The two Illumina compression libraries are excluded during extraction.

## Build the reduced Nextflow container

Run from the pipeline repository root:

```bash
docker build --platform linux/amd64 \
    -f containers/canvas-1.40/Dockerfile.nextflow \
    -t localhost:5000/canvas-nextflow:1.40.0.1613 \
    containers/canvas-1.40
```

The `localhost:5000` tag matches the container reference used by the KMERCREATE module.

The locally built image can be used without running a container registry.

## Installed application files

The reduced distribution is expected to contain the following eleven files under `/opt/FlagUniqueKmers/`:

```text
FlagUniqueKmers
FlagUniqueKmers.deps.json
FlagUniqueKmers.dll
FlagUniqueKmers.pdb
FlagUniqueKmers.runtimeconfig.json
Illumina.Common.dll
Isas.Framework.dll
Isas.SequencingFiles.dll
Newtonsoft.Json.dll
Nito.ArraySegments.dll
protobuf-net.dll
```

The executable wrapper is installed at `/usr/local/bin/FlagUniqueKmers`.

The wrapper invokes the original application assembly using the historical .NET Core runtime.

## Packaging verification

Inspect the installed application files:

```bash
docker run --rm \
    --entrypoint /bin/bash \
    localhost:5000/canvas-nextflow:1.40.0.1613 \
    -c 'ls -lh /opt/FlagUniqueKmers/'
```

Verify that excluded application files and the legacy system package are absent:

```bash
docker run --rm \
    --entrypoint /bin/bash \
    localhost:5000/canvas-nextflow:1.40.0.1613 \
    -c '
        set -e

        test ! -e /opt/canvas
        test ! -e /opt/FlagUniqueKmers/libFileCompression.so
        test ! -e /opt/FlagUniqueKmers/FileCompression.dll

        if dpkg-query -W libpng12-0 >/dev/null 2>&1; then
            echo "Unexpected legacy libpng12 package"
            exit 1
        fi

        echo "Packaging checks passed"
    '
```

Verify the installed licensing documentation:

```bash
docker run --rm \
    --entrypoint /bin/bash \
    localhost:5000/canvas-nextflow:1.40.0.1613 \
    -c '
        ls -lh /usr/share/doc/canvas/
        sha256sum \
            /opt/dotnet/LICENSE.txt \
            /opt/dotnet/ThirdPartyNotices.txt
    '
```

The expected runtime licensing checksums are documented in `THIRD_PARTY.md`.

## Application execution

The container exposes the following command:

```text
FlagUniqueKmers input.fa output.fa
```

An uncompressed FASTA file should be supplied as input.

For direct Docker execution, mount a directory containing the input reference:

```bash
docker run --rm \
    --platform linux/amd64 \
    --user "$(id -u):$(id -g)" \
    -v "$PWD:/data" \
    -w /data \
    localhost:5000/canvas-nextflow:1.40.0.1613 \
    FlagUniqueKmers input.fa output.fa
```

Replace `input.fa` and `output.fa` with the required filenames.

Full-genome processing may require substantial memory because the historical application retains its original dictionary size limit.

## Regression validation

Run the existing KMERCREATE module tests:

```bash
nf-test test \
    modules/local/kmercreate/tests/main.nf.test \
    --profile docker,test
```

The modern-mode test uses the reduced Canvas 1.40 container. The full module test suite also requires the historical Canvas 1.11 container for its legacy-mode tests.

All tests passed during validation of the reduced distribution.

The expected synthetic k-mer mask MD5 checksum is:

`2cfe558d7952378561a7e3bbae5bf352`

## Ubuntu source package inventory

Refresh the installed source package inventory following a container rebuild:

```bash
docker run --rm \
    --entrypoint /bin/bash \
    localhost:5000/canvas-nextflow:1.40.0.1613 \
    -c '
        dpkg-query -W \
            -f="\${source:Package}\t\${source:Version}\n" |
            sort -u
    ' > containers/canvas-1.40/ubuntu-sources.tsv
```

The audited reduced image contained 77 distinct source package/version pairs.

Changes to the Ubuntu base image or available package repositories may affect subsequent build inventories.

## Historical source build investigation

The historical Canvas source can be retrieved using:

```bash
git clone https://github.com/Illumina/canvas.git

git -C canvas checkout \
    5d187fcaeff0a5edecbfd0bc6ac5038f6ec34e07
```

The application project is located at:

`Tools/FlagUniqueKmers/FlagUniqueKmers.csproj`

A complete source build has not been demonstrated.

The following exact package versions could not be retrieved from the public NuGet flat-container API:

- Illumina.Common 6.2.0.419
- Isas.Framework 9.0.2.1010
- Isas.SequencingFiles 7.1.4.436

Consequently, a verified source compilation procedure cannot currently be provided.

The validated build procedure packages the historical upstream binaries without modification.

## Reproducibility limitations

The Dockerfile identifies the historical Canvas and .NET runtime versions, but the Ubuntu base image and package installations are not pinned to immutable image digests or complete package version sets.

The build procedure therefore supports functional reproducibility but does not guarantee byte-identical container images across independent builds.

The historical operating system and runtime are retained for the intended scientific reproducibility workflow.

Public binary redistribution remains deferred pending resolution of the licensing and corresponding-source limitations described in `SOURCE.md` and `THIRD_PARTY.md`.

The downloaded Canvas release and .NET runtime archives are identified by their version-specific upstream URLs, but their SHA-256 checksums are not currently pinned or verified during container construction.
