# Reference genomes

## Sources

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

## Download

Requirements:

- AWS CLI
- wget
- gzip

All reference bundles, alternative FASTAs and downloadable annotations can be retrieved using:

```bash
bash bin/00_download_refs.sh
```

By default, the files are stored in the `references/` directory. An alternative destination can be specified:

```bash
bash bin/00_download_refs.sh /path/to/references
```

All reference FASTAs are stored as `genome.fa`, without modifying their sequence content. The original directory structure of the Illumina Canvas reference bundle is preserved.

## Reference sources

- [Illumina Canvas public reference files](https://canvas-cnv-public.s3.amazonaws.com/)
- [AWS iGenomes — UCSC hg38](https://ngi-igenomes.s3.amazonaws.com/igenomes/Homo_sapiens/UCSC/hg38/Sequence/BWAIndex/genome.fa)
- [AWS iGenomes — UCSC hg19](https://ngi-igenomes.s3.amazonaws.com/igenomes/Homo_sapiens/UCSC/hg19/Sequence/BWAIndex/genome.fa)
- [1000 Genomes Project — GRCh38 full analysis set plus decoy and HLA](https://42basepairs.com/download/s3/1000genomes/technical/reference/GRCh38_reference_genome/GRCh38_full_analysis_set_plus_decoy_hla.fa)
- [NCBI — GRCh38 no ALT plus hs38d1 analysis set](https://ftp.ncbi.nlm.nih.gov/genomes/all/GCA/000/001/405/GCA_000001405.15_GRCh38/seqs_for_alignment_pipelines.ucsc_ids/GCA_000001405.15_GRCh38_no_alt_plus_hs38d1_analysis_set.fna.gz)

### Annotation downloads

The download script also retrieves the GRC GRCh38 modeled regions table, the UCSC hg19 and hg38 assembly gap tables, and the UCSC hg38 centromere model table. See [filter documentation](04_filter.md) for their roles and coordinate conventions. The GRCh38 PAR TSV is prepared separately as described in [ploidy documentation](05_ploidy.md).

## Compatibility checks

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
| `shared` | Compare normalised sequences of shared contigs. |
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

## Results

### Contig structure

The comparison of FASTA indexes produced the following results:

| Reference | Contig names, lengths and order |
|---|---|
| `igenomes_hg38` | [Match](../results/reference_comparison/igenomes_hg38_all.txt) |
| `1000genomes_GRCh38` | [Different](../results/reference_comparison/1000genomes_GRCh38_fai.txt) |
| `ncbi_GRCh38` | [Different](../results/reference_comparison/ncbi_GRCh38_fai.txt) |

### Shared-contig sequence comparison

The `shared` test compares references with different contig sets without requiring identical contig order or composition.

This test:

- Identifies contigs present in both references.
- Reports contigs exclusive to either reference.
- Identifies shared contigs with different sequence lengths.
- Compares shared contigs of identical length using MD5 checksums after uppercase and IUPAC-to-N normalisation.

Unlike the strict reference comparison, the presence of additional or missing contigs does not cause the shared-contig test to fail.

The comparison was performed for the NCBI and 1000 Genomes GRCh38 references:

```bash
bash bin/01_check.sh ncbi_GRCh38 shared
bash bin/01_check.sh 1000genomes_GRCh38 shared
```

| Metric | NCBI GRCh38 | 1000 Genomes GRCh38 |
|---|---:|---:|
| Shared contigs | 195 | 195 |
| Matching normalised sequences | 195 | 195 |
| Illumina-only contigs | 0 | 0 |
| Reference-only contigs | 2385 | 3171 |
| Contigs with different lengths | 0 | 0 |
| Contigs with different normalised sequences | 0 | 0 |

Both references contain all 195 contigs present in the Illumina GRCh38 reference, with identical lengths and identical sequences after normalisation.

The differences in contig composition are therefore attributable to additional sequences rather than missing or modified normalised Illumina contigs.

The iGenomes hg38 reference matches all 195 Illumina contigs after uppercase and non-ACGT-to-N normalisation. See [sequence differences](investigations/reference_sequence_differences.md) for details.

Reports:  [iGenomes](../results/reference_comparison/igenomes_hg38_all.txt), [NCBI](../results/reference_comparison/ncbi_GRCh38_shared.txt), [1000 Genomes](../results/reference_comparison/1000genomes_GRCh38_shared.txt).

## Limitations

These results establish normalised sequence equivalence across the shared contigs, but do not establish equivalence of the complete references.

In particular, additional contigs may introduce further occurrences of otherwise unique 35-mers, potentially modifying the k-mer uniqueness annotation even within shared contigs.

Consequently:

- `GenomeSize.xml` should be regenerated to reflect the complete contig composition.
- `kmer.fa` should be regenerated using the complete reference sequence.
- `filter13.bed` and the reference ploidy VCFs are candidates for reuse when the relevant chromosome names, lengths and coordinates agree; functional equivalence has not yet been tested.

This distinction is particularly relevant when generating Canvas inputs for samples aligned to GRCh38 reference distributions containing additional decoy or alternative sequences.

The compatibility script currently supports GRCh38 comparisons only. Custom download destinations are not automatically used by the other scripts.
