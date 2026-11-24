# Canvas-input-files

Investigation on the creation of the files needed to run the nf-core module `canvas_germline`.

## Background

[Canvas](https://github.com/Illumina/canvas) is a tool for the detection of copy number variants (CNVs) from DNA sequencing data.

The nf-core module [`canvas_germline`](https://nf-co.re/modules/canvas_germline/) implements Canvas in `SmallPedigree-WGS` mode for germline CNV detection.

## Input files

The module requires both sample-specific and reference-specific input files.

### Sample-specific files

| File | Description |
|---|---|
| BAM | Sorted BAM file of aligned WGS reads. |
| BAI | Index of the BAM file. |
| Germline SNV VCF | Germline small variant calls used to calculate allelic ratios at heterozygous sites. |

### Reference-specific files

| File | Description |
|---|---|
| `genome.fa` | Reference genome sequence in FASTA format. |
| `GenomeSize.xml` | Reference genome metadata, including chromosome names, lengths, sequence composition and chromosome classifications. |
| `kmer.fa` | Annotated reference FASTA which encodes 35-mer uniqueness. |
| `filter13.bed` | Genomic regions to be excluded from CNV analysis. |
| Ploidy VCF | Expected reference ploidy across genomic regions, accounting for sex chromosomes and pseudoautosomal regions. |

## Available reference files

Illumina provides precomputed reference files for three human reference genome builds through its [public Canvas S3 bucket](https://canvas-cnv-public.s3.amazonaws.com/):

- GRCh37
- hg19
- GRCh38

For GRCh38, the reference files of interest include:

```text
GRCh38/
├── WholeGenomeFasta/
│   ├── genome.fa
│   └── GenomeSize.xml
├── kmer.fa
└── filter13.bed
```

Ploidy VCF files must also be provided according to the reference assembly and the expected chromosomal ploidy of the sample.

## Project objectives

The aim of this project is to see whether it is possible to generate independently the reference-specific input files required by Canvas.

Using the `genome.fa` provided by Illumina for GRCh38 as a starting point:

- Identify the tools and methods required to generate these files.
- Regenerate the reference files.
- Compare the generated files with the corresponding files publicly distributed by Illumina.
- Investigate and explain any discrepancies.

The ultimate goal is to enable germline CNV analysis using the nf-core `canvas_germline` module with alternative or custom reference genomes.

## References

- [Illumina Canvas — GitHub repository](https://github.com/Illumina/canvas)
- [Illumina Canvas — Public reference files](https://canvas-cnv-public.s3.amazonaws.com/)
- [nf-core — canvas_germline module](https://nf-co.re/modules/canvas_germline/)