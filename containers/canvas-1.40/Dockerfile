FROM create-genome-size:5.2.10.49

ARG CANVAS_VERSION=1.40.0.1613

# Install legacy libpng12 required by the bundled bedGraphToBigWig
RUN curl -fL \
    "https://archive.ubuntu.com/ubuntu/pool/main/libp/libpng/libpng12-0_1.2.54-1ubuntu1.1_amd64.deb" \
    -o /tmp/libpng12.deb && \
    dpkg -i /tmp/libpng12.deb && \
    rm /tmp/libpng12.deb

# Download and extract Canvas
RUN mkdir -p /opt/canvas && \
    curl -fL \
        "https://github.com/Illumina/canvas/releases/download/${CANVAS_VERSION}%2Bmaster/Canvas-${CANVAS_VERSION}.master_x64.tar.gz" \
        -o /tmp/canvas.tar.gz && \
    tar -xzf /tmp/canvas.tar.gz \
        -C /opt/canvas && \
    rm /tmp/canvas.tar.gz

# Locate FlagUniqueKmers
RUN TOOL_DIR="$(dirname "$(find /opt/canvas \
        -name FlagUniqueKmers.dll -print -quit)")" && \
    test -f "$TOOL_DIR/FlagUniqueKmers.dll" && \
    ln -s "$TOOL_DIR" /opt/FlagUniqueKmers

# Restore executable permissions for bundled tools and launchers
RUN find /opt/canvas -type f \
    \( -name tabix -o -name bedGraphToBigWig -o -name Canvas \
    -o -name EvaluateCNV -o -name FlagUniqueKmers \) \
    -exec chmod a+x {} +

ENV PATH="/opt/dotnet:${PATH}"

ENTRYPOINT ["/opt/dotnet/dotnet", "/opt/FlagUniqueKmers/FlagUniqueKmers.dll"]
