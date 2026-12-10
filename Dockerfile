FROM condaforge/miniforge3:24.11.3-0

COPY env.yml /tmp/env.yml

RUN conda env create -f /tmp/env.yml && conda clean -afy

ENV PATH=/opt/conda/envs/canvas-input-files/bin:$PATH
ENV LC_ALL=C

WORKDIR /work

CMD ["bash"]
