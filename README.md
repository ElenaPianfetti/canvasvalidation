# Canvas-input-files

Investigation on the independent generation and validation of reference-specific inputs for the nf-core `canvas_germline` module.

## Background and objectives

[Canvas](https://github.com/Illumina/canvas) detects copy number variants (CNVs) from DNA sequencing data. The [nf-core module](https://nf-co.re/modules/canvas_germline/) uses its `SmallPedigree-WGS` mode for germline CNV detection.

This project investigates how to regenerate the reference files distributed by Illumina, explain discrepancies and enable analysis using alternative or custom references.

## Key findings

| Component | Result |
|---|---|
| Reference genomes | All 195 Illumina GRCh38 contigs match the three alternative GRCh38 references after sequence normalisation. |
| GenomeSize.xml | Exact compared attributes for Illumina hg19 and GRCh37; primary GRCh38 metadata reproduced, non-primary classifications has to be improved. |
| K-mer mask | Canvas 1.40 differs at 19,043,054 case annotations. Historical Canvas 1.11 with a source-level bookkeeping patch reproduces all 195 contigs with zero differences. |
| Exclusion filter | Exact GRCh38 reproduction from GRC annotations; historical hg19/GRCh37 filters remain partially explained. |
| Ploidy | GRCh38 male/female files match nf-core templates. |

## Technical investigations

The [investigations directory](docs/investigations/README.md) contains the main technical contributions of this project.

- **[Historical integer overflow in FlagUniqueKmers](docs/investigations/kmer_integer_overflow.md)** — investigation of a historical software defect through sequence analysis, binary inspection, controlled experiments and full-genome reproduction.
- [Reference-specific sequence differences](docs/investigations/reference_sequence_differences.md) — ambiguous bases, additional contigs, mitochondrial sequences and chromosome Y PAR masking.
- [Historical Illumina exclusion filters](docs/investigations/historical_exclusion_filters.md) — assembly annotations, coordinate conventions and exclusion strategies.

## Required inputs

| Sample-specific input | Purpose |
|---|---|
| BAM and BAI | Aligned WGS reads and index |
| Germline SNV VCF | Allelic ratios at heterozygous sites |

| Reference-specific input | Purpose |
|---|---|
| `genome.fa` | Alignment reference |
| `GenomeSize.xml` | Contig metadata and classifications |
| `kmer.fa` | 35-mer uniqueness annotations |
| `filter13.bed` | Excluded genomic regions |
| Ploidy VCF | Expected regional copy number |

## Quick start

Run commands from the repository root. Requirements: Bash, Docker, Python 3.9+, SAMtools, AWS CLI, wget, gzip and standard Linux utilities. Full-genome downloads and k-mer generation require substantial disk space, memory and processing time.

```bash
bash bin/00_download_refs.sh
```

The following example uses the original Illumina GRCh38 FASTA. Run it in a fresh checkout or use separate output names where supported to avoid replacing existing results. For other references, consult the component documentation before running the commands.

```bash
REF=references/illumina_GRCh38/WholeGenomeFasta/genome.fa

docker build -t create-genome-size:5.2.10.49 containers/create-genome-size/
docker build -t canvas:1.40.0.1613 containers/canvas-1.40/

bash bin/02a_create_genome_size.sh "$REF" illumina_GRCh38 GRCh38
python3 bin/02c_annotate_genome_size.py \
    --input results/genome_size/illumina_GRCh38/GenomeSize.xml \
    --output results/genome_size/illumina_GRCh38/GenomeSize_annotated.xml \
    --build GRCh38

bash bin/03a_create_kmer.sh "$REF" illumina_GRCh38
bash bin/04a_create_filter13.sh
```

For ploidy generation, first prepare the PAR annotation TSV as described in [ploidy documentation](docs/05_ploidy.md); the download script does not create it.

```bash
samtools faidx "$REF"
python3 bin/05_create_ploidy.py "$REF.fai" references/GRC_GRCh38/PAR_GRCh38.tsv GRCh38
```

The standard k-mer generation command uses Canvas 1.40 and does not reproduce the historical overflow defect. Historical reproduction is documented separately. Existing outputs may be overwritten by some generation scripts; the k-mer script refuses an existing output.

## Documentation

| Component | Documentation |
|---|---|
| Reference downloads and compatibility | [01 — Reference genomes](docs/01_reference_genomes.md) |
| XML generation and annotation | [02 — GenomeSize](docs/02_genome_size.md) |
| Uniqueness masks | [03 — K-mer masks](docs/03_kmer.md) |
| Exclusion intervals | [04 — Filters](docs/04_filter.md) |
| Ploidy templates | [05 — Ploidy](docs/05_ploidy.md) |

## Repository structure

```text
bin/           Generation, comparison and experimental patch utilities
containers/    Reproducible software environments
docs/          Usage, validation and technical investigations
releases/      Historical executables for inspection
references/    Downloaded and prepared input references
results/       Generated files and comparison reports
patches/       Local patched executables (experimental)
```

## Current status and limitations

The historical source-level k-mer reproduction is complete, the assembly-level Mono.Cecil patch is validated on synthetic references, with full-genome validation pending.

Extended references require their own uniqueness masks.

Historical GRCh37 exclusion filter reconstruction and GRCh37 ploidy generation remain incomplete.

End-to-end Canvas CNV validation is still required; matching reference files alone does not establish equivalent CNV calls.

## References

- [Illumina Canvas](https://github.com/Illumina/canvas)
- [Public Canvas reference files](https://canvas-cnv-public.s3.amazonaws.com/)
- [nf-core canvas_germline](https://nf-co.re/modules/canvas_germline/)
