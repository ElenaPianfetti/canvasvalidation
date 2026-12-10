# Reference genomes

## Sources

Four GRCh38 reference genomes are considered in this investigation.

| Directory            | Source               | Reference genome                                          |
| -------------------- | -------------------- | --------------------------------------------------------- |
| `illumina_GRCh38`    | Illumina Canvas      | GRCh38                                                    |
| `igenomes_hg38`      | AWS iGenomes         | UCSC hg38                                                 |
| `1000genomes_GRCh38` | 1000 Genomes Project | GRCh38 full analysis set plus decoy and HLA               |
| `ncbi_GRCh38`        | NCBI                 | GRCh38 no ALT plus hs38d1 analysis set (GCA_000001405.15) |

The Illumina reference is used as the baseline for comparison and validation.

Three GRCh37 reference genomes are considered.

| Directory         | Source          | Reference genome |
| ----------------- | --------------- | ---------------- |
| `illumina_GRCh37` | Illumina Canvas | GRCh37           |
| `illumina_hg19`   | Illumina Canvas | hg19             |
| `igenomes_hg19`   | AWS iGenomes    | UCSC hg19        |

## Download

All reference bundles, alternative FASTAs and downloadable annotations can be retrieved using:

```bash
bash bin/00_download_refs.sh
```

Files are stored in the `references/` directory. Historical Canvas releases are downloaded to `releases/` and the Canvas source history to `references/canvas_source/`. See the [setup instructions](../README.md#setup-and-reproduction).

The Canvas source checkout is pinned to [commit `7d032d8c43bb241cf62404c298d48bbd05cb1082`](https://github.com/Illumina/canvas/commit/7d032d8c43bb241cf62404c298d48bbd05cb1082). The full source history and tags are retained for the historical k-mer investigation. Existing checkouts with local changes must be cleaned or saved manually before the download script can proceed.

All reference FASTAs are stored as `genome.fa`, without modifying their sequence content. All seven downloaded genome references use `references/<reference>/Sequence/WholeGenomeFasta/genome.fa`, with their FASTA indexes, dictionaries and GenomeSize XML files (where available) in the same directory. The Illumina `kmer.fa`, `filter13.bed` and `dbsnp.vcf` remain at the reference root. Synthetic references and annotation downloads retain their existing layouts.

## Reference sources

- [Illumina Canvas public reference files](https://canvas-cnv-public.s3.amazonaws.com/)
- [AWS iGenomes — UCSC hg38](https://ngi-igenomes.s3.amazonaws.com/igenomes/Homo_sapiens/UCSC/hg38/Sequence/BWAIndex/genome.fa)
- [AWS iGenomes — UCSC hg19](https://ngi-igenomes.s3.amazonaws.com/igenomes/Homo_sapiens/UCSC/hg19/Sequence/BWAIndex/genome.fa)
- [1000 Genomes Project — GRCh38 full analysis set plus decoy and HLA](https://42basepairs.com/download/s3/1000genomes/technical/reference/GRCh38_reference_genome/GRCh38_full_analysis_set_plus_decoy_hla.fa)
- [NCBI — GRCh38 no ALT plus hs38d1 analysis set](https://ftp.ncbi.nlm.nih.gov/genomes/all/GCA/000/001/405/GCA_000001405.15_GRCh38/seqs_for_alignment_pipelines.ucsc_ids/GCA_000001405.15_GRCh38_no_alt_plus_hs38d1_analysis_set.fna.gz)

### Annotation downloads

The download script also retrieves the GRC GRCh38 modeled regions table, the UCSC hg19 and hg38 assembly gap tables, and the UCSC hg38 centromere model table. See [filter documentation](04_filter.md) for their roles and coordinate conventions. The GRCh38 PAR TSV is supplied in the repository as described in [ploidy documentation](05_ploidy.md).

## Compatibility checks

Before attempting to regenerate the reference-specific input files required by Canvas, the alternative reference genomes are compared against the corresponding reference provided by Illumina.

References based on the same assembly may differ in contig composition, contig order, nucleotide sequence and representation of ambiguous bases.

### Usage

The script `bin/01a_check_reference.sh` performs a series of comparisons between the Illumina reference and a selected alternative reference.

```bash
bash bin/01a_check_reference.sh <reference> <test> [--baseline BASELINE] [--normalize-contig-names]
```

Available references:

- `igenomes_hg38`
- `1000genomes_GRCh38`
- `ncbi_GRCh38`
- `igenomes_hg19`
- `illumina_hg19`
- `illumina_GRCh37`
- `illumina_GRCh38`

The default baseline is `illumina_GRCh38` for GRCh38 references and `illumina_hg19` for hg19/GRCh37 references. Use `--baseline` to select another Illumina reference in the same assembly family. Use `--normalize-contig-names` to compare canonical chromosome aliases (including mitochondrial M/MT), without changing the FASTAs.

```bash
bash bin/01a_check_reference.sh igenomes_hg19 all --baseline illumina_hg19 --normalize-contig-names
bash bin/01a_check_reference.sh illumina_GRCh37 all --baseline illumina_hg19 --normalize-contig-names
bash bin/01a_check_reference.sh igenomes_hg19 all --baseline illumina_GRCh37 --normalize-contig-names
```

The `fai` test reports counts of shared and exclusive contigs, length differences and shared-contig order instead of a full diff. Exit status 0 means agreement, 1 differences and 2 a handled error.

Available tests:

| Test         | Description                                                                                          |
| ------------ | ---------------------------------------------------------------------------------------------------- |
| `fai`        | Compare contig names, lengths and order using FASTA indexes.                                         |
| `dict`       | Compare per-contig sequence MD5 checksums using sequence dictionaries.                               |
| `chr1`       | Compare chromosome 1 sequences after conversion to uppercase.                                        |
| `normalized` | Compare all Illumina contigs after conversion to uppercase and replacement of non-ACGT bases with N. |
| `knownbases` | Compare the number of A, C, G and T bases in chromosome 1.                                           |
| `shared`     | Compare normalised sequences of shared contigs.                                                      |
| `all`        | Run all available comparisons.                                                                       |

Missing or outdated FASTA indexes and sequence dictionaries are generated automatically when required.

For example, to compare the contig structure of the three alternative references:

```bash
bash bin/01a_check_reference.sh igenomes_hg38 fai
bash bin/01a_check_reference.sh 1000genomes_GRCh38 fai
bash bin/01a_check_reference.sh ncbi_GRCh38 fai
```

To perform all comparisons for the iGenomes reference:

```bash
bash bin/01a_check_reference.sh igenomes_hg38 all
```

### Shared-contig comparisons

The `shared` test compares references with different contig sets without requiring identical contig order or composition.

This test:

- Identifies contigs present in both references.
- Reports contigs exclusive to either reference.
- Identifies shared contigs with different sequence lengths.
- Compares shared contigs of identical length using MD5 checksums after uppercase and IUPAC-to-N normalisation.

Unlike the strict reference comparison, the presence of additional or missing contigs does not cause the shared-contig test to fail.

For example, to compare shared contigs in the NCBI and 1000 Genomes GRCh38 references:

```bash
bash bin/01a_check_reference.sh ncbi_GRCh38 shared
bash bin/01a_check_reference.sh 1000genomes_GRCh38 shared
```

## Results

All three alternative GRCh38 references contain the 195 Illumina contigs with identical sequences after normalisation. See the [reference sequence investigation](investigations/reference_sequence_differences.md) for detailed results, comparison reports and implications for Canvas input generation.

## Automated reproduction

```bash
bash bin/experiments/reproduce_reference_comparison.sh
```

This runs the documented GRCh38 compatibility checks, all three hg19/GRCh37 pairwise comparisons with chromosome name normalisation, and the independent hg19 chromosome Y PAR masking experiment.

See the [reference sequence investigation](investigations/reference_sequence_differences.md#evidence) for the comparison reports.

Expected sequence differences are retained in the reports; the reproduction workflow continues when a comparison returns status 1.
