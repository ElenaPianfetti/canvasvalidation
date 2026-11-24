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


## Reference genomes

Four GRCh38 reference genomes are considered in this investigation.

| Directory | Source | Reference genome |
|---|---|---|
| `illumina_GRCh38` | Illumina Canvas | GRCh38 |
| `igenomes_hg38` | AWS iGenomes | UCSC hg38 |
| `1000genomes_GRCh38` | 1000 Genomes Project | GRCh38 full analysis set plus decoy and HLA |
| `ncbi_GRCh38` | NCBI | GRCh38 no ALT plus hs38d1 analysis set (GCA_000001405.15) |

The Illumina reference is used as the baseline for comparison and validation.

### Download

Requirements:

- AWS CLI
- wget
- gzip

All reference files can be downloaded using:

```bash
bash bin/00_download_refs.sh
```

By default, the files are stored in the `references/` directory. An alternative destination can be specified:

```bash
bash bin/00_download_refs.sh /path/to/references
```

All reference FASTAs are stored as `genome.fa`, without modifying their sequence content. The original directory structure of the Illumina Canvas reference bundle is preserved.

### Reference sources

- [Illumina Canvas public reference files](https://canvas-cnv-public.s3.amazonaws.com/)
- [AWS iGenomes — UCSC hg38](https://ngi-igenomes.s3.amazonaws.com/igenomes/Homo_sapiens/UCSC/hg38/Sequence/BWAIndex/genome.fa)
- [1000 Genomes Project — GRCh38 full analysis set plus decoy and HLA](https://42basepairs.com/download/s3/1000genomes/technical/reference/GRCh38_reference_genome/GRCh38_full_analysis_set_plus_decoy_hla.fa)
- [NCBI — GRCh38 no ALT plus hs38d1 analysis set](https://ftp.ncbi.nlm.nih.gov/genomes/all/GCA/000/001/405/GCA_000001405.15_GRCh38/seqs_for_alignment_pipelines.ucsc_ids/GCA_000001405.15_GRCh38_no_alt_plus_hs38d1_analysis_set.fna.gz)

## Reference genome compatibility

Before attempting to regenerate the reference-specific input files required by Canvas, the alternative reference genomes are compared against the GRCh38 reference provided by Illumina.

Although all four references are based on GRCh38, they may differ in contig composition, contig order, nucleotide sequence and representation of ambiguous bases.

### Usage

The script `bin/01_check.sh` performs a series of comparisons between the Illumina reference and a selected alternative reference.

Requirements:

- SAMtools
- Standard Linux command-line utilities

```bash
bash bin/01_check.sh <reference> <test>
```

Available references:

- `igenomes_hg38`
- `1000genomes_GRCh38`
- `ncbi_GRCh38`

Available tests:

| Test | Description |
|---|---|
| `fai` | Compare contig names, lengths and order using FASTA indexes. |
| `dict` | Compare per-contig sequence MD5 checksums using sequence dictionaries. |
| `chr1` | Compare chromosome 1 sequences after conversion to uppercase. |
| `normalized` | Compare all Illumina contigs after conversion to uppercase and replacement of non-ACGT bases with N. |
| `knownbases` | Compare the number of A, C, G and T bases in chromosome 1. |
| `all` | Run all available comparisons. |

Missing or outdated FASTA indexes and sequence dictionaries are generated automatically when required.

For example, to compare the contig structure of the three alternative references:

```bash
bash bin/01_check.sh igenomes_hg38 fai
bash bin/01_check.sh 1000genomes_GRCh38 fai
bash bin/01_check.sh ncbi_GRCh38 fai
```

To perform all comparisons for the iGenomes reference:

```bash
bash bin/01_check.sh igenomes_hg38 all
```

### Results

#### Contig structure

The comparison of FASTA indexes produced the following results:

| Reference | Contig names, lengths and order |
|---|---|
| `igenomes_hg38` | Match |
| `1000genomes_GRCh38` | Different |
| `ncbi_GRCh38` | Different |

The iGenomes reference has the same contig names, lengths and order as the Illumina reference.

```text
MATCH: Contig names, lengths and order
```

#### Sequence comparison: iGenomes

Despite the identical contig structure, the per-contig sequence MD5 checksums of the iGenomes and Illumina references do not match.

Conversion of the chromosome 1 sequences to uppercase is not sufficient to resolve the discrepancy, indicating that differences are not exclusively due to letter case.

Inspection of the sequences revealed differences in the representation of ambiguous nucleotides. The Illumina reference contains IUPAC ambiguity codes, such as `M` and `R`, at positions where the iGenomes reference contains `N`.

To account for these differences, both reference sequences are normalized by:

1. Converting all nucleotides to uppercase.
2. Replacing all characters other than A, C, G and T with N.
3. Calculating and comparing the MD5 checksum of each normalized contig.

Following this normalization, all Illumina contigs match their corresponding iGenomes contigs.

| Comparison | Result |
|---|---|
| Contig names, lengths and order | Match |
| Sequence dictionary MD5 checksums | Different |
| Uppercase chromosome 1 sequence | Different |
| IUPAC-normalized sequences | Match |

```text
MATCH: All Illumina contigs after normalization
```

The Illumina and iGenomes references share the same contig structure and nucleotide sequences under the applied normalization, despite differences in the representation of ambiguous bases.


## References

- [Illumina Canvas — GitHub repository](https://github.com/Illumina/canvas)
- [Illumina Canvas — Public reference files](https://canvas-cnv-public.s3.amazonaws.com/)
- [nf-core — canvas_germline module](https://nf-co.re/modules/canvas_germline/)