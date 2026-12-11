# K-mer uniqueness masks

## Background

The `kmer.fa` file is a reference FASTA annotated with information about the uniqueness of 35-mers across the reference genome.

The uniqueness information is encoded using nucleotide letter case:

| Letter case | Meaning                                                              |
| ----------- | -------------------------------------------------------------------- |
| Uppercase   | Unique 35-mer starting at the corresponding position.                |
| Lowercase   | Non-unique or invalid 35-mer starting at the corresponding position. |

The uniqueness calculation also accounts for reverse-complement sequences.

## Setup

See the [shared setup instructions](../README.md#setup-and-reproduction).

Canvas provides the `FlagUniqueKmers` utility for generating the k-mer uniqueness mask from a reference FASTA.

The standard generation script uses [Canvas 1.40.0.1613](https://github.com/Illumina/canvas/releases/tag/1.40.0.1613%2Bmaster).

The utility is distributed as `FlagUniqueKmers.dll` within the `Tools/FlagUniqueKmers/` directory of the Canvas release.

### Docker container

Modern k-mer mask generation uses the publicly available nf-core Canvas container:

```text
quay.io/nf-core/canvas:1.40.0
```

The container provides the historical Canvas application and its .NET Core runtime.

The generation script automatically retrieves the image if it is not already available locally.

Alternatively, the image can be downloaded manually:

```bash
docker pull quay.io/nf-core/canvas:1.40.0
```

No custom container build is required for modern k-mer mask generation.

### Container validation

The FlagUniqueKmers application assemblies in the original custom container and the nf-core container have identical SHA-256 checksums:

`878dff977cd6390f190a0f35ce10577fcdff668e065c251a1b8536e85eae5394`

Functional equivalence was validated using a synthetic reference FASTA through both the standalone generation script and the Nextflow KMER

## Usage

### Generate kmer.fa

The script `bin/03a_create_kmer.sh` executes the containerised `FlagUniqueKmers` utility.

```bash
bash bin/03a_create_kmer.sh <reference.fa> <output_name> [--force]
```

To regenerate the k-mer uniqueness mask using the original Illumina GRCh38 reference:

```bash
bash bin/03a_create_kmer.sh \
    references/illumina_GRCh38/Sequence/WholeGenomeFasta/genome.fa \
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

The generation script reuses an existing nonempty `kmer.fa` unless `--force` is supplied. Generated k-mer FASTA files are excluded from version control due to their size.

## Validation utilities

### Compare masks

The script `bin/03b_compare_kmer.py` compares two k-mer FASTA files, accounting for both nucleotide sequences and the uniqueness information encoded by letter case.

For each genomic position, the script distinguishes between:

| Comparison                                                  | Interpretation                                            |
| ----------------------------------------------------------- | --------------------------------------------------------- |
| Identical nucleotide and case                               | Agreement between the two masks                           |
| Different nucleotides, ignoring case                        | Nucleotide sequence discrepancy                           |
| Uppercase in the reference, lowercase in the generated file | Unique in the reference, non-unique in the generated mask |
| Lowercase in the reference, uppercase in the generated file | Non-unique in the reference, unique in the generated mask |

The script processes one contig at a time to limit memory consumption and uses SAMtools to extract sequences from indexed FASTA files.

Missing or outdated FASTA indexes are generated automatically. Contigs are paired by exact name; unmatched contigs are reported. Exit status is 0 for agreement within the selected scope, 1 for differences (including selected unmatched contigs), and 2 for handled errors.

**Usage**

```bash
python3 bin/03b_compare_kmer.py <reference.fa> <generated.fa> [options]
```

Available options:

| Option            | Description                                                                 |
| ----------------- | --------------------------------------------------------------------------- |
| `--all-contigs`   | Compare all contigs shared by the two FASTA files.                          |
| `--other-contigs` | Compare only non-primary contigs.                                           |
| `--max-diffs`     | Maximum number of individual differences displayed per contig (default: 5). |

By default, the comparison is restricted to primary chromosomes, including autosomes, allosomes and mitochondria.

To compare the published Illumina k-mer mask with the mask regenerated using Canvas 1.40:

```bash
python3 -u bin/03b_compare_kmer.py \
    references/illumina_GRCh38/kmer.fa \
    results/kmer_creation/1.40/illumina_GRCh38/kmer.fa \
    --all-contigs \
    > results/kmer_creation/1.40/illumina_GRCh38/comparison.txt
```

**Comparison output**

The script reports individual differences, per-contig statistics and an overall summary containing:

- Number of contigs compared.
- Number of matching contigs.
- Number of contigs with differences.
- Total nucleotide differences.
- Number of positions classified as unique only in the reference mask.
- Number of positions classified as unique only in the generated mask.
- Total case differences.

### Check individual k-mers

`bin/03c_check_kmer.py` extracts a k-mer from a specified genomic position and searches the entire reference genome for exact occurrences of both the sequence and its reverse complement.

The start position is 1-based. The FASTA is processed in overlapping chunks to limit memory consumption while ensuring that occurrences spanning chunk boundaries are detected.

Usage:

```bash
python3 bin/03c_check_kmer.py \
    --fasta <reference.fa> \
    --chr <chromosome> \
    --pos <position>
```

Optional arguments:

| Argument     | Description                                                       |
| ------------ | ----------------------------------------------------------------- |
| `--k`        | K-mer length (default: 35).                                       |
| `--max-hits` | Maximum number of individual occurrences displayed (default: 20). |

### Inspect individual positions

`bin/03d_inspect_kmer.sh` allows direct comparison of selected genomic regions in two k-mer FASTA files.

Usage:

```bash
bash bin/03d_inspect_kmer.sh <reference_kmer.fa> <generated_kmer.fa> <region> [region ...]
```

## Historical generation

The independent legacy generator uses Canvas 1.11:

```bash
bash bin/03e_create_legacy_kmer.sh <reference_directory> <output_directory> [--patch PATCH] [--force]
```

The reference directory must contain `genome.fa`. Omit `--patch` for the unmodified executable. To reproduce the published Illumina GRCh38 mask, use the 85M bookkeeping patch prepared by `bin/patches/create_patches.sh`. See the [integer overflow investigation](investigations/kmer_integer_overflow.md#reproducibility-and-evidence) for the automated historical experiments.

## Limitations

The standard generation script uses Canvas 1.40. The published Illumina GRCh38 mask differs from the mask generated using this version due to historical software behaviour.

See the [integer overflow investigation](investigations/kmer_integer_overflow.md) for experimental results, comparison reports and reproduction of the historical mask.

Historical reproduction intentionally preserves incorrect uniqueness annotations. End-to-end CNV validation remains pending.
