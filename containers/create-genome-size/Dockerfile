
FROM ubuntu:18.04

ENV DEBIAN_FRONTEND=noninteractive
ENV DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1

ARG PISCES_VERSION=5.2.10.49
ARG DOTNET_VERSION=2.0.9

COPY licenses/ /usr/share/doc/pisces/

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        libssl1.0.0 \
        libunwind8 \
        libicu60 \
        libcurl4 \
        zlib1g \
        liblttng-ust0 && \
    rm -rf /var/lib/apt/lists/*

# Install .NET Core runtime
RUN mkdir -p /opt/dotnet && \
    curl -fL \
        "https://builds.dotnet.microsoft.com/dotnet/Runtime/${DOTNET_VERSION}/dotnet-runtime-${DOTNET_VERSION}-linux-x64.tar.gz" \
        -o /tmp/dotnet.tar.gz && \
    tar -xzf /tmp/dotnet.tar.gz -C /opt/dotnet && \
    rm /tmp/dotnet.tar.gz

# Install CreateGenomeSizeFile, excluding the unused native compression library
RUN mkdir -p /opt/CreateGenomeSizeFile && \
    curl -fL \
        "https://github.com/Illumina/Pisces/releases/download/v${PISCES_VERSION}/CreateGenomeSizeFile_${PISCES_VERSION}.tar.gz" \
        -o /tmp/CreateGenomeSizeFile.tar.gz && \
    tar -xzf /tmp/CreateGenomeSizeFile.tar.gz \
        --exclude='*/libFileCompression.so' \
        --strip-components=1 \
        -C /opt/CreateGenomeSizeFile && \
    rm /tmp/CreateGenomeSizeFile.tar.gz && \
    test ! -e /opt/CreateGenomeSizeFile/libFileCompression.so

ENTRYPOINT ["/opt/dotnet/dotnet", "/opt/CreateGenomeSizeFile/CreateGenomeSizeFile.dll"]
