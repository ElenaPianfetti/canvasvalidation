FROM create-genome-size:5.2.10.49

ARG CANVAS_VERSION=1.40.0.1613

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

ENTRYPOINT ["/opt/dotnet/dotnet", "/opt/FlagUniqueKmers/FlagUniqueKmers.dll"]