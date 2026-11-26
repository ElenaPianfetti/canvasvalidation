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

Since no downloadable annotation table was identified, these coordinates were manually transcribed into `references/GRC_GRCh38/PAR_GRCh38.tsv`.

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

## Requirements

Python 3.9 or later and SAMtools if the FASTA index is missing.

## Usage

The PAR TSV must be prepared manually (it is not downloaded by `00_download_refs.sh`). Use a tab-separated header `Name`, `Chromosome`, `Start`, `Stop` and the four rows above. Create the FASTA index if needed:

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
    references/GRC_GRCh38/PAR_GRCh38.tsv \
    GRCh38
```

The generated files are:

```text
results/ploidy_creation/GRCh38/
├── ploidy_male.vcf
└── ploidy_female.vcf
```

## Validation and limitations

The generated GRCh38 male and female files were compared with the nf-core templates and reported to match. See [male VCF](../results/ploidy_creation/GRCh38/ploidy_male.vcf) and [female VCF](../results/ploidy_creation/GRCh38/ploidy_female.vcf). The generator uses X PAR intervals only, derives X/Y lengths from the FASTA index and preserves the historical template coordinate convention, including POS 0.

These are Canvas-specific templates, not a general-purpose standards-compliant VCF generator. GRCh37 generation and functional validation remain pending.
