# ElenaPianfetti/canvasvalidation: Citations

## [nf-core](https://pubmed.ncbi.nlm.nih.gov/32055031/)

> Ewels PA, Peltzer A, Fillinger S, Patel H, Alneberg J, Wilm A, Garcia MU, Di Tommaso P, Nahnsen S. The nf-core framework for community-curated bioinformatics pipelines. Nat Biotechnol. 2020 Mar;38(3):276-278. doi: 10.1038/s41587-020-0439-x. PubMed PMID: 32055031.

## [Nextflow](https://pubmed.ncbi.nlm.nih.gov/28398311/)

> Di Tommaso P, Chatzou M, Floden EW, Barja PP, Palumbo E, Notredame C. Nextflow enables reproducible computational workflows. Nat Biotechnol. 2017 Apr 11;35(4):316-319. doi: 10.1038/nbt.3820. PubMed PMID: 28398311.

## Pipeline tools

- [MultiQC](https://pubmed.ncbi.nlm.nih.gov/27312411/)

> Ewels P, Magnusson M, Lundin S, Käller M. MultiQC: summarize analysis results for multiple tools and samples in a single report. Bioinformatics. 2016 Oct 1;32(19):3047-8. doi: 10.1093/bioinformatics/btw354. Epub 2016 Jun 16. PubMed PMID: 27312411; PubMed Central PMCID: PMC5039924.

- [Canvas](https://github.com/Illumina/canvas)

  > Roller E, Ivakhno S, Lee S, Royce T, Tanner S. Canvas: versatile and scalable detection of copy number variants. Bioinformatics. 2016;32(15):2375–2377. doi: 10.1093/bioinformatics/btw163.

  Canvas provides the FlagUniqueKmers utility used to generate reference-specific k-mer uniqueness masks.

  The main Nextflow workflow uses Canvas 1.40.0.1613, while Canvas 1.11.0 is retained for historical reproduction and module-level testing.

- [Pisces / CreateGenomeSizeFile](https://github.com/Illumina/Pisces)

  The CreateGenomeSizeFile utility distributed with Pisces v5.2.10.49 is used to generate GenomeSize.xml files from reference genome FASTAs.

  See the [historical software release](https://github.com/Illumina/Pisces/releases/tag/v5.2.10.49) and the [container provenance documentation](containers/create-genome-size/SOURCE.md).

- [SAMtools](https://www.htslib.org/)

  > Danecek P, Bonfield JK, Liddle J, Marshall J, Ohan V, Pollard MO, Whitwham A, Keane T, McCarthy SA, Davies RM, Li H. Twelve years of SAMtools and BCFtools. GigaScience. 2021;10(2):giab008. doi: 10.1093/gigascience/giab008.

  SAMtools is used for FASTA indexing, sequence dictionary generation and targeted sequence extraction.

## Reference genomes and annotations

### Reference genome distributions

The pipeline compares four distributions of the GRCh38 human reference assembly.

- [Illumina Canvas reference resources](https://canvas-cnv-public.s3.amazonaws.com/): original GRCh38 reference genome and associated Canvas input files.
- [Illumina iGenomes](https://support.illumina.com/sequencing/sequencing_software/igenome.html): UCSC hg38 reference genome distributed through iGenomes.
- [NCBI GRCh38](https://www.ncbi.nlm.nih.gov/datasets/genome/GCA_000001405.15/): GRCh38 reference assembly and associated analysis set.
- [1000 Genomes Project](https://www.internationalgenome.org/): GRCh38 full analysis set including decoy and HLA sequences.

The exact reference download locations used by the Nextflow implementation are defined in [`conf/references.config`](conf/references.config).

The scientific differences between these reference distributions are described in [Reference genomes](docs/01_reference_genomes.md).

### Genomic annotations

- [Genome Reference Consortium](https://www.ncbi.nlm.nih.gov/grc): GRCh38 modelled-region annotations used to reconstruct Canvas exclusion filters.
- [UCSC Genome Browser](https://genome.ucsc.edu/): hg38 gap and centromere annotations used to investigate the coverage of the original Canvas exclusion filter.
- [nf-core](https://nf-co.re/): GRCh38 ploidy reference templates used to validate the generated sex-specific ploidy VCF files.

The bundled auxiliary reference files are retained under [`bin/data/`](bin/data/).

See the [exclusion filter investigation](docs/04_filter.md) and [ploidy investigation](docs/05_ploidy.md) for the corresponding scientific methodology.

## Standalone functional validation

- [Genome in a Bottle Consortium](https://www.nist.gov/programs-projects/genome-bottle)

  Genome in a Bottle HG002 sequencing data and benchmark resources are used in the original standalone experiments to evaluate the functional effects of different Canvas reference-specific inputs.

  See [GIAB functional validation](docs/06_GIAB_validation.md) for the experimental configurations, data sources and results.

  These experiments are not part of the current Nextflow workflow.

## Software packaging/containerisation tools

The project uses software packaging and containerisation technologies inherited from the nf-core template, alongside custom Docker containers for historical Illumina software.
Docker is the validated execution environment for the complete Nextflow pipeline.
The inclusion of citations for alternative software environments does not imply that complete pipeline execution has been validated using them.

- [Anaconda](https://anaconda.com)

  > Anaconda Software Distribution. Computer software. Vers. 2-2.4.0. Anaconda, Nov. 2016. Web.

- [Bioconda](https://pubmed.ncbi.nlm.nih.gov/29967506/)

  > Grüning B, Dale R, Sjödin A, Chapman BA, Rowe J, Tomkins-Tinch CH, Valieris R, Köster J; Bioconda Team. Bioconda: sustainable and comprehensive software distribution for the life sciences. Nat Methods. 2018 Jul;15(7):475-476. doi: 10.1038/s41592-018-0046-7. PubMed PMID: 29967506.

- [BioContainers](https://pubmed.ncbi.nlm.nih.gov/28379341/)

  > da Veiga Leprevost F, Grüning B, Aflitos SA, Röst HL, Uszkoreit J, Barsnes H, Vaudel M, Moreno P, Gatto L, Weber J, Bai M, Jimenez RC, Sachsenberg T, Pfeuffer J, Alvarez RV, Griss J, Nesvizhskii AI, Perez-Riverol Y. BioContainers: an open-source and community-driven framework for software standardization. Bioinformatics. 2017 Aug 15;33(16):2580-2582. doi: 10.1093/bioinformatics/btx192. PubMed PMID: 28379341; PubMed Central PMCID: PMC5870671.

- [Docker](https://dl.acm.org/doi/10.5555/2600239.2600241)

  > Merkel, D. (2014). Docker: lightweight linux containers for consistent development and deployment. Linux Journal, 2014(239), 2. doi: 10.5555/2600239.2600241.

- [Singularity](https://pubmed.ncbi.nlm.nih.gov/28494014/)

  > Kurtzer GM, Sochat V, Bauer MW. Singularity: Scientific containers for mobility of compute. PLoS One. 2017 May 11;12(5):e0177459. doi: 10.1371/journal.pone.0177459. eCollection 2017. PubMed PMID: 28494014; PubMed Central PMCID: PMC5426675.
