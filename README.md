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

Three GRCh37 reference genomes are considered.

| Directory | Source | Reference genome |
|---|---|---|
| `illumina_GRCh37` | Illumina Canvas | GRCh37 |
| `illumina_hg19` | Illumina Canvas | hg19 |
| `igenomes_hg19` | AWS iGenomes | UCSC hg19 |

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
- [AWS iGenomes — UCSC hg19](https://ngi-igenomes.s3.amazonaws.com/igenomes/Homo_sapiens/UCSC/hg19/Sequence/BWAIndex/genome.fa)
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

#### Shared-contig sequence comparison

The initial reference comparison required identical contig names, lengths and order before performing sequence-level comparisons. Consequently, references containing additional contigs were classified as structurally different without investigating the sequences of their shared contigs.

To address this limitation, `01_check.sh` was extended with a `shared` test.

This test:

- Identifies contigs present in both references.
- Reports contigs exclusive to either reference.
- Identifies shared contigs with different sequence lengths.
- Compares shared contigs of identical length using MD5 checksums after uppercase and IUPAC-to-N normalization.

Unlike the strict reference comparison, the presence of additional or missing contigs does not cause the shared-contig test to fail.

The comparison was performed for the NCBI and 1000 Genomes GRCh38 references:

```bash
bash bin/01_check.sh ncbi_GRCh38 shared
bash bin/01_check.sh 1000genomes_GRCh38 shared
```

**Results**

| Metric | NCBI GRCh38 | 1000 Genomes GRCh38 |
|---|---:|---:|
| Shared contigs | 195 | 195 |
| Matching normalized sequences | 195 | 195 |
| Illumina-only contigs | 0 | 0 |
| Reference-only contigs | 2385 | 3171 |
| Contigs with different lengths | 0 | 0 |
| Contigs with different normalized sequences | 0 | 0 |

Both references contain all 195 contigs present in the Illumina GRCh38 reference, with identical lengths and identical sequences after normalization.

The differences in contig composition are therefore attributable to additional sequences rather than missing or modified normalized Illumina contigs.

**Implications for Canvas input generation**

These results establish normalized sequence equivalence across the shared contigs, but do not establish equivalence of the complete references.

In particular, additional contigs may introduce further occurrences of otherwise unique 35-mers, potentially modifying the k-mer uniqueness annotation even within shared contigs.

Consequently:

- `GenomeSize.xml` should be regenerated to reflect the complete contig composition.
- `kmer.fa` should be regenerated using the complete reference sequence.
- `filter13.bed` and the reference ploidy VCFs can be reused because the relevant chromosome names, lengths and genomic coordinates are unchanged.

This distinction is particularly relevant when generating Canvas inputs for samples aligned to GRCh38 reference distributions containing additional decoy or alternative sequences.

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


## GenomeSize.xml generation and validation

The `GenomeSize.xml` file contains metadata describing the reference genome, including contig names, sequence lengths, known-base counts, sequence MD5 checksums, ploidy and chromosome classifications.

The aim of this step is to reproduce the `GenomeSize.xml` file distributed by Illumina, starting from the corresponding `genome.fa`.

### Generation using Pisces

Illumina provides a utility called `CreateGenomeSizeFile` as part of the [Pisces](https://github.com/Illumina/Pisces) project.

The version used in this investigation is [CreateGenomeSizeFile 5.2.10.49](https://github.com/Illumina/Pisces/releases/tag/v5.2.10.49).

Since this utility requires the legacy .NET Core 2.0 runtime, a Docker environment based on Ubuntu 18.04 is provided to isolate its dependencies.

#### Requirements

- Bash
- Docker
- GNU Coreutils
- Python 3 (for comparison and annotation)

#### Build the Docker image

```bash
docker build \
    -t create-genome-size:5.2.10.49 \
    containers/create-genome-size/
```

The Dockerfile downloads and installs both the Pisces utility and the required .NET runtime.

#### Generate GenomeSize.xml

```bash
bash bin/02a_create_genomesize.sh <reference.fa> <output_name> <GRCh37|GRCh38>
```

To reproduce the Illumina GRCh38 file:

```bash
bash bin/02a_create_genomesize.sh \
    references/illumina_GRCh38/WholeGenomeFasta/genome.fa \
    illumina_GRCh38 \
    GRCh38
```

The reference FASTA is mounted as read-only inside the container to prevent modification of the original sequence.

The generated XML is saved in:

```text
results/genome_size/illumina_GRCh38/GenomeSize.xml
```

### Comparison with the Illumina GenomeSize.xml

The script `bin/02b_comparegenomesize.py` compares two `GenomeSize.xml` files at the contig level.

```bash
python3 bin/02b_comparegenomesize.py <reference.xml> <generated.xml>
```

For the Illumina reference:

```bash
python3 bin/02b_comparegenomesize.py \
    references/illumina_GRCh38/WholeGenomeFasta/GenomeSize.xml \
    results/genome_size/illumina_GRCh38/GenomeSize.xml
```

The script identifies:

- Missing and additional contigs.
- Differences in sequence metadata.
- Differences in annotation metadata.
- Contigs with identical attributes.

The comparison is based on chromosome attributes associated with each contig name, independently of XML formatting and contig order.

#### Initial results

The XML generated by Pisces reproduces the sequence-derived metadata contained in the Illumina file. However, differences are observed in the assembly metadata and chromosome classifications.

| Attribute | Comparison result |
|---|---|
| `contigName` | Match |
| `totalBases` | Match |
| `knownBases` | Match |
| `md5` | Match |
| `fileName` | Match |
| `ploidy` | Match |
| `build` | Missing in generated XML |
| `species` | Missing in generated XML |
| `type` | Generated as `Unknown` |

For example, the comparison for chromosome 1 reports:

```text
Contig  Attribute  Reference     Generated
chr1    build      GRCh38        <missing>
chr1    species    Homo_sapiens  <missing>
chr1    type       Autosome      Unknown
```

These results indicate that Pisces can reproduce the sequence metadata, but additional processing is required to reproduce the chromosome annotations.

### GenomeSize.xml annotation

The script `bin/02c_annotate_genomesize.py` adds the missing metadata and assigns chromosome classifications according to contig names.

The following attributes are added or updated:

- `build`: GRCh37 or GRCh38, as specified by the user.
- `species`: Homo_sapiens.
- `type`: chromosome classification.

The chromosome classification rules are:

| Contig | Type |
|---|---|
| Chromosomes 1–22 | `Autosome` |
| Chromosomes X and Y | `Allosome` |
| Mitochondrial chromosome (M or MT) | `Mitochondria` |
| All other contigs | `Unknown` |

Both chromosome naming conventions, with and without the `chr` prefix, are supported.

All other existing chromosome attributes are preserved.

#### Usage

```bash
python3 bin/02c_annotate_genomesize.py \
    --input results/genome_size/illumina_GRCh38/GenomeSize.xml \
    --output results/genome_size/illumina_GRCh38/GenomeSize.annotated.xml \
    --build GRCh38
```

The annotated XML is saved separately to preserve the original Pisces-generated file.

#### Validation of the annotated XML

The comparison can then be repeated using the annotated XML:

```bash
python3 bin/02b_comparegenomesize.py \
    references/illumina_GRCh38/WholeGenomeFasta/GenomeSize.xml \
    results/genome_size/illumina_GRCh38/GenomeSize.annotated.xml
```

After this step the primary chromosomes (1-22, X, Y, M) match, while other elements still differ for type (Contig/Other) or Unknown. Further rules for the classification could be added to the annotation script if needed.

#### GenomeSize.xml generation for extended GRCh38 references

Following the shared-contig sequence comparison, the existing GenomeSize.xml generation and annotation procedure was applied to the NCBI and 1000 Genomes GRCh38 references without modifying the scripts.

The generated XML files were compared against the original Illumina GenomeSize.xml before and after annotation.

| Metric | NCBI GRCh38 | 1000 Genomes GRCh38 |
|---|---:|---:|
| Generated contigs | 2580 | 3366 |
| Missing contigs | 0 | 0 |
| Additional contigs | 2385 | 3171 |
| Sequence metadata differences | 0 | 0 |
| Annotation differences before correction | 585 | 585 |
| Annotation differences after correction | 170 | 170 |
| Fully matching contigs after correction | 25 | 25 |

The NCBI reference contains 2385 additional decoy contigs, while the 1000 Genomes reference contains 2385 decoy contigs, 261 alternative loci and 525 HLA sequences.

For both references, the annotation procedure successfully restored the `build` and `species` attributes and the chromosome types of the 22 autosomes, two allosomes and mitochondrial chromosome.

The remaining annotation differences are identical to those previously observed for the iGenomes reference: 169 contigs classified as `Contig` and one sequence (`chrEBV`) classified as `Other` in the Illumina XML remain classified as `Unknown`.

These results demonstrate that the existing GenomeSize.xml generation and annotation procedure can accommodate GRCh38 reference distributions with substantially different contig compositions without requiring reference-specific modifications.

The functional impact of non-primary contig classification remains to be assessed during Canvas execution.

#### GenomeSize.xml generation for hg19 and GRCh37 references

The investigation was extended to three additional reference distributions:

- Illumina hg19
- Illumina GRCh37
- iGenomes UCSC hg19

GenomeSize.xml files were generated using the existing generation procedure.

##### Chromosome name normalization

The initial comparison between the Illumina GRCh37 and iGenomes hg19 references reported all 25 chromosomes as missing and extra due to different chromosome naming conventions.

The `02b_comparegenomesize.py` script was therefore extended with an optional `--normalize-contig-names` argument, allowing equivalent canonical chromosome names to be compared across reference distributions.

The normalization handles the following naming conventions:

- `chr1`–`chr22` and `1`–`22`
- `chrX` and `X`
- `chrY` and `Y`
- `chrM`, `M`, `chrMT` and `MT`

Strict chromosome name comparison remains the default behaviour. Normalization is performed only during comparison and does not modify the input XML files or reference sequences.

##### Comparison results before annotation

| Original reference | Generated reference | Missing contigs | Extra contigs | Sequence metadata differences | Annotation differences |
|---|---|---:|---:|---:|---:|
| Illumina hg19 | Illumina hg19 | 0 | 0 | 0 | 25 |
| Illumina GRCh37 | Illumina GRCh37 | 0 | 0 | 0 | 25 |
| Illumina hg19 | iGenomes hg19 | 0 | 0 | 2 | 25 |
| Illumina GRCh37 | iGenomes hg19 | 0 | 0 | 5 | 25 |

For both Illumina references, the generated GenomeSize.xml files reproduce the original sequence metadata without differences. Unlike the GRCh38 results, the only annotation differences concern the chromosome `type` attribute.

##### Reference-specific sequence differences

After chromosome name normalization, the comparison between the iGenomes and Illumina references identified sequence metadata differences restricted to chromosome Y and the mitochondrial chromosome.

| Chromosome | Attribute | Illumina hg19 | Illumina GRCh37 | iGenomes hg19 |
|---|---|---:|---:|---:|
| Y | knownBases | 22984529 | 22984529 | 25653566 |
| MT | totalBases | 16571 | 16569 | 16571 |
| MT | knownBases | 16571 | 16568 | 16571 |

Both Illumina references have the same chromosome Y MD5 checksum, which differs from that of the iGenomes reference. The iGenomes reference contains 2669037 additional known bases on chromosome Y.

The mitochondrial sequence metadata match between Illumina hg19 and iGenomes hg19 but differ from Illumina GRCh37, including chromosome length and MD5 checksum.

These results demonstrate that chromosome name normalization enables meaningful comparisons across reference naming conventions without concealing underlying sequence metadata differences.

##### Build and species annotations

Unlike the Illumina GRCh38 GenomeSize.xml, the original Illumina hg19 and GRCh37 XML files do not contain `build` and `species` attributes. Their absence in the generated XML files therefore does not represent an annotation discrepancy.

Only the chromosome `type` attribute requires correction to reproduce the original annotations.

##### Mitochondrial reference differences

The mitochondrial sequence discrepancy between hg19 and GRCh37 reflects the use of different mitochondrial reference sequences.

The UCSC hg19 reference retains a mitochondrial sequence of 16571 bases, while GRCh37 uses the revised Cambridge Reference Sequence (rCRS), containing 16569 bases.

The generated sequence metadata correctly describe the respective input FASTA files. No correction is therefore required.

##### Investigation of chromosome Y sequence differences

Both Illumina hg19 and GRCh37 contain 2669037 fewer known bases on chromosome Y than the iGenomes hg19 reference.

Illumina documents the use of reference genomes in which the pseudoautosomal regions (PARs) of chromosome Y are hard-masked to reduce ambiguous read mapping between chromosomes X and Y.

The two PAR intervals were extracted from the Illumina and iGenomes hg19 reference FASTAs and their known and unknown bases were counted.

Coordinates are expressed as 1-based inclusive intervals.

| Region | Coordinates | Total bases | Illumina known bases | iGenomes known bases |
|---|---|---:|---:|---:|
| PAR1 | chrY:10001-2649520 | 2639520 | 0 | 2339520 |
| PAR2 | chrY:59034050-59363566 | 329517 | 0 | 329517 |
| Total | | 2969037 | 0 | 2669037 |

The iGenomes PAR1 interval already contains 300000 unknown bases, explaining why the difference in known-base counts is smaller than the combined length of the two PAR intervals.

To verify whether PAR masking entirely explains the chromosome Y sequence discrepancy, both chromosome sequences were converted to uppercase and the two PAR intervals of the iGenomes sequence were hard-masked in memory. The original reference FASTA was not modified.

The resulting MD5 checksums were:

```text
Illumina MD5:  1fa3474750af0948bdf97d5a0ee52e51
iGenomes MD5:  1e86411d73e6f00a10590f976be01623
Masked MD5:    1fa3474750af0948bdf97d5a0ee52e51
Exact match after PAR masking: True
```

The exact sequence match demonstrates that PAR masking fully accounts for the observed chromosome Y discrepancy between the Illumina and iGenomes hg19 references.

##### Implications for GenomeSize.xml generation

The mitochondrial and chromosome Y discrepancies reflect genuine differences between reference distributions rather than errors in GenomeSize.xml generation.

The generated sequence metadata should therefore be retained, ensuring that GenomeSize.xml describes the actual reference FASTA used for alignment.

Reference-specific k-mer masks must also be generated. The implications of using an unmasked chromosome Y reference for ploidy modelling and Canvas CNV calling remain to be evaluated.

Reference documentation: [Illumina – Reference Genomes](https://support.illumina.com/help/DRAGEN_Germline_Pipeline_v337_OLH_1000000083701/content/source/informatics/apps/refgenomes_swbs_appdraggp.htm).

##### Optional build and species annotations

Since the original Illumina hg19 and GRCh37 GenomeSize.xml files do not contain `build` and `species` attributes, the annotation script (`02c_annotate_genomesize.py`) was extended with two independent optional arguments:

- `--no-build`: skip build annotation.
- `--no-species`: skip species annotation.

The existing annotation behaviour for GRCh38 remains unchanged.

The three generated XML files were annotated using:

```bash
for NAME in illumina_hg19 illumina_GRCh37 igenomes_hg19; do
    OUT="results/genome_size/${NAME}"

    python3 bin/02c_annotate_genomesize.py \
        --input "${OUT}/GenomeSize.xml" \
        --output "${OUT}/GenomeSize_annotated.xml" \
        --no-build \
        --no-species
done
```

##### Final comparison after annotation

| Original reference | Generated reference | Matching contigs | Sequence metadata differences | Annotation differences |
|---|---|---:|---:|---:|
| Illumina hg19 | Illumina hg19 | 25/25 | 0 | 0 |
| Illumina GRCh37 | Illumina GRCh37 | 25/25 | 0 | 0 |
| Illumina hg19 | iGenomes hg19 | 24/25 | 2 | 0 |
| Illumina GRCh37 | iGenomes hg19 | 23/25 | 5 | 0 |

All comparisons were performed with chromosome name normalization enabled.

The generated and annotated GenomeSize.xml files reproduce all compared attributes of the original Illumina hg19 and GRCh37 XML files.

For the iGenomes hg19 reference, the remaining sequence metadata differences are fully explained by chromosome Y PAR masking and the different mitochondrial reference sequences.

These differences are intentionally retained because the generated GenomeSize.xml must describe the actual input reference FASTA.

The generation and annotation procedure therefore supports both GRCh37 and GRCh38 reference distributions without requiring changes to the underlying generation tool. Functional validation during Canvas execution remains necessary.

## K-mer uniqueness mask generation

`kmer.fa` file is a reference FASTA annotated with information about the uniqueness of 35-mers across the reference genome.

The uniqueness information is encoded using nucleotide letter case:

| Letter case | Meaning |
|---|---|
| Uppercase | Unique 35-mer starting at the corresponding position. |
| Lowercase | Non-unique or invalid 35-mer starting at the corresponding position. |

The uniqueness calculation also accounts for reverse-complement sequences.

### Generation using Canvas

Canvas provides the `FlagUniqueKmers` utility for generating the k-mer uniqueness mask from a reference FASTA.

The version initially used in this investigation is [Canvas 1.40.0.1613](https://github.com/Illumina/canvas/releases/tag/1.40.0.1613%2Bmaster).

The utility is distributed as `FlagUniqueKmers.dll` within the `Tools/FlagUniqueKmers/` directory of the Canvas release.

A dedicated Docker image is provided to run the utility using the legacy .NET Core 2.0 runtime.

### Requirements

- Bash
- Docker
- GNU Coreutils

### Build the Docker image

The Docker image extends the environment previously created for the Pisces `CreateGenomeSizeFile` utility, reusing its .NET Core runtime.

If the base image has not already been built:

```bash
docker build \
    -t create-genome-size:5.2.10.49 \
    containers/create-genome-size/
```

Build the Canvas image:

```bash
docker build \
    -t canvas:1.40.0.1613 \
    containers/canvas-1.40/
```

### Generate kmer.fa

The script `bin/03a_createkmer.sh` executes the containerized `FlagUniqueKmers` utility.

```bash
bash bin/03a_createkmer.sh <reference.fa> <output_name>
```

To regenerate the k-mer uniqueness mask using the original Illumina GRCh38 reference:

```bash
bash bin/03a_createkmer.sh \
    references/illumina_GRCh38/WholeGenomeFasta/genome.fa \
    illumina_GRCh38
```

The input reference is mounted as read-only to prevent modification of the original FASTA.

The generated file is saved in:

```text
results/kmer_creation/1.40/illumina_GRCh38/kmer.fa
```

### Computational considerations

Full-genome k-mer generation is computationally expensive in terms of execution time and memory usage.

For this reason, smaller references are useful for testing software environments and execution scripts before processing the entire genome.

Generated k-mer FASTA files are excluded from version control due to their size.


### K-mer uniqueness mask comparison

The script `bin/03b_comparekmer.py` compares two k-mer FASTA files, accounting for both nucleotide sequences and the uniqueness information encoded by letter case.

For each genomic position, the script distinguishes between:

| Comparison | Interpretation |
|---|---|
| Identical nucleotide and case | Agreement between the two masks |
| Different nucleotides, ignoring case | Nucleotide sequence discrepancy |
| Uppercase in the reference, lowercase in the generated file | Unique in the reference, non-unique in the generated mask |
| Lowercase in the reference, uppercase in the generated file | Non-unique in the reference, unique in the generated mask |

The script processes one contig at a time to limit memory consumption and uses SAMtools to extract sequences from indexed FASTA files.

#### Requirements

- Python 3
- SAMtools

Missing or outdated FASTA indexes are generated automatically.

#### Usage

```bash
python3 bin/03b_compare_kmer.py <reference.fa> <generated.fa> [options]
```

Available options:

| Option | Description |
|---|---|
| `--all-contigs` | Compare all contigs shared by the two FASTA files. |
| `--other-contigs` | Compare only non-primary contigs. |
| `--max-diffs` | Maximum number of individual differences displayed per contig (default: 5). |

By default, the comparison is restricted to primary chromosomes, including autosomes, allosomes and mitochondria.

To compare the published Illumina k-mer mask with the mask regenerated using Canvas 1.40:

```bash
python3 -u bin/03b_compare_kmer.py \
    references/illumina_GRCh38/kmer.fa \
    results/kmer_creation/1.40/illumina_GRCh38/kmer.fa \
    --all-contigs \
    | tee results/kmer_creation/1.40/illumina_GRCh38/comparison.txt
```

#### Comparison output

The script reports individual differences, per-contig statistics and an overall summary containing:

- Number of contigs compared.
- Number of matching contigs.
- Number of contigs with differences.
- Total nucleotide differences.
- Number of positions classified as unique only in the reference mask.
- Number of positions classified as unique only in the generated mask.
- Total case differences.

### Comparison results: Canvas 1.40

The k-mer uniqueness mask regenerated using Canvas 1.40 was compared against the publicly distributed Illumina GRCh38 `kmer.fa` across all 195 contigs.

#### Overall results

| Metric | Result |
|---|---:|
| Contigs compared | 195 |
| Matching contigs | 81 |
| Contigs with differences | 114 |
| Nucleotide differences | 0 |
| Published unique, generated non-unique | 19,043,054 |
| Published non-unique, generated unique | 0 |
| Total case differences | 19,043,054 |

No nucleotide differences were detected when ignoring letter case, confirming that the regenerated k-mer FASTA reproduces the nucleotide sequence of the published Illumina file.

However, substantial differences were detected in the uniqueness information encoded by letter case.

#### Distribution of differences

| Chromosome group | Case differences |
|---|---:|
| Autosomes | 12,193,004 |
| Allosomes | 6,374,408 |
| Mitochondria | 0 |
| Non-primary contigs | 475,642 |
| **Total** | **19,043,054** |

The differences are not uniformly distributed across the reference genome:

- Chromosomes 1–12 match the published Illumina mask.
- The first discrepancy is observed at position `chr13:70441854`.
- All remaining autosomes contain discrepancies.
- Both sex chromosomes contain substantial discrepancies.
- The mitochondrial chromosome matches.
- Several non-primary contigs also contain discrepancies.

#### Discussion

Two observations are particularly noteworthy.

First, the discrepancies exhibit a non-uniform distribution across the reference genome, with complete agreement for chromosomes 1–12 and the first difference occurring approximately 70.44 Mb into chromosome 13.

Second, all discrepancies occur in the same direction: positions classified as unique in the published Illumina mask are classified as non-unique in the regenerated mask. No positions exhibit the opposite behavior.

Since the regenerated mask was produced directly from the reference FASTA distributed by Illumina, these differences cannot be attributed to differences between the input reference sequences.

The distribution and directionality of the discrepancies suggest a systematic difference in the behavior of the k-mer uniqueness algorithm, potentially associated with software version, duplicate handling or the sequential processing of genomic coordinates.

#### Integer overflow hypothesis

The location of the first discrepancy is particularly interesting when considering the cumulative length of the chromosomes in the reference FASTA.

Considering the contig order of the Illumina reference, this threshold is reached approximately 70.44 Mb into chromosome 13, quite close to the position of the first observed discrepancy (`chr13:70441854`).

This observation led to the hypothesis that a historical implementation of `FlagUniqueKmers` used a signed 32-bit integer to store cumulative genomic positions, potentially resulting in integer overflow during full-genome processing.

Such an overflow could explain both the distribution of the discrepancies across the reference genome and their systematic directionality.

To investigate this hypothesis, several steps were undertaken:

- Calculation of the genomic position corresponding to the signed 32-bit integer limit.
- Inspection of selected discrepant positions in the published and regenerated k-mer masks.
- Independent verification of 35-mer uniqueness by searching the reference genome for both the forward sequence and its reverse complement.
- Investigation of the Canvas source code and its version history to identify changes in the representation of genomic coordinates.
- Inspection of historical `FlagUniqueKmers` executables to determine the data types used in different Canvas releases.
- Development of controlled experiments using synthetic reference sequences to investigate integer overflow and duplicate k-mer handling.
- Regeneration of the full GRCh38 k-mer mask using a historical Canvas implementation.

The objective of these experiments is to determine whether integer overflow can explain the observed discrepancies and whether the behavior of the historical implementation can reproduce the publicly distributed Illumina k-mer uniqueness mask.

#### Calculation of the integer overflow boundary

The position at which the cumulative genomic coordinate exceeds the maximum signed 32-bit integer value was calculated using the contig lengths and order reported in the Illumina FASTA index.

```bash
awk -v limit=2147483647 '
{
    if (cumulative + $2 > limit) {
        printf "Contig: %s\n", $1
        printf "Cumulative offset: %.0f\n", cumulative
        printf "Local position at INT32_MAX (0-based): %.0f\n", limit - cumulative
        printf "First overflowing position (1-based): %.0f\n", limit - cumulative + 2
        exit
    }

    cumulative += $2
}' references/illumina_GRCh38/WholeGenomeFasta/genome.fa.fai
```

Results:

```text
Contig: chr13
Cumulative offset: 2077042982
Local position at INT32_MAX (0-based): 70440665
First overflowing position (1-based): 70440667
```

Assuming zero-based cumulative genomic coordinates, the first overflowing position is only 1,187 bases before the first observed discrepancy.

| Event | Genomic position (1-based) |
|---|---|
| First overflowing position | chr13:70440667 |
| First observed discrepancy | chr13:70441854 |
| Distance | 1,187 bp |

An exact correspondence between the overflow boundary and the first discrepancy is not necessarily expected. The first observable discrepancy would instead occur when an affected genomic coordinate is involved in an operation that incorrectly handles the overflowed value, such as updating the uniqueness status of a duplicated k-mer.

#### Independent verification of k-mer uniqueness

`bin/03c_checkkmer.py` extracts a k-mer from a specified genomic position and searches the entire reference genome for exact occurrences of both the sequence and its reverse complement.

The FASTA is processed in overlapping chunks to limit memory consumption while ensuring that occurrences spanning chunk boundaries are detected.

Requirements:

- Python 3
- SAMtools

Usage:

```bash
python3 bin/03c_checkkmer.py \
    --fasta <reference.fa> \
    --chr <chromosome> \
    --pos <position>
```

Optional arguments:

| Argument | Description |
|---|---|
| `--k` | K-mer length (default: 35). |
| `--max-hits` | Maximum number of individual occurrences displayed (default: 20). |

The first discrepant position was investigated using:

```bash
python3 -u bin/03c_checkkmer.py \
    --fasta references/illumina_GRCh38/WholeGenomeFasta/genome.fa \
    --chr chr13 \
    --pos 70441854
```

Results:

```text
Region:             chr13:70441854-70441888
K-mer:              TAAATAGTGCTGCAATAAACATACTTGTGCATGTA
Reverse complement: TACATGCACAAGTATGTTTATTGCAGCACTATTTA

Hit 1: chr13:70441854 (+)
Hit 2: chrX:34774759 (-)

=== Results ===
Forward occurrences:                     1
Reverse-complement occurrences:          1
Total occurrences:                       2
RESULT: Non-unique 35-mer
```

The independent search identifies two occurrences of the 35-mer across the reference genome, confirming that it is non-unique.

#### Inspection of individual mask annotations

`bin/03d_inspectkmer.sh` allows direct comparison of selected genomic regions in two k-mer FASTA files.

Requirements:

- Bash
- SAMtools
- GNU Coreutils

Usage:

```bash
bash bin/03d_inspectkmer.sh \
    <reference_kmer.fa> <generated_kmer.fa> \
    <region> [region ...]
```

Both occurrences identified by the independent uniqueness search were inspected:

```bash
bash bin/03d_inspectkmer.sh \
    references/illumina_GRCh38/kmer.fa \
    results/kmer_creation/1.40/illumina_GRCh38/kmer.fa \
    chr13:70441854-70441854 \
    chrX:34774759-34774759
```

Results:

```text
=== chr13:70441854-70441854 ===
FASTA 1: T
FASTA 2: t
CASE DIFFERENCE

=== chrX:34774759-34774759 ===
FASTA 1: t
FASTA 2: t
MATCH
```

| Occurrence | Published Illumina | Canvas 1.40 | Expected classification |
|---|---|---|---|
| chr13:70441854 (+) | Unique | Non-unique | Non-unique |
| chrX:34774759 (-) | Non-unique | Non-unique | Non-unique |

#### Discussion

The verification confirms that the first discrepancy corresponds to an incorrect uniqueness annotation in the published Illumina mask.

Only the first occurrence of the duplicate k-mer is affected. The subsequent occurrence is correctly classified as non-unique by both masks.

This asymmetric behavior suggests that the algorithm responsible for generating the published mask may have successfully detected the duplicate but failed to update the uniqueness status of its earlier occurrence.

Together, the following observations support the integer overflow hypothesis:

- The first discrepancy occurs shortly after the signed 32-bit integer boundary.
- No discrepancies are observed on chromosomes preceding that boundary.
- All 19,043,054 mask discrepancies occur in the same direction.
- Independent sequence analysis confirms that the first discrepant k-mer is non-unique.
- The published mask correctly annotates its later occurrence but incorrectly annotates its earlier occurrence.

These observations motivate an investigation of historical Canvas implementations, focusing on the representation of cumulative genomic coordinates and the handling of previously encountered k-mers during duplicate detection.


#### Identification of a historical Canvas release

To experimentally reproduce the integer overflow behavior, a historical version of `FlagUniqueKmers` containing the signed 32-bit `GenomePosition` counter was required.

The [Canvas GitHub repository](https://github.com/Illumina/canvas) was cloned and the declaration of `GenomePosition` inspected across the available Git tags:

```bash
git clone https://github.com/Illumina/canvas.git
cd canvas

while IFS= read -r tag; do
    declaration=$(git grep -h -E \
        'private (int|long) GenomePosition;' \
        "$tag" -- '*KmerChecker.cs' 2>/dev/null || true)

    printf "%-30s %s\n" "$tag" "$declaration"
done < <(git tag | sort -V)
```

The relevant results are summarized below:

| Git tag | GenomePosition type |
|---|---|
| `v1.11.0` | Int32 |
| `1.19.1` | Int32 |
| `v1.25.0` | Int32 |
| `1.28.0.272` | Int32 |
| `1.29.0` | Int32 |
| `1.30.0-test` | Int32 |
| `1.30.0.722+master` | Int64 |
| Subsequent examined tags | Int64 |

Based on these results, Canvas 1.29 was initially selected and downloaded from the official GitHub releases:

```bash
mkdir -p releases/Canvas-1.29

wget https://github.com/Illumina/canvas/releases/download/1.29.0/Canvas-1.29_x64.tar.gz \
    -O releases/Canvas-1.29_x64.tar.gz

tar -xzf releases/Canvas-1.29_x64.tar.gz \
    -C releases/Canvas-1.29 \
    && rm releases/Canvas-1.29_x64.tar.gz
```

The compiled assembly was inspected using `monodis`:

```bash
monodis --fields \
    releases/Canvas-1.29/Tools/FlagUniqueKmers/FlagUniqueKmers.dll \
    | grep GenomePosition
```

The compiled assembly already contained a signed 64-bit counter:

```text
7: int64 GenomePosition: private
```

The assembly metadata was inspected to verify the version:

```bash
monodis --assembly \
    Canvas-1.29/Tools/FlagUniqueKmers/FlagUniqueKmers.dll
```

```text
Name:          FlagUniqueKmers
Version:       1.29.0.277
```

This revealed a discrepancy between the source code associated with the `1.29.0` Git tag and the distributed binary.

An earlier release, Canvas 1.11, was therefore downloaded:

```bash
mkdir -p releases/Canvas-1.11

wget https://github.com/Illumina/canvas/releases/download/v1.11.0/Canvas-1.11.0_x64.zip \
    -O releases/Canvas-1.11.0_x64.zip

unzip releases/Canvas-1.11.0_x64.zip \
    -d releases/Canvas-1.11 \
    && rm releases/Canvas-1.11.0_x64.zip
```

Inspection of the compiled executable confirmed that it retained the signed 32-bit counter:

```bash
monodis --fields \
    releases/Canvas-1.11/1.11.0/Tools/FlagUniqueKmers/FlagUniqueKmers.exe \
    | grep GenomePosition
```

```text
7: int32 GenomePosition: private
```

Canvas 1.11 was consequently selected for the experimental reproduction of the integer overflow behavior.

>For convenience, the original FlagUniqueKmers assemblies are included in this repository, allowing direct inspection without downloading the complete Canvas distributions.

#### Adjustment of the maximum dictionary capacity

The historical `FlagUniqueKmers` implementation defines a maximum dictionary capacity of 400 million entries:

```csharp
static private int MaxDictEntries = 400000000;
Dictionary<string, long> Kmers = new Dictionary<string, long>();
```

Depending on the amount of available RAM, this limit may be too high, causing the application to run out of memory during a pass before reaching the limit, or at the end of the pass before starting the next one.

Reducing the maximum dictionary capacity allows the algorithm to process the reference in smaller batches at the cost of an increased number of passes and longer execution times.

##### Patching the dictionary limit

To adjust the dictionary[`patchKmerLimit.cs`](bin/patches/patchKmerLimit.cs), was developed using the `Mono.Cecil` library.

The utility:

- Reads the original compiled assembly.
- Locates the `FlagUniqueKmers.KmerChecker` class and its static constructor (`.cctor`).
- Identifies the IL instruction containing the original dictionary limit of 400 million entries.
- Replaces its operand with a user-specified positive integer.
- Verifies that exactly one instruction has been modified.
- Writes the modified assembly to a separate output file.

##### Compilation of the patching utility

The utility can be compiled within the Canvas 1.11 Docker environment using the Mono C# compiler and `Mono.Cecil`:

```bash
docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/bin/patches:/patching" \
    --entrypoint mcs \
    canvas:1.11.0 \
    -r:/usr/lib/mono/gac/Mono.Cecil/0.11.1.0__0738eb9f132ed756/Mono.Cecil.dll \
    -out:/patching/patchKmerLimit.exe \
    /patching/patchKmerLimit.cs
```

##### Application of the patch

For example, to reduce the maximum dictionary capacity to 80 million entries:

```bash
mkdir -p patches/Canvas-1.11/dict80M

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/bin/patches:/patching:ro" \
    -v "$PWD/patches:/patches" \
    --entrypoint mono \
    canvas:1.11.0 \
    /patching/patchKmerLimit.exe \
    /opt/FlagUniqueKmers/FlagUniqueKmers.exe \
    /patches/Canvas-1.11/dict80M/FlagUniqueKmers.exe \
    80000000
```

Expected output:

```text
Patched MaxDictEntries: 400000000 -> 80000000
```

The modification can be verified by inspecting the IL instructions of the patched executable:

```bash
monodis patches/Canvas-1.11/dict80M/FlagUniqueKmers.exe \
    | grep -B 2 'stsfld.*MaxDictEntries'
```

```text
IL_0007:  ldc.i4 80000000
IL_000c:  stsfld int32 FlagUniqueKmers.KmerChecker::MaxDictEntries
```

The dictionary capacity can therefore be adjusted according to the memory available on the execution system, while retaining the historical integer overflow behavior required for this investigation.

#### Attempt to regenerate the full GRCh38 k-mer mask

Following the adjustment of the maximum dictionary capacity, an attempt was made to regenerate the full GRCh38 k-mer mask using Canvas 1.11.

The algorithm eventually became trapped in an infinite loop, repeatedly performing additional passes without completing the uniqueness annotation.

This behavior was observed when processing chromosome 13, where the cumulative genomic position exceeds the maximum value of a signed 32-bit integer. This observation further supported the integer overflow hypothesis and suggested that the overflow might also interfere with the termination of the multipass algorithm.

Investigating this behavior directly on the full human reference was computationally expensive.

To isolate the effects of integer overflow, two small synthetic references were generated and an additional patching utility was developed to initialize the genomic position counter close to `Int32.MaxValue`.

#### Generation of synthetic test references

To isolate the effects of integer overflow, two deterministic synthetic references were generated using a fixed random seed.

| Reference | Generator | Purpose |
|---|---|---|
| `TwoChromOverflowTest` | [`multichromref.py`](bin/test_references/multichromref.py) | Investigation of duplicate k-mer handling after integer overflow |
| `MultipassOverflowTest` | [`multipasstest.py`](bin/test_references/multipasstest.py) | Investigation of multipass processing after integer overflow |

The references can be generated using:

```bash
python3 bin/test_references/multichromref.py
python3 bin/test_references/multipasstest.py
```

Both references contain 40 initial `N` bases, allowing the genomic position counter to overflow before encountering the first valid 35-mer when initialized sufficiently close to the signed 32-bit integer limit.

The first reference consists of two chromosomes containing three valid 35-mers each, with one 35-mer shared between the two chromosomes.

The second reference consists of a single chromosome containing four distinct valid 35-mers. By reducing the dictionary capacity below four entries, the algorithm can be forced to perform multiple processing passes on a very small reference.

#### Controlled reproduction of integer overflow

To reproduce the integer overflow [`patchGenomePosition.cs`](bin/patches/patchGenomePosition.cs).

The utility locates the initialization of `GenomePosition` within `KmerChecker.Main` and replaces its initial value of zero with a user-specified integer. It verifies that the field is a signed 32-bit integer and that exactly one initialization instruction is modified, leaving subsequent counter increments unchanged.

##### Compilation of the patching utility

```bash
docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/bin/patches:/patching" \
    --entrypoint mcs \
    canvas:1.11.0 \
    -r:/usr/lib/mono/gac/Mono.Cecil/0.11.1.0__0738eb9f132ed756/Mono.Cecil.dll \
    -out:/patching/patchGenomePosition.exe \
    /patching/patchGenomePosition.cs
```

##### Application of the patch

The genomic position counter was initialized to `2147483627` (`Int32.MaxValue - 20`), causing integer overflow after 21 increments.

```bash
mkdir -p patches/Canvas-1.11/overflow_test

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/bin/patches:/patching:ro" \
    -v "$PWD/patches:/patches" \
    --entrypoint mono \
    canvas:1.11.0 \
    /patching/patchGenomePosition.exe \
    /opt/FlagUniqueKmers/FlagUniqueKmers.exe \
    /patches/Canvas-1.11/overflow_test/FlagUniqueKmers.exe \
    2147483627
```

The modification can be verified using:

```bash
monodis patches/Canvas-1.11/overflow_test/FlagUniqueKmers.exe \
    | grep -B 3 'stfld.*GenomePosition'
```

Since the synthetic references contain 40 initial `N` bases, the genomic position counter overflows before encountering the first valid 35-mer.

##### Investigation of duplicate k-mer handling

The `TwoChromOverflowTest` reference was processed using both the original and the patched Canvas 1.11 executables.

The original executable was used as a control:

```bash
mkdir -p results/kmer_creation/1.11/TwoChromOverflowTest/control

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/references/TwoChromOverflowTest:/reference:ro" \
    -v "$PWD/results/kmer_creation/1.11/TwoChromOverflowTest/control:/output" \
    canvas:1.11.0 \
    /reference/genome.fa \
    /output/kmer.fa
```

The experiment was repeated using the executable with the modified genomic position initialization:

```bash
mkdir -p results/kmer_creation/1.11/TwoChromOverflowTest/overflow

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/patches/Canvas-1.11/overflow_test/FlagUniqueKmers.exe:/opt/FlagUniqueKmers/FlagUniqueKmers.exe:ro" \
    -v "$PWD/references/TwoChromOverflowTest:/reference:ro" \
    -v "$PWD/results/kmer_creation/1.11/TwoChromOverflowTest/overflow:/output" \
    canvas:1.11.0 \
    /reference/genome.fa \
    /output/kmer.fa
```

The resulting k-mer masks were compared using:

```bash
python3 -u bin/03b_comparekmer.py \
    results/kmer_creation/1.11/TwoChromOverflowTest/control/kmer.fa \
    results/kmer_creation/1.11/TwoChromOverflowTest/overflow/kmer.fa \
    --all-contigs
```

##### Results

The comparison identified a single difference in the uniqueness annotation at position `chrA:41`.

| Metric | Result |
|---|---:|
| Contigs compared | 2 |
| Matching contigs | 1 |
| Contigs with differences | 1 |
| Nucleotide differences | 0 |
| Control unique, overflow non-unique | 0 |
| Control non-unique, overflow unique | 1 |
| Total case differences | 1 |

The annotations of the two occurrences of the shared 35-mer were:

| Position | Control | Overflow |
|---|---|---|
| `chrA:41` | `a` (non-unique) | `A` (unique) |
| `chrB:41` | Non-unique | Non-unique |

##### Discussion

In the control experiment, both occurrences of the duplicated 35-mer were correctly annotated as non-unique.

In the overflow experiment, the first occurrence was incorrectly annotated as unique, while the second occurrence remained correctly annotated as non-unique.

This behavior is consistent with the historical duplicate-handling implementation:

```csharp
long oldPos = Kmers[key];

if (oldPos >= 0)
{
    // Mark the previous occurrence as non-unique.
}
```

Following integer overflow, the genomic position of the first occurrence becomes negative before being stored in the dictionary. When the duplicated k-mer is subsequently encountered, the condition `oldPos >= 0` is not satisfied, preventing the first occurrence from being marked as non-unique.

The current occurrence, however, is still correctly marked as non-unique.

This experimentally reproduces the asymmetric annotation previously observed for the duplicated 35-mer at `chr13:70441854` and `chrX:34774759` in the Illumina GRCh38 k-mer mask.

The experiment therefore confirms that the signed 32-bit integer overflow can produce the observed incorrect uniqueness annotations.

However, it does not yet explain the failure of the algorithm to terminate during full-genome processing. This behavior is investigated separately using the `MultipassOverflowTest` reference.


##### Investigation of multipass processing

To investigate the infinite loop observed during full-genome processing at chr13, the `MultipassOverflowTest` reference was processed using a dictionary capacity of two entries.

Since the reference contains four distinct valid 35-mers, this configuration forces the algorithm to perform multiple processing passes.

Two patched executables were generated using the previously described patching utilities:

| Executable | MaxDictEntries | Initial GenomePosition |
|---|---:|---:|
| `dict2` | 2 | 0 |
| `dict2_overflow` | 2 | 2147483627 |

The control executable was generated by applying only the dictionary capacity patch. The overflow executable was generated by subsequently applying the genomic position initialization patch.

###### Control experiment

```bash
mkdir -p results/kmer_creation/1.11/MultipassOverflowTest/control

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/patches/Canvas-1.11/dict2/FlagUniqueKmers.exe:/opt/FlagUniqueKmers/FlagUniqueKmers.exe:ro" \
    -v "$PWD/references/MultipassOverflowTest:/reference:ro" \
    -v "$PWD/results/kmer_creation/1.11/MultipassOverflowTest/control:/output" \
    canvas:1.11.0 \
    /reference/genome.fa \
    /output/kmer.fa
```

The control experiment successfully completed after two processing passes:

```text
>>>Pass 1: flagged 2 unique kmers
>>>Pass 2: flagged 2 unique kmers

Flagging complete
Output written to /output/kmer.fa
```

###### Overflow experiment

The experiment was repeated using the executable containing both patches. A two-second timeout was introduced to prevent uncontrolled execution.

```bash
mkdir -p results/kmer_creation/1.11/MultipassOverflowTest/overflow

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/patches/Canvas-1.11/dict2_overflow/FlagUniqueKmers.exe:/opt/FlagUniqueKmers/FlagUniqueKmers.exe:ro" \
    -v "$PWD/references/MultipassOverflowTest:/reference:ro" \
    -v "$PWD/results/kmer_creation/1.11/MultipassOverflowTest/overflow:/output" \
    --entrypoint timeout \
    canvas:1.11.0 \
    2s mono /opt/FlagUniqueKmers/FlagUniqueKmers.exe \
    /reference/genome.fa \
    /output/kmer.fa \
    > results/kmer_creation/1.11/MultipassOverflowTest/overflow/run.log 2>&1
```

Unlike the control experiment, the overflow experiment repeatedly performed additional passes without flagging any unique k-mers.

An excerpt from the end of the execution log is shown below:

```text
>>>Pass 95865: flagged 0 unique kmers
>>>Pass 95866: flagged 0 unique kmers
>>>Pass 95867: flagged 0 unique kmers
```

###### Results

| Metric | Control | Overflow |
|---|---:|---:|
| Dictionary capacity | 2 | 2 |
| Distinct valid 35-mers | 4 | 4 |
| Unique k-mers flagged per pass | 2 | 0 |
| Processing passes observed | 2 | 95867 |
| Successful termination | Yes | No |

###### Discussion

The historical implementation contains an additional check during the finalization of dictionary entries at the end of each processing pass:

```csharp
long oldPos = Kmers[key];

if (oldPos < 0)
    continue;
```

This condition is intended to exclude dictionary entries corresponding to k-mers already identified as non-unique.

However, following integer overflow, valid genomic positions are also represented by negative integers. Consequently, these positions are incorrectly skipped and are not marked as finished.

When the dictionary capacity is insufficient to process all distinct k-mers in a single pass, the algorithm requires additional passes. Since the overflowed positions are never finalized, subsequent passes repeatedly process the same unfinished positions without making progress.

This experimentally reproduces the apparent infinite loop previously observed during full-genome processing at chr13.

Together, the two controlled experiments demonstrate two distinct consequences of the signed 32-bit integer overflow:

- Incorrect annotation of the first occurrence of duplicated k-mers.
- Failure of multipass processing to finalize unique k-mers and terminate.

To regenerate the historical Illumina k-mer mask using a reduced dictionary capacity, the multipass bookkeeping must therefore be corrected while preserving the incorrect duplicate-handling behavior associated with integer overflow.


#### Correction of multipass bookkeeping

The controlled experiments demonstrated that integer overflow affects both duplicate k-mer annotation and the termination of multipass processing.

To reproduce the historical Illumina k-mer mask, the termination problem must be resolved while preserving the incorrect duplicate annotation behavior.

The [`patchBookkeeping.cs`](bin/patches/patchBookkeeping.cs) patch modifies only the end-of-pass bookkeeping:

- Replaces the negative-position check with an explicit check for the duplicate sentinel (`-1`).
- Recovers the unsigned genomic coordinate represented by the overflowed signed 32-bit integer.
- Compensates for the artificial starting offset used in the synthetic experiments.
- Uses a 64-bit integer for cumulative chromosome offsets during finalization.

The `GenomePosition` field remains a signed 32-bit integer, and the duplicate-handling instructions remain unchanged.

##### Compilation of the patching utility

```bash
docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/bin/patches:/patching" \
    --entrypoint mcs \
    canvas:1.11.0 \
    -r:/usr/lib/mono/gac/Mono.Cecil/0.11.1.0__0738eb9f132ed756/Mono.Cecil.dll \
    -out:/patching/patchBookkeeping.exe \
    /patching/patchBookkeeping.cs
```

##### Application of the patch

The bookkeeping patch was applied to the executable previously used to reproduce the multipass termination failure:

```bash
mkdir -p patches/Canvas-1.11/dict2_overflow_bookkeeping

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/bin/patches:/patching:ro" \
    -v "$PWD/patches:/patches" \
    --entrypoint mono \
    canvas:1.11.0 \
    /patching/patchBookkeeping.exe \
    /patches/Canvas-1.11/dict2_overflow/FlagUniqueKmers.exe \
    /patches/Canvas-1.11/dict2_overflow_bookkeeping/FlagUniqueKmers.exe \
    2147483627
```

##### Validation of multipass termination

The `MultipassOverflowTest` experiment was repeated using the bookkeeping-patched executable.

```bash
mkdir -p results/kmer_creation/1.11/MultipassOverflowTest/bookkeeping

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/patches/Canvas-1.11/dict2_overflow_bookkeeping/FlagUniqueKmers.exe:/opt/FlagUniqueKmers/FlagUniqueKmers.exe:ro" \
    -v "$PWD/references/MultipassOverflowTest:/reference:ro" \
    -v "$PWD/results/kmer_creation/1.11/MultipassOverflowTest/bookkeeping:/output" \
    canvas:1.11.0 \
    /reference/genome.fa \
    /output/kmer.fa
```

Unlike the previous overflow experiment, the patched executable terminated successfully.

Comparison against the control experiment identified no nucleotide or case differences.

##### Validation of historical duplicate annotation

To verify that the bookkeeping correction did not alter the historical duplicate-handling behavior, the same patch was applied to the executable used in the `TwoChromOverflowTest` experiment.

```bash
mkdir -p patches/Canvas-1.11/overflow_bookkeeping

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/bin/patches:/patching:ro" \
    -v "$PWD/patches:/patches" \
    --entrypoint mono \
    canvas:1.11.0 \
    /patching/patchBookkeeping.exe \
    /patches/Canvas-1.11/overflow_test/FlagUniqueKmers.exe \
    /patches/Canvas-1.11/overflow_bookkeeping/FlagUniqueKmers.exe \
    2147483627
```

The two-chromosome reference was processed again using the resulting executable.

| Reference | Comparison | Nucleotide differences | Case differences |
|---|---|---:|---:|
| MultipassOverflowTest | Control vs. bookkeeping | 0 | 0 |
| TwoChromOverflowTest | Overflow vs. bookkeeping | 0 | 0 |
| TwoChromOverflowTest | Control vs. bookkeeping | 0 | 1 |

The single difference against the two-chromosome control remained at `chrA:41`, where the first occurrence of the duplicated 35-mer was incorrectly annotated as unique.

##### Discussion

The controlled experiments demonstrate that the bookkeeping correction resolves the multipass termination problem while preserving the historical integer overflow behavior responsible for incorrect duplicate annotation.

The patched executable can therefore be used to investigate whether the historical Illumina GRCh38 k-mer mask can be reproduced using a reduced dictionary capacity.

For full-genome processing, the artificial genomic position offset must be set to zero.

#### Reproduction of the historical Illumina GRCh38 k-mer mask

Following the identification of the integer overflow bug and the correction of the multipass bookkeeping, the full Illumina GRCh38 reference was processed using the historical Canvas 1.11 implementation.

The following configuration was used for the initial successful reproduction:

| Parameter | Value |
|---|---|
| Canvas version | 1.11.0 |
| K-mer length | 35 |
| Maximum dictionary capacity | 60,000,000 |
| GenomePosition type | Int32 |
| Initial GenomePosition | 0 |
| Multipass bookkeeping | Corrected |
| Historical duplicate-handling behavior | Preserved |

The initial successful reproduction was performed using a source-level bookkeeping patch followed by recompilation of the historical implementation.

The generated k-mer mask was compared against the original Illumina mask using `03b_compare_kmer.py`, including all reference contigs.

##### Results

```text
============================================================
FINAL SUMMARY
============================================================
Contigs compared:                               195
Matching contigs:                               195
Contigs with differences:                         0
Total nucleotide differences:                     0
Total downloaded unique, generated non-unique:    0
Total downloaded non-unique, generated unique:    0
Total case differences:                           0
```

Comparison with the initial regeneration attempt using Canvas 1.40:

| Metric | Canvas 1.40 | Patched Canvas 1.11 |
|---|---:|---:|
| Contigs compared | 195 | 195 |
| Matching contigs | 81 | 195 |
| Contigs with differences | 114 | 0 |
| Nucleotide differences | 0 | 0 |
| Case differences | 19,043,054 | 0 |

##### Discussion

The reconstructed k-mer mask exhibits complete nucleotide and case agreement with the original Illumina GRCh38 k-mer mask across all 195 contigs.

These results strongly support the hypothesis that the discrepancies observed when regenerating the mask using Canvas 1.40 originate from the historical signed 32-bit integer overflow in `FlagUniqueKmers`.

By preserving the historical duplicate-handling behavior while correcting the multipass bookkeeping, it was possible to reproduce the original uniqueness annotations using a reduced dictionary capacity.

To eliminate potential discrepancies between the publicly available source code and the distributed Canvas executables, an equivalent bookkeeping patch was subsequently implemented directly at the assembly level using `Mono.Cecil`.

The assembly-level implementation was successfully validated using both synthetic overflow references. Independent full-genome validation of this implementation remains in progress.

### 4. Filter BED (`filter13.bed`)

The Illumina `filter13.bed` contains 24 intervals corresponding to the centromeric regions of chromosomes 1–22, X and Y.

The coordinates were compared against the [GRCh38 modeled regions annotation](https://www.ncbi.nlm.nih.gov/projects/genome/assembly/grc/human/data/38/Modeled_regions_for_GRCh38.tsv) provided by the Genome Reference Consortium (GRC).

All 24 centromere coordinates match the GRC annotation exactly.

>The original Illumina file retains the 1-based start coordinates of the GRC annotation without converting them to the standard 0-based BED convention. This behavior is intentionally preserved during reproduction.

#### Generation

The GRC annotation is downloaded using `00_download_refs.sh`.

The script [`04a_createfilter.sh`](bin/04a_createfilter.sh) generates the filter BED by selecting the centromeric regions, adding the `chr` prefix and labeling each interval as `centromere`.

```bash
bash bin/04a_createfilter.sh
```

#### Validation

The generated filter was compared against the original Illumina file:

```bash
diff -u \
    references/illumina_GRCh38/filter13.bed \
    results/filter_creation/GRC_GRCh38/filter13.bed
```

The comparison returned no differences, confirming exact reproduction of the original Illumina `filter13.bed`.

The original filter can therefore be reused for GRCh38 references sharing the same primary chromosome coordinates and naming conventions.

#### Optional inclusion of heterochromatic regions

The GRC annotation also contains an additional modeled heterochromatic region on chromosome 7 (`HET7`), which is not included in the original Illumina filter.

Given the repetitive nature of heterochromatic sequences and their potential impact on read mapping and copy number estimation, the generation script provides an optional argument to include this region:

```bash
bash bin/04a_createfilter.sh --all-regions
```

This generates `filter13_extended.bed`, containing the original 24 centromeric intervals and the additional heterochromatic interval:

```text
chr7	61377789	61528020	heterochromatin
```

The extended filter follows the same coordinate convention as the original Illumina file.

The impact of including this additional region on Canvas performance has not been evaluated. The centromere-only filter therefore remains the default.


#### Investigation of filter13.bed for hg19 and GRCh37

The investigation was extended to the original Illumina hg19 and GRCh37 exclusion filters.

Both files contain 416 exclusion intervals, compared with only 24 intervals in the GRCh38 version. After chromosome name normalization, the hg19 and GRCh37 filters are identical, including interval coordinates and annotations.

Unlike the GRCh38 filter, which contains only centromeric regions, the hg19 and GRCh37 filters contain:

- Explicit centromere intervals.
- Extended exclusion intervals encompassing centromeres and surrounding regions.
- Additional intervals labelled `filter13`.
- Numerous unannotated exclusion intervals.

##### Assembly gap annotations

In GRCh37, centromeres are represented by assembly gaps rather than modeled sequences, as introduced in GRCh38.

The UCSC hg19 assembly gap table was therefore selected as the annotation source for the investigation:

https://hgdownload.soe.ucsc.edu/goldenPath/hg19/database/gap.txt.gz

The table contains several categories of assembly gaps, including centromeres, heterochromatin, clone gaps, contig gaps, short arms and telomeres.

The download and decompression of this annotation file were integrated into `00_download_refs.sh`.

##### Comparison of assembly gaps and exclusion intervals

The `04b_comparefilter.py` script was introduced to compare UCSC assembly gap annotations against Canvas exclusion BED files.

The script:

- Restricts the comparison to the 24 primary nuclear chromosomes.
- Normalizes chromosome names to support both UCSC and GRCh naming conventions.
- Interprets interval coordinates using the standard zero-based, half-open BED convention.
- Calculates the number of bases covered by the overlapping exclusion intervals without double-counting overlapping regions.
- Supports selecting individual gap categories through the optional `--category` argument.
- Reports individual interval comparisons and summary statistics for each gap category.

Each annotated gap is assigned one of four comparison statuses:

| Status | Description |
|---|---|
| EXACT | An exclusion interval has identical start and end coordinates. |
| COVERED | The annotated gap is fully covered by one or more exclusion intervals, without an exact coordinate match. |
| PARTIAL | Only part of the annotated gap is covered. |
| NOT_COVERED | The annotated gap does not overlap any exclusion interval. |

##### Centromere comparison

The centromere-specific comparison was performed using:

```bash
python3 bin/04b_comparefilter.py \
    references/UCSC_hg19/gap.txt \
    references/illumina_hg19/filter13.bed \
    --category centromere
```

All 24 centromeres were found to be fully covered by the Illumina exclusion filter.

| Total centromeres | Exact | Covered | Partial | Not covered |
|---:|---:|---:|---:|---:|
| 24 | 17 | 7 | 0 | 0 |

The seven centromeres contained within larger exclusion intervals are:

| Chromosome | UCSC centromere | Illumina exclusion interval |
|---|---|---|
| chr1 | 121535434–124535434 | 121353623–142542394 |
| chr6 | 58830166–61830166 | 58753131–61887716 |
| chr11 | 51644205–54644205 | 51569059–54799555 |
| chr15 | 17000000–20000000 | 0–20052798 |
| chr16 | 35335801–38335801 | 35271805–46500223 |
| chr17 | 22263006–25263006 | 22258903–25303219 |
| chr20 | 26369569–29369569 | 26280165–29470984 |

All seven intervals are explicitly labelled `covers centromere` in the original Illumina file.

##### Comparison of all assembly gap categories

The comparison was subsequently extended to all assembly gap categories by omitting the `--category` argument:

```bash
python3 bin/04b_comparefilter.py \
    references/UCSC_hg19/gap.txt \
    references/illumina_hg19/filter13.bed
```

| Category | Total | Exact | Covered | Partial | Not covered |
|---|---:|---:|---:|---:|---:|
| Centromere | 24 | 17 | 7 | 0 | 0 |
| Clone | 107 | 0 | 49 | 0 | 58 |
| Contig | 163 | 0 | 64 | 0 | 99 |
| Heterochromatin | 12 | 0 | 4 | 0 | 8 |
| Short arm | 5 | 0 | 2 | 0 | 3 |
| Telomere | 46 | 0 | 12 | 0 | 34 |
| **Total** | **357** | **17** | **138** | **0** | **202** |

Of the 357 assembly gaps located on the primary nuclear chromosomes, 155 are fully covered by the Illumina exclusion filter, while 202 are not covered. No partially covered gaps were identified under the coordinate convention used for this comparison.

Some of the extended centromeric exclusion intervals can be explained by the presence of adjacent assembly gaps.

For example:

- On chromosome 1, the exclusion interval encompasses the centromere, an adjacent clone gap and an 18 Mb heterochromatic region.
- On chromosome 16, the exclusion interval encompasses the centromere, two adjacent clone gaps and an 8 Mb heterochromatic region.
- On chromosome 15, the exclusion interval encompasses the centromere, the short arm and the telomeric gap.

However, assembly gap annotations alone are insufficient to reproduce the original Illumina filter. Many assembly gaps are not explicitly excluded, and additional exclusion intervals cannot be explained solely by assembly gaps.

Several consecutive exclusion intervals have variable lengths and adjacent or nearly adjacent boundaries, suggesting a possible relationship with genomic binning or empirical coverage filtering. This hypothesis remains to be investigated.

##### Conclusions and further investigation

The UCSC hg19 assembly gap table provides a validated annotation source for GRCh37 centromere coordinates, but does not explain the complete set of historical Illumina exclusion intervals.

Further investigation will distinguish between two objectives:

- Generation of assembly-specific exclusion filters based on annotated centromeres, heterochromatin and optionally other assembly gaps.
- Reconstruction of the historical Illumina hg19 and GRCh37 exclusion filters.

The same assembly gap comparison procedure can also be applied to GRCh38 using the corresponding UCSC hg38 gap table.

The historical selection criteria for the additional Illumina exclusion intervals remain unresolved. Consequently, newly generated annotation-based filters should not be considered equivalent to the original 416-interval filter without further functional validation.


#### Comparison with UCSC hg38 annotations

The investigation was extended to the UCSC hg38 annotation tables to further characterize the original Illumina GRCh38 exclusion filter.

Two additional annotation sources were downloaded:

- Assembly gap annotations: https://hgdownload.soe.ucsc.edu/goldenPath/hg38/database/gap.txt.gz
- Centromere model annotations: https://hgdownload.soe.ucsc.edu/goldenPath/hg38/database/centromeres.txt.gz

Unlike hg19, where centromeres are represented by assembly gaps, hg38 describes centromere models in a separate annotation table.

The `04b_compare_filter.py` script was therefore extended with an optional `--format` argument to support both UCSC annotation formats:

- `--format gap`: UCSC assembly gap table (default).
- `--format centromeres`: UCSC centromere model table.

##### Comparison of centromere models

The comparison was performed using:

```bash
python3 bin/04b_compare_filter.py \
    references/UCSC_hg38/centromeres.txt \
    references/illumina_GRCh38/filter13.bed \
    --format centromeres \
    --category centromere
```

| Total model intervals | Exact | Covered | Partial | Not covered |
|---:|---:|---:|---:|---:|
| 109 | 0 | 87 | 21 | 1 |

The UCSC table describes individual centromere model sequences, whereas the Illumina filter contains a single exclusion interval per nuclear chromosome encompassing the corresponding centromeric region.

The 21 partially covered intervals each differ by exactly one base at their start coordinate. This is consistent with the previously identified coordinate convention discrepancy: the original Illumina GRCh38 filter retains the 1-based start coordinates from the GRC modeled regions table, whereas UCSC annotations use zero-based, half-open coordinates.

The only completely uncovered model interval is:

```text
chr7    61377788    61528020
```

This corresponds to the HET7 modeled heterochromatic region in the GRC annotation table:

```text
HET7    7    61377789    61528020
```

Although included in the UCSC centromere model table, this interval is classified as heterochromatin in the GRC modeled regions table and is not included in the original Illumina GRCh38 exclusion filter.

These results are consistent with the previous exact reproduction of the Illumina GRCh38 filter using the GRC modeled regions table.

##### Comparison of assembly gaps

The assembly gap comparison was performed using:

```bash
python3 bin/04b_compare_filter.py \
    references/UCSC_hg38/gap.txt \
    references/illumina_GRCh38/filter13.bed
```

| Category | Total | Exact | Covered | Partial | Not covered |
|---|---:|---:|---:|---:|---:|
| Contig | 285 | 0 | 119 | 0 | 166 |
| Heterochromatin | 11 | 0 | 0 | 0 | 11 |
| Scaffold | 254 | 0 | 92 | 0 | 162 |
| Short arm | 5 | 0 | 0 | 0 | 5 |
| Telomere | 48 | 0 | 0 | 0 | 48 |
| **Total** | **603** | **0** | **211** | **0** | **392** |

Of the 603 assembly gaps located on the primary nuclear chromosomes, 211 are fully contained within the Illumina centromeric exclusion intervals.

The covered gaps belong exclusively to the `contig` and `scaffold` categories and are included as a consequence of their location within the excluded centromeric regions.

None of the annotated heterochromatin, short arm or telomere gaps are covered by the original Illumina GRCh38 filter.

##### Comparison between GRCh37 and GRCh38 exclusion strategies

The original Illumina filters differ substantially in their scope.

| Property | hg19 / GRCh37 | GRCh38 |
|---|---:|---:|
| Exclusion intervals | 416 | 24 |
| Assembly gaps on primary nuclear chromosomes | 357 | 603 |
| Fully covered assembly gaps | 155 | 211 |
| Uncovered assembly gaps | 202 | 392 |
| Heterochromatin gaps covered | 4/12 | 0/11 |

While the historical hg19 and GRCh37 filters contain numerous additional exclusion intervals of unresolved origin, the GRCh38 filter is restricted to centromeric regions.

The GRC modeled regions table remains the preferred annotation source for reproducing the original Illumina GRCh38 filter. The UCSC assembly gap tables provide complementary annotation sources for generating extended exclusion filters for both assemblies.

The functional impact of including additional assembly gaps or heterochromatic regions remains to be evaluated.

### 5. Reference ploidy VCFs

Canvas uses reference ploidy VCFs to specify genomic regions where the expected copy number differs from the default diploid state (`CN=2`).

The male and female ploidy VCFs provided in the nf-core `canvas/germline` module were used as reference templates.

#### Source of genomic coordinates

The coordinates used in the GRCh38 ploidy templates correspond to the pseudoautosomal regions (PARs) described by the [Genome Reference Consortium (GRC)](https://www.ncbi.nlm.nih.gov/grc/human).

| Region | Chromosome | Start | Stop |
|---|---|---:|---:|
| PAR1 | X | 10001 | 2781479 |
| PAR2 | X | 155701383 | 156030895 |
| PAR1 | Y | 10001 | 2781479 |
| PAR2 | Y | 56887903 | 57217415 |

Since no downloadable annotation table was identified, these coordinates were manually transcribed into `references/GRC_GRCh38/PAR_GRCh38.tsv`.

The chromosome lengths are obtained directly from the FASTA index (`genome.fa.fai`).

#### Reference ploidy configuration

Inspection of the Canvas source code (`PloidyInfo.cs` and `ReferencePloidy.cs`) confirmed that genomic regions without explicit ploidy records are assigned a default copy number of 2.

The nf-core templates implement the following reference ploidy configuration:

| Region | Male (XY) | Female (XX) |
|---|---:|---:|
| Autosomes | 2 | 2 |
| Chromosome X outside PARs | 1 | 2 |
| Chromosome X PARs | 2 | 2 |
| Chromosome Y | 1 | 0 |

Only regions with a reference copy number different from 2 are explicitly included in the VCF files.

#### Generation

The script [`05a_createploidy.py`](bin/05a_createploidy.py) generates both male and female ploidy VCFs using the following inputs:

- FASTA index containing chromosome names and lengths.
- Assembly-specific PAR annotation TSV.
- Output directory name.

```bash
python3 bin/05a_createploidy.py \
    references/illumina_GRCh38/WholeGenomeFasta/genome.fa.fai \
    references/GRC_GRCh38/PAR_GRCh38.tsv \
    GRCh38
```

The generated files are:

```text
results/ploidy_creation/GRCh38/
├── ploidy_male.vcf
└── ploidy_female.vcf
```


## References

- [Illumina Canvas — GitHub repository](https://github.com/Illumina/canvas)
- [Illumina Canvas — Public reference files](https://canvas-cnv-public.s3.amazonaws.com/)
- [nf-core — canvas_germline module](https://nf-co.re/modules/canvas_germline/)