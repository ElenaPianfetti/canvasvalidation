# GenomeSize.xml

## Background

The `GenomeSize.xml` file contains metadata describing the reference genome, including contig names, sequence lengths, known-base counts, sequence MD5 checksums, ploidy and chromosome classifications.

The aim of this step is to reproduce the `GenomeSize.xml` file distributed by Illumina, starting from the corresponding `genome.fa`.

### Generation using Pisces

Illumina provides a utility called `CreateGenomeSizeFile` as part of the [Pisces](https://github.com/Illumina/Pisces) project.

The version used in this investigation is [CreateGenomeSizeFile 5.2.10.49](https://github.com/Illumina/Pisces/releases/tag/v5.2.10.49).

Since this utility requires the legacy .NET Core 2.0 runtime, a Docker environment based on Ubuntu 18.04 is provided to isolate its dependencies.

## Usage

See the [shared setup instructions](../README.md#setup-and-reproduction). All annotated results use `GenomeSize_annotated.xml`.

### Generate the XML

```bash
docker build -t create-genome-size:5.2.10.49 containers/create-genome-size/
```

The Dockerfile downloads and installs both the Pisces utility and the required .NET runtime.

**Generate GenomeSize.xml**

```bash
bash bin/02a_create_genome_size.sh <reference.fa> <output_name> <GRCh37|GRCh38> [--force]
```

To reproduce the Illumina GRCh38 file:

```bash
bash bin/02a_create_genome_size.sh \
    references/illumina_GRCh38/Sequence/WholeGenomeFasta/genome.fa \
    illumina_GRCh38 \
    GRCh38
```

The reference FASTA is mounted as read-only inside the container to prevent modification of the original sequence.

The generated XML is saved in:

```text
results/genome_size/illumina_GRCh38/GenomeSize.xml
```

Existing nonempty XML files are reused unless `--force` is supplied.

### Annotate the XML

The script `bin/02c_annotate_genome_size.py` adds the missing metadata and assigns chromosome classifications according to contig names and, optionally, a reference GenomeSize.xml.

The following attributes are added or updated:

- `build`: GRCh37 or GRCh38, as specified by the user.
- `species`: Homo_sapiens.
- `type`: chromosome classification.

The chromosome classification rules are:

| Contig                                                            | Type                    |
| ----------------------------------------------------------------- | ----------------------- |
| Chromosomes 1–22                                                  | `Autosome`              |
| Chromosomes X and Y                                               | `Allosome`              |
| Mitochondrial chromosome (M or MT)                                | `Mitochondria`          |
| Non-primary contigs matching the reference XML by name and length | Type from reference XML |
| All other contigs                                                 | `Unknown`               |

Both chromosome naming conventions, with and without the `chr` prefix, are supported.

Only the `type` attribute is transferred from the reference XML. All other sequence metadata is preserved.

Additional sequences retain `Unknown` when no matching annotation is available. No further classification is attempted, as [Canvas selects autosomes and allosomes for processing](https://github.com/Illumina/canvas/blob/7d032d8c43bb241cf62404c298d48bbd05cb1082/Src/Canvas/Canvas/CanvasRunner.cs#L641).

```bash
python3 bin/02c_annotate_genome_size.py \
    --input results/genome_size/illumina_GRCh38/GenomeSize.xml \
    --output results/genome_size/illumina_GRCh38/GenomeSize_annotated.xml \
    --build GRCh38 \
    --reference references/illumina_GRCh38/Sequence/WholeGenomeFasta/GenomeSize.xml
```

Use `--no-build` and `--no-species` for historical hg19 and GRCh37 XMLs, which lack these attributes. `--build` is required unless `--no-build` is supplied; the two options are mutually exclusive. These flags skip annotation rather than remove existing attributes.

The annotation script accepts `--force` and otherwise reuses a nonempty output if it is at least as recent as the input XML and the optional reference XML. Use `--force` when changing annotation options.

The three generated XML files were annotated using:

```bash
for NAME in illumina_hg19 illumina_GRCh37 igenomes_hg19; do
    OUT="results/genome_size/${NAME}"

    python3 bin/02c_annotate_genome_size.py \
        --input "${OUT}/GenomeSize.xml" \
        --output "${OUT}/GenomeSize_annotated.xml" \
        --no-build \
        --no-species
done
```

## Validation

```bash
python3 bin/02b_compare_genome_size.py \
    --reference references/illumina_GRCh38/Sequence/WholeGenomeFasta/GenomeSize.xml \
    --generated results/genome_size/illumina_GRCh38/GenomeSize_annotated.xml
```

Both paths are required. The comparison ignores XML formatting and contig order and distinguishes sequence metadata from annotation differences. Optional `--normalize-contig-names` normalises canonical chromosome names only (including M/MT); strict comparison is the default. Exit status 0 indicates a match, 1 differences, and 2 a handled input error.

To reproduce generation, annotation and comparisons for all seven references:

```bash
bash bin/experiments/reproduce_genome_size.sh [--force]
```

The optional `--force` flag regenerates the XML outputs. Comparison reports use the baseline-specific names `<baseline>_diff.txt` and `<baseline>_diff_annotated.txt`.

## Results

### GRCh38

The XML generated by Pisces reproduces the sequence-derived metadata contained in the Illumina file. However, differences are observed in the assembly metadata and chromosome classifications.

| Attribute    | Comparison result        |
| ------------ | ------------------------ |
| `contigName` | Match                    |
| `totalBases` | Match                    |
| `knownBases` | Match                    |
| `md5`        | Match                    |
| `fileName`   | Match                    |
| `ploidy`     | Match                    |
| `build`      | Missing in generated XML |
| `species`    | Missing in generated XML |
| `type`       | Generated as `Unknown`   |

For example, the comparison for chromosome 1 reports:

```text
Contig  Attribute  Reference     Generated
chr1    build      GRCh38        <missing>
chr1    species    Homo_sapiens  <missing>
chr1    type       Autosome      Unknown
```

These results indicate that Pisces can reproduce the sequence metadata, but additional processing is required to reproduce the chromosome annotations.

The initial annotation matched the 25 primary chromosomes but left 170 non-primary classifications unresolved. The updated procedure transfers the 169 `Contig` classifications and the `Other` classification of `chrEBV` from the original Illumina XML. The annotated Illumina GRCh38 XML matches all 195 contigs across the compared attributes.

### Extended GRCh38 references

Following the shared-contig sequence comparison, the existing GenomeSize.xml generation and annotation procedure was applied to the NCBI and 1000 Genomes GRCh38 references.

The generated XML files were compared against the original Illumina GenomeSize.xml before and after annotation.

| Metric                                                  | NCBI GRCh38 | 1000 Genomes GRCh38 |
| ------------------------------------------------------- | ----------: | ------------------: |
| Generated contigs                                       |        2580 |                3366 |
| Missing contigs                                         |           0 |                   0 |
| Additional contigs                                      |        2385 |                3171 |
| Sequence metadata differences                           |           0 |                   0 |
| Annotation differences before correction                |         585 |                 585 |
| Annotation differences after initial annotation         |         170 |                 170 |
| Annotation differences after reference-based annotation |           0 |                   0 |
| Fully matching contigs after initial annotation         |          25 |                  25 |
| Fully matching contigs after reference-based annotation |         195 |                 195 |

The NCBI reference contains 2385 additional decoy contigs, while the 1000 Genomes reference contains 2385 decoy contigs, 261 alternative loci and 525 HLA sequences.

For both references, the annotation procedure successfully restored the `build` and `species` attributes and the chromosome types of the 22 autosomes, two allosomes and mitochondrial chromosome.

Reference-based annotation resolves these 170 differences on shared contigs. Additional sequences retain `Unknown` by design.

These results demonstrate that the existing GenomeSize.xml generation and annotation procedure can accommodate GRCh38 reference distributions with substantially different contig compositions without requiring reference-specific modifications.

### hg19 and GRCh37

**Before annotation**

| Original reference | Generated reference | Missing contigs | Extra contigs | Sequence metadata differences | Annotation differences |
| ------------------ | ------------------- | --------------: | ------------: | ----------------------------: | ---------------------: |
| Illumina hg19      | Illumina hg19       |               0 |             0 |                             0 |                     25 |
| Illumina GRCh37    | Illumina GRCh37     |               0 |             0 |                             0 |                     25 |
| Illumina hg19      | iGenomes hg19       |               0 |             0 |                             2 |                     25 |
| Illumina GRCh37    | iGenomes hg19       |               0 |             0 |                             5 |                     25 |

For both Illumina references, the generated GenomeSize.xml files reproduce the original sequence metadata without differences. Unlike the GRCh38 results, the only annotation differences concern the chromosome `type` attribute.

**After annotation**

| Original reference | Generated reference | Matching contigs | Sequence metadata differences | Annotation differences |
| ------------------ | ------------------- | ---------------: | ----------------------------: | ---------------------: |
| Illumina hg19      | Illumina hg19       |            25/25 |                             0 |                      0 |
| Illumina GRCh37    | Illumina GRCh37     |            25/25 |                             0 |                      0 |
| Illumina hg19      | iGenomes hg19       |            24/25 |                             2 |                      0 |
| Illumina GRCh37    | iGenomes hg19       |            23/25 |                             5 |                      0 |

All comparisons were performed with chromosome name normalisation enabled.

The generated and annotated GenomeSize.xml files reproduce all compared attributes of the original Illumina hg19 and GRCh37 XML files.

For the iGenomes hg19 reference, the remaining sequence metadata differences are fully explained by chromosome Y PAR masking and the different mitochondrial reference sequences.

These differences are intentionally retained because the generated GenomeSize.xml must describe the actual input reference FASTA.

The generation and annotation procedure therefore supports both GRCh37 and GRCh38 reference distributions without requiring changes to the underlying generation tool. Functional validation during Canvas execution remains necessary.

## Limitations

Sequence metadata must describe the actual alignment reference. See [reference sequence differences](investigations/reference_sequence_differences.md) for the mitochondrial and chromosome Y investigations.

## Comparison reports

| Reference                        | Before annotation                                                            | After annotation                                                                       |
| -------------------------------- | ---------------------------------------------------------------------------- | -------------------------------------------------------------------------------------- |
| Illumina GRCh38                  | [Report](../results/genome_size/illumina_GRCh38/illumina_GRCh38_diff.txt)    | [Report](../results/genome_size/illumina_GRCh38/illumina_GRCh38_diff_annotated.txt)    |
| iGenomes hg38                    | [Report](../results/genome_size/igenomes_hg38/illumina_GRCh38_diff.txt)      | [Report](../results/genome_size/igenomes_hg38/illumina_GRCh38_diff_annotated.txt)      |
| NCBI GRCh38                      | [Report](../results/genome_size/ncbi_GRCh38/illumina_GRCh38_diff.txt)        | [Report](../results/genome_size/ncbi_GRCh38/illumina_GRCh38_diff_annotated.txt)        |
| 1000 Genomes GRCh38              | [Report](../results/genome_size/1000genomes_GRCh38/illumina_GRCh38_diff.txt) | [Report](../results/genome_size/1000genomes_GRCh38/illumina_GRCh38_diff_annotated.txt) |
| Illumina hg19                    | [Report](../results/genome_size/illumina_hg19/illumina_hg19_diff.txt)        | [Report](../results/genome_size/illumina_hg19/illumina_hg19_diff_annotated.txt)        |
| Illumina GRCh37                  | [Report](../results/genome_size/illumina_GRCh37/illumina_GRCh37_diff.txt)    | [Report](../results/genome_size/illumina_GRCh37/illumina_GRCh37_diff_annotated.txt)    |
| iGenomes hg19 vs Illumina hg19   | [Report](../results/genome_size/igenomes_hg19/illumina_hg19_diff.txt)        | [Report](../results/genome_size/igenomes_hg19/illumina_hg19_diff_annotated.txt)        |
| iGenomes hg19 vs Illumina GRCh37 | [Report](../results/genome_size/igenomes_hg19/illumina_GRCh37_diff.txt)      | [Report](../results/genome_size/igenomes_hg19/illumina_GRCh37_diff_annotated.txt)      |
