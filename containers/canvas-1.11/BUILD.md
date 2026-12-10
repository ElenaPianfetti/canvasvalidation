# Container build and validation

## Build environment

The historical FlagUniqueKmers application and its reproduction variant are packaged using the following environment.

| Component                             | Version      |
| ------------------------------------- | ------------ |
| Operating system                      | Ubuntu 26.04 |
| Architecture                          | linux/amd64  |
| Canvas                                | 1.11.0       |
| Mono                                  | 6.14.1       |
| Ubuntu Mono package version           | 6.14.1+ds2-2 |
| Mono.Cecil assembly used for patching | 0.11.1.0     |

The Nextflow container uses a multi-stage build.

The build stage contains the tools required to download the historical application and compile and execute the patching utilities.

The final runtime stage contains the prepared application distributions and the required Mono runtime environment.

## Upstream download

The historical Canvas release archive is downloaded from:

https://github.com/Illumina/canvas/releases/download/v1.11.0/Canvas-1.11.0_x64.zip

The FlagUniqueKmers distribution is extracted from the following archive directory:

`1.11.0/Tools/FlagUniqueKmers/`

The original application is installed in `/opt/FlagUniqueKmers/`.

The modified application is generated separately in `/opt/FlagUniqueKmers-patched/`.

## Build-stage dependencies

The build stage installs the following Ubuntu packages:

- `ca-certificates`
- `wget`
- `unzip`
- `mono-runtime`
- `mono-devel`
- `mono-utils`

The Mono runtime and development package versions are pinned to `6.14.1+ds2-2`.

The Ubuntu package configuration may satisfy requested package names through package relationships rather than separately installed binary packages.

## Patching procedure

### Compile the patching utilities

The patching utilities are copied from the repository:

- `bin/patches/patchKmerLimit.cs`
- `bin/patches/patchBookkeeping.cs`

They are compiled using the Mono C# compiler and the following Mono.Cecil assembly:

`/usr/lib/mono/gac/Mono.Cecil/0.11.1.0__0738eb9f132ed756/Mono.Cecil.dll`

The compilation commands executed in the build stage are:

```bash
cd /tmp/patching

mcs \
    -r:/usr/lib/mono/gac/Mono.Cecil/0.11.1.0__0738eb9f132ed756/Mono.Cecil.dll \
    -out:patchKmerLimit.exe \
    patchKmerLimit.cs

mcs \
    -r:/usr/lib/mono/gac/Mono.Cecil/0.11.1.0__0738eb9f132ed756/Mono.Cecil.dll \
    -out:patchBookkeeping.exe \
    patchBookkeeping.cs
```

### Generate the reproduction executable

Copy the original application distribution:

```bash
cp -a \
    /opt/FlagUniqueKmers \
    /opt/FlagUniqueKmers-patched
```

Apply the dictionary size modification:

```bash
mono /tmp/patching/patchKmerLimit.exe \
    /opt/FlagUniqueKmers/FlagUniqueKmers.exe \
    /tmp/patching/FlagUniqueKmers-limit.exe \
    85000000
```

Apply the bookkeeping modification:

```bash
mono /tmp/patching/patchBookkeeping.exe \
    /tmp/patching/FlagUniqueKmers-limit.exe \
    /opt/FlagUniqueKmers-patched/FlagUniqueKmers.exe \
    0
```

The temporary patching directory is removed after the modified executable has been generated.

The original executable is not overwritten.

The modifications are described in `MODIFICATIONS.md`.

## Runtime stage

The final image is based on Ubuntu 26.04 and installs:

- `ca-certificates`
- `mono-runtime=6.14.1+ds2-2`
- `mono-libraries=6.14.1+ds2-2`

Additional Ubuntu dependencies are resolved by the package manager.

Both prepared FlagUniqueKmers application directories are copied from the build stage.

The Mono development package and compiled patching utilities are not included in the final runtime image.

Mono.Cecil remains present because it is included in the Ubuntu `mono-libraries` package.

## Build the reduced Nextflow container

Run from the pipeline repository root:

```bash
docker build --platform linux/amd64 \
    -f containers/canvas-1.11/Dockerfile.nextflow \
    -t localhost:5000/canvas-nextflow:1.11.0 \
    .
```

The repository root is required as the build context because the patching source files are located outside the container directory.

`Dockerfile.nextflow.dockerignore` restricts the build context to the required patching source files, licensing files and modification notice.

The `localhost:5000` tag matches the container reference used by the KMERCREATE module.

The locally built image can be used without running a container registry.

## Installed application files

Each of the two application directories is expected to contain eleven files:

```text
FlagUniqueKmers.exe
FlagUniqueKmers.exe.config
FlagUniqueKmers.exe.mdb
FlagUniqueKmers.pdb
IlluminaCommon.dll
Isas.Shared.dll
Newtonsoft.Json.dll
Newtonsoft.Json.xml
SequencingFiles.dll
protobuf-net.dll
protobuf-net.xml
```

The application directories retain the historical configuration and debugging files.

The debugging symbols copied into the modified application directory originate from the original historical executable. They have not been regenerated for the modified intermediate-language instructions.

The executable wrappers are installed at:

- `/usr/local/bin/FlagUniqueKmers`
- `/usr/local/bin/FlagUniqueKmers-patched`

Both wrappers invoke their respective application assembly using Mono.

## Packaging verification

Inspect the final runtime:

```bash
docker run --rm \
    --entrypoint /bin/bash \
    localhost:5000/canvas-nextflow:1.11.0 \
    -c '
        set -e

        mono --version

        dpkg-query -W \
            mono-runtime \
            mono-libraries

        test -x /usr/local/bin/FlagUniqueKmers
        test -x /usr/local/bin/FlagUniqueKmers-patched

        if command -v mcs >/dev/null 2>&1; then
            echo "Unexpected Mono compiler"
            exit 1
        fi

        if dpkg-query -W \
            -f="\${db:Status-Abbrev}" mono-devel 2>/dev/null |
            grep -q "^ii"; then
            echo "Unexpected Mono development package"
            exit 1
        fi

        ls -lh /opt/FlagUniqueKmers/
        ls -lh /opt/FlagUniqueKmers-patched/

        echo "Packaging checks passed"
    '
```

Verify the licensing documentation and modification notice:

```bash
docker run --rm \
    --entrypoint /bin/bash \
    localhost:5000/canvas-nextflow:1.11.0 \
    -c '
        set -e

        ls -lh /usr/share/doc/canvas/
        test -f /usr/share/doc/canvas/MODIFICATIONS.md

        sha256sum \
            /usr/share/doc/mono-runtime/copyright \
            /usr/share/doc/mono-libraries/copyright \
            /usr/share/doc/canvas/COPYRIGHT.mono.txt
    '
```

The expected Mono copyright checksum is documented in `THIRD_PARTY.md`.

## Application execution

The container exposes two commands:

```text
FlagUniqueKmers input.fa output.fa
FlagUniqueKmers-patched input.fa output.fa
```

An uncompressed FASTA file should be supplied as input.

For direct Docker execution of the original application:

```bash
docker run --rm \
    --platform linux/amd64 \
    --user "$(id -u):$(id -g)" \
    -v "$PWD:/data" \
    -w /data \
    localhost:5000/canvas-nextflow:1.11.0 \
    FlagUniqueKmers input.fa output.fa
```

For the historical reproduction variant:

```bash
docker run --rm \
    --platform linux/amd64 \
    --user "$(id -u):$(id -g)" \
    -v "$PWD:/data" \
    -w /data \
    localhost:5000/canvas-nextflow:1.11.0 \
    FlagUniqueKmers-patched input.fa output_patched.fa
```

Replace the input and output filenames as required.

The historical reproduction variant retains its fixed dictionary limit of 85,000,000 entries.

Full-genome processing may require substantial memory in either execution mode.

## Executable verification

Verify the original and modified application assemblies:

```bash
docker run --rm \
    --entrypoint /bin/bash \
    localhost:5000/canvas-nextflow:1.11.0 \
    -c '
        sha256sum \
            /opt/FlagUniqueKmers/FlagUniqueKmers.exe \
            /opt/FlagUniqueKmers-patched/FlagUniqueKmers.exe
    '
```

Expected original executable SHA-256:

```text
d6a0e16080aa59388599a0bce34663f86f889bafa4ccd646285e6e9638820252
```

Expected modified executable SHA-256:

```text
3c72b9615e079eaee445bf1d6f7baf341b74cf7c819010e2627b416aa738c97b
```

## Regression validation

Run the existing KMERCREATE module tests:

```bash
nf-test test \
    modules/local/kmercreate/tests/main.nf.test \
    --profile docker,test
```

The legacy and legacy_patched modes use the Canvas 1.11 container.

The complete module test suite additionally requires the Canvas 1.40 container for its modern-mode tests.

All tests passed during validation of the reduced multi-stage configuration.

Both legacy modes reproduce the expected synthetic k-mer mask MD5 checksum:

`2cfe558d7952378561a7e3bbae5bf352`

## Ubuntu source package inventory

Refresh the installed source package inventory following a container rebuild:

```bash
docker run --rm \
    --entrypoint /bin/bash \
    localhost:5000/canvas-nextflow:1.11.0 \
    -c '
        dpkg-query -W \
            -f="\${db:Status-Abbrev}\t\${source:Package}\t\${source:Version}\n" |
            awk -F "\t" '\''$1 ~ /^ii/ {print $2 "\t" $3}'\'' |
            sort -u
    ' > containers/canvas-1.11/ubuntu-sources.tsv
```

The audited reduced runtime image contained 94 distinct source package/version pairs.

The inventory explicitly excludes known but uninstalled packages.

The inventory covers the final runtime image, not the temporary build-stage environment.

Changes to the Ubuntu base image or available package repositories may affect subsequent build inventories.

## Historical source build investigation

The historical Canvas source can be retrieved using:

```bash
git clone https://github.com/Illumina/canvas.git

git -C canvas checkout \
    421b37d64f1d972341eea85bfb663b6c0f81c61b
```

The application project is located at:

`Tools/FlagUniqueKmers/FlagUniqueKmers.csproj`

A complete source build has not been demonstrated.

The following exact package versions could not be retrieved from the public NuGet flat-container API:

- IlluminaCommon 1.5.0
- Isas.Shared 2.12.0
- Isas.SequencingFiles 2.12.0

Consequently, a verified source compilation procedure for the complete historical application cannot currently be provided.

The validated build procedure compiles the local patching utilities and applies them to the historical upstream binary.

## Reproducibility limitations

The Dockerfile identifies the historical Canvas release and pins the principal Mono package versions.

However, the Ubuntu base image and its complete package dependency set are not pinned to immutable image digests or exact versions.

The downloaded Canvas release archive is identified by its version-specific upstream URL, but its SHA-256 checksum is not currently pinned or verified during container construction.

The build procedure supports functional reproducibility and has reproduced the original and modified application binaries during validation.

It does not guarantee byte-identical complete container images across independent builds.

Public binary redistribution remains deferred pending resolution of the licensing and corresponding-source limitations described in `SOURCE.md`, `MODIFICATIONS.md` and `THIRD_PARTY.md`.
