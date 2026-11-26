# K-mer uniqueness masks

## Background

The `kmer.fa` file is a reference FASTA annotated with information about the uniqueness of 35-mers across the reference genome.

The uniqueness information is encoded using nucleotide letter case:

| Letter case | Meaning |
|---|---|
| Uppercase | Unique 35-mer starting at the corresponding position. |
| Lowercase | Non-unique or invalid 35-mer starting at the corresponding position. |

The uniqueness calculation also accounts for reverse-complement sequences.

## Requirements and setup

Canvas provides the `FlagUniqueKmers` utility for generating the k-mer uniqueness mask from a reference FASTA.

The standard generation script uses [Canvas 1.40.0.1613](https://github.com/Illumina/canvas/releases/tag/1.40.0.1613%2Bmaster).

The utility is distributed as `FlagUniqueKmers.dll` within the `Tools/FlagUniqueKmers/` directory of the Canvas release.

A dedicated Docker image is provided to run the utility using the legacy .NET Core 2.0 runtime.

**Requirements**

- Bash
- Docker
- GNU Coreutils

### Build the Docker images

The Docker image extends the environment previously created for the Pisces `CreateGenomeSizeFile` utility, reusing its .NET Core runtime.

If the base image has not already been built:

```bash
docker build -t create-genome-size:5.2.10.49 containers/create-genome-size/
```

Build the Canvas image:

```bash
docker build -t canvas:1.40.0.1613 containers/canvas-1.40/
```

## Usage

### Generate kmer.fa

The script `bin/03a_create_kmer.sh` executes the containerised `FlagUniqueKmers` utility.

```bash
bash bin/03a_create_kmer.sh <reference.fa> <output_name>
```

To regenerate the k-mer uniqueness mask using the original Illumina GRCh38 reference:

```bash
bash bin/03a_create_kmer.sh \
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

The generation script refuses to overwrite an existing `kmer.fa`. Generated k-mer FASTA files are excluded from version control due to their size.

## Validation utilities

### Compare masks

The script `bin/03b_compare_kmer.py` compares two k-mer FASTA files, accounting for both nucleotide sequences and the uniqueness information encoded by letter case.

For each genomic position, the script distinguishes between:

| Comparison | Interpretation |
|---|---|
| Identical nucleotide and case | Agreement between the two masks |
| Different nucleotides, ignoring case | Nucleotide sequence discrepancy |
| Uppercase in the reference, lowercase in the generated file | Unique in the reference, non-unique in the generated mask |
| Lowercase in the reference, uppercase in the generated file | Non-unique in the reference, unique in the generated mask |

The script processes one contig at a time to limit memory consumption and uses SAMtools to extract sequences from indexed FASTA files.

**Requirements**

- Python 3
- SAMtools

Missing or outdated FASTA indexes are generated automatically. Contigs are paired by exact name; unmatched contigs are reported. Exit status is 0 for agreement within the selected scope, 1 for differences (including selected unmatched contigs), and 2 for handled errors.

**Usage**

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

**Comparison output**

The script reports individual differences, per-contig statistics and an overall summary containing:

- Number of contigs compared.
- Number of matching contigs.
- Number of contigs with differences.
- Total nucleotide differences.
- Number of positions classified as unique only in the reference mask.
- Number of positions classified as unique only in the generated mask.
- Total case differences.

Comparison reports:

- [Canvas 1.40](../results/kmer_creation/1.40/illumina_GRCh38/comparison.txt)
- [Canvas 1.11 with source-level bookkeeping patch](../results/kmer_creation/1.11/dict60M_source_bookkeeping/illumina_GRCh38/comparison.txt)

### Check individual k-mers

`bin/03c_check_kmer.py` extracts a k-mer from a specified genomic position and searches the entire reference genome for exact occurrences of both the sequence and its reverse complement.

The start position is 1-based. The FASTA is processed in overlapping chunks to limit memory consumption while ensuring that occurrences spanning chunk boundaries are detected.

Requirements:

- Python 3
- SAMtools

Usage:

```bash
python3 bin/03c_check_kmer.py \
    --fasta <reference.fa> \
    --chr <chromosome> \
    --pos <position>
```

Optional arguments:

| Argument | Description |
|---|---|
| `--k` | K-mer length (default: 35). |
| `--max-hits` | Maximum number of individual occurrences displayed (default: 20). |

### Inspect individual positions

`bin/03d_inspect_kmer.sh` allows direct comparison of selected genomic regions in two k-mer FASTA files.

Requirements:

- Bash
- SAMtools
- GNU Coreutils

Usage:

```bash
bash bin/03d_inspect_kmer.sh <reference_kmer.fa> <generated_kmer.fa> <region> [region ...]
```

## Results and limitations

Canvas 1.40 reproduced the nucleotide sequence but differed at 19,043,054 case annotations.

The historical Canvas 1.11 source-level bookkeeping patch reproduced all 195 contigs exactly. The assembly-level patch has passed synthetic tests but full-genome validation is pending.

The standard generation script runs Canvas 1.40, not the historical patched executable. Historical reproduction intentionally retains incorrect duplicate annotations and is not a recommendation to use them for new masks. End-to-end CNV validation remains pending.

See the [integer overflow investigation](investigations/kmer_integer_overflow.md) and [Canvas 1.40 report](../results/kmer_creation/1.40/illumina_GRCh38/comparison.txt).
