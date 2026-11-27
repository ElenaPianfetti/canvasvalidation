# Reference ploidy VCFs

## Background

Canvas uses reference ploidy VCFs to specify genomic regions where the expected copy number differs from the default diploid state (`CN=2`).

The male and female ploidy VCFs provided in the nf-core `canvas/germline` module were used as reference templates.

## Annotation source

The coordinates used in the GRCh38 ploidy templates correspond to the pseudoautosomal regions (PARs) described by the [Genome Reference Consortium (GRC)](https://www.ncbi.nlm.nih.gov/grc/human).

| Region | Chromosome | Start | Stop |
|---|---|---:|---:|
| PAR1 | X | 10001 | 2781479 |
| PAR2 | X | 155701383 | 156030895 |
| PAR1 | Y | 10001 | 2781479 |
| PAR2 | Y | 56887903 | 57217415 |

Since no downloadable annotation table was identified, these coordinates were manually transcribed into [`bin/data/PAR_GRCh38.tsv`](../bin/data/PAR_GRCh38.tsv).

The chromosome lengths are obtained directly from the FASTA index (`genome.fa.fai`).

## Ploidy configuration

Inspection of the Canvas source code (`PloidyInfo.cs` and `ReferencePloidy.cs`) confirmed that genomic regions without explicit ploidy records are assigned a default copy number of 2.

The nf-core templates implement the following reference ploidy configuration:

| Region | Male (XY) | Female (XX) |
|---|---:|---:|
| Autosomes | 2 | 2 |
| Chromosome X outside PARs | 1 | 2 |
| Chromosome X PARs | 2 | 2 |
| Chromosome Y | 1 | 0 |

Only regions with a reference copy number different from 2 are explicitly included in the VCF files.

## Usage

The PAR TSV is supplied in `bin/data/`. Create the FASTA index if needed:

```bash
samtools faidx references/illumina_GRCh38/WholeGenomeFasta/genome.fa
```

The script [`05_create_ploidy.py`](../bin/05_create_ploidy.py) generates both male and female ploidy VCFs using the following inputs:

- FASTA index containing chromosome names and lengths.
- Assembly-specific PAR annotation TSV.
- Output directory name.

```bash
python3 bin/05_create_ploidy.py \
    references/illumina_GRCh38/WholeGenomeFasta/genome.fa.fai \
    bin/data/PAR_GRCh38.tsv \
    GRCh38
```

The generated files are:

```text
results/ploidy_creation/GRCh38/
├── ploidy_male.vcf
└── ploidy_female.vcf
```

Both VCFs are reused if they exist and are nonempty. Add `--force` to regenerate them.

For automated generation and comparison, place the original nf-core templates in `references/nf-core_ploidy/` as `ploidy_male.vcf` and `ploidy_female.vcf`, then run:

```bash
bash bin/experiments/reproduce_ploidy.sh [--force]
```

The wrapper copies the supplied PAR table into `references/GRC_GRCh38/` if missing. The download script creates the nf-core directory but does not retrieve the templates.

## Validation and limitations

The generated GRCh38 male and female files were compared with the nf-core templates and match after whitespace normalisation (`diff -uwB`). They are not byte-for-byte identical. See [male VCF](../results/ploidy_creation/GRCh38/ploidy_male.vcf) and [female VCF](../results/ploidy_creation/GRCh38/ploidy_female.vcf). The generator uses X PAR intervals only, derives X/Y lengths from the FASTA index and preserves the historical template coordinate convention, including POS 0.

These are Canvas-specific templates, not a general-purpose standards-compliant VCF generator. GRCh37 generation and functional validation remain pending.
