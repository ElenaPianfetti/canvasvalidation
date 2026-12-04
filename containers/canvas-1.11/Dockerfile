FROM ubuntu:26.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        ca-certificates \
        wget \
        unzip \
        mono-runtime=6.14.1+ds2-2 \
        mono-devel=6.14.1+ds2-2 \
        mono-utils && \
    rm -rf /var/lib/apt/lists/*

RUN wget -O /tmp/canvas.zip \
        https://github.com/Illumina/canvas/releases/download/v1.11.0/Canvas-1.11.0_x64.zip && \
    unzip -q /tmp/canvas.zip -d /tmp/canvas && \
    mv /tmp/canvas/1.11.0/Tools/FlagUniqueKmers /opt/FlagUniqueKmers && \
    rm -rf /tmp/canvas /tmp/canvas.zip

ENTRYPOINT ["mono", "/opt/FlagUniqueKmers/FlagUniqueKmers.exe"]
