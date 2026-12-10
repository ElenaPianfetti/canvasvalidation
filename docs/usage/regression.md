# Canvasvalidation: Regression validation

## Overview

The Canvasvalidation Nextflow implementation was developed by refactoring the original standalone Bash/Python workflows into a modular nf-core-style pipeline.

Regression validation was performed to establish whether the new implementation preserves the generated reference-specific resources, comparison results and scientific conclusions of the original implementation.

The validation covers the GRCh38 reference preparation, reference comparison and Canvas input analysis implemented in the current Nextflow workflow.

Historical Canvas software reproduction, hybrid mask generation, Canvas CNV calling and GIAB functional validation remain part of the standalone implementation and are not included in this regression analysis.

## Validation methodology

### Reference datasets

The regression analysis uses the same four GRCh38 reference distributions investigated in the original implementation.

| Reference identifier | Source               | Role      |
| -------------------- | -------------------- | --------- |
| `illumina_GRCh38`    | Illumina             | Original  |
| `igenomes_hg38`      | iGenomes             | Candidate |
| `ncbi_GRCh38`        | NCBI                 | Candidate |
| `1000genomes_GRCh38` | 1000 Genomes Project | Candidate |

The original Illumina reference provides the baseline for reference genome comparisons and the analysis of reference-specific Canvas inputs.

The generated ploidy files are compared against the corresponding nf-core GRCh38 templates rather than Illumina resources.

### Execution

The full-genome Nextflow analysis was executed locally using the Docker profile, previously downloaded reference resources and precomputed k-mer uniqueness masks.

The reproduction samplesheet is available at [`assets/samplesheet.csv`](../../assets/samplesheet.csv).

The analysis can be reproduced using:

```bash
nextflow run . \
    -profile docker \
    --input assets/samplesheet.csv \
    --ref_dir references \
    --outdir nextflow_results \
    -resume
```

The reference resources and precomputed masks must be prepared before executing this command.

See the [usage documentation](../usage.md) for the required directory structure, container build instructions and computational requirements.

The historical results are retained under [`results/`](../../results/).

Regression validation was performed using the published outputs of both implementations without repeating computationally expensive full-genome generation steps.

The Nextflow results were collected from executions performed during pipeline development.
Some publication directory names were subsequently reorganised without changing the corresponding scientific output formats.

The output paths described in this document follow the current publication configuration unless explicitly identified as historical archive paths.

### Comparison criteria

Different comparison methods were applied according to the type of output.

| Output type                  | Comparison method                                                                             |
| ---------------------------- | --------------------------------------------------------------------------------------------- |
| FASTA indexes                | Byte-level comparison                                                                         |
| Sequence dictionaries        | Comparison of sequence names, lengths, MD5 checksums and record order                         |
| Reference comparison reports | Comparison of structural and sequence comparison metrics                                      |
| GenomeSize.xml files         | Byte-level comparison                                                                         |
| K-mer comparison reports     | Comparison of disagreement statistics using equivalent contig scopes and comparison baselines |
| K-mer diagnostic reports     | Comparison of investigated positions, sequences and genomic occurrences                       |
| Exclusion filters            | Byte-level comparison                                                                         |
| Filter annotation reports    | Comparison of interval coordinates, coverage classifications and overlapping regions          |
| Ploidy VCFs                  | Byte-level comparison                                                                         |

Byte-level equality was required where the generated resources were expected to retain exactly the same content and formatting.

For reports with different output formats, the underlying scientific values were compared rather than the presentation of the results.

Expected differences in reference composition, sequence annotations, comparison scope and execution metadata were distinguished from unexpected differences introduced by the refactoring.

## Reference preparation and comparison

### FASTA indexes

The historical FASTA indexes are available under:

```text
results/genome_size/<reference_id>/genome.fa.fai
```

The corresponding Nextflow indexes are published under:

```text
nextflow_results/references/<reference_id>/Sequence/WholeGenomeFasta/genome.fa.fai
```

All four FASTA indexes are byte-identical between the two implementations.

| Reference    | Contigs | Regression result |
| ------------ | ------: | ----------------- |
| Illumina     |     195 | Byte-identical    |
| iGenomes     |     195 | Byte-identical    |
| NCBI         |   2,580 | Byte-identical    |
| 1000 Genomes |   3,366 | Byte-identical    |

The identical indexes confirm preservation of contig names, sequence lengths, sequence offsets and FASTA line-layout information.

### Sequence dictionaries

The historical and Nextflow sequence dictionaries were compared using the `SN`, `LN` and `M5` fields of every sequence record.

| Reference    | Sequence records | Matching records |
| ------------ | ---------------: | ---------------: |
| Illumina     |              195 |              195 |
| iGenomes     |              195 |              195 |
| NCBI         |            2,580 |            2,580 |
| 1000 Genomes |            3,366 |            3,366 |

The sequence names, lengths, MD5 checksums and record order are identical for all four references.

The dictionaries are not byte-identical because their URI metadata differs.

The historical dictionaries contain absolute paths to the reference FASTA files, whereas the Nextflow dictionaries use `UR:genome.fa`.

This difference is expected and does not affect the sequence comparison results.

### Reference structure and sequence identity

The Nextflow reference comparison reports reproduce the structural differences identified in the original investigation.

| Metric                           | iGenomes |  NCBI | 1000 Genomes |
| -------------------------------- | -------: | ----: | -----------: |
| Original Illumina contigs        |      195 |   195 |          195 |
| Candidate contigs                |      195 | 2,580 |        3,366 |
| Shared contigs                   |      195 |   195 |          195 |
| Original-only contigs            |        0 |     0 |            0 |
| Candidate-only contigs           |        0 | 2,385 |        3,171 |
| Sequence length mismatches       |        0 |     0 |            0 |
| Matching sequence MD5 checksums  |      181 |   195 |          195 |
| Different sequence MD5 checksums |       14 |     0 |            0 |
| Shared contig order matches      |      Yes |   Yes |          Yes |

All candidate references contain the complete set of 195 Illumina contigs with matching sequence lengths and relative order.

The 14 sequence checksum differences between Illumina and iGenomes are investigated individually by the Nextflow contig comparison module.

After nucleotide normalisation, the corresponding sequences have matching checksums.

This reproduces the historical finding that differences in ambiguous nucleotide representations account for the sequence discrepancies between these reference distributions.

The regression validation confirms agreement between the recorded sequence checksums and comparison reports.
It does not represent an independent repetition of the full-genome sequence comparisons.

See [Reference genomes](../01_reference_genomes.md) and [Reference sequence differences](../investigations/reference_sequence_differences.md) for the original scientific investigation.

## GenomeSize.xml analysis

The historical GenomeSize.xml files were compared directly against the corresponding Nextflow-generated files.

The historical implementation stores the generated and annotated XML files together:

```text
results/genome_size/<reference_id>/
├── GenomeSize.xml
└── GenomeSize_annotated.xml
```

The Nextflow implementation publishes them in separate directories:

```text
nextflow_results/genome_size/<reference_id>/
├── generated/
│   └── GenomeSize.xml
└── annotated/
    └── GenomeSize.xml
```

All eight corresponding files are byte-identical.

| Reference    | Generated XML  | Annotated XML  |
| ------------ | -------------- | -------------- |
| Illumina     | Byte-identical | Byte-identical |
| iGenomes     | Byte-identical | Byte-identical |
| NCBI         | Byte-identical | Byte-identical |
| 1000 Genomes | Byte-identical | Byte-identical |

The Nextflow comparison reports also preserve the differences identified when comparing the annotated files against the original Illumina GenomeSize.xml.

| Reference    | Shared contigs | Matching contigs | Sequence differences | Annotation differences | Additional contigs |
| ------------ | -------------: | ---------------: | -------------------: | ---------------------: | -----------------: |
| Illumina     |            195 |              195 |                    0 |                      0 |                  0 |
| iGenomes     |            195 |              181 |                   14 |                      0 |                  0 |
| NCBI         |            195 |              195 |                    0 |                      0 |              2,385 |
| 1000 Genomes |            195 |              195 |                    0 |                      0 |              3,171 |

The 14 sequence-related differences in the iGenomes GenomeSize.xml are consistent with the sequence dictionary comparison results.

No annotation differences are reported for the shared contigs.

The exact agreement between the generated files confirms preservation of the historical GenomeSize.xml generation and annotation procedures.

See [GenomeSize.xml](../02_genome_size.md) for the original investigation.

## K-mer mask analysis

The k-mer analysis requires particular attention because the original and Nextflow implementations use different comparison baselines and contig scopes.

The full-genome Nextflow execution reused the masks generated previously using Canvas 1.40.
Consequently, this regression analysis validates the comparison and investigation of existing masks rather than independently repeating their full-genome generation.

### Comparison baselines

The original implementation first compared the modern Illumina mask against the original downloaded Illumina mask.

Modern masks generated for alternative references were subsequently compared against the modern Illumina mask.

```mermaid
flowchart TD
    ORIGINAL["Original Illumina mask"] --> MODERN["Modern Illumina mask"]

    MODERN --> IGENOMES["Modern iGenomes mask"]
    MODERN --> NCBI["Modern NCBI mask"]
    MODERN --> GENOMES1000["Modern 1000 Genomes mask"]
```

The Nextflow implementation compares every modern mask directly against the original downloaded Illumina mask.

```mermaid
flowchart TD
    ORIGINAL["Original Illumina mask"]

    ORIGINAL --> ILLUMINA["Modern Illumina mask"]
    ORIGINAL --> IGENOMES["Modern iGenomes mask"]
    ORIGINAL --> NCBI["Modern NCBI mask"]
    ORIGINAL --> GENOMES1000["Modern 1000 Genomes mask"]
```

Using a common original baseline simplifies the interpretation of differences between the generated resources and the inputs distributed with Canvas.

The historical candidate comparison counts cannot therefore be compared directly against the corresponding Nextflow counts without accounting for the difference in baseline.

### Contig comparison scope

The historical comparison between the original and modern Illumina masks included all 195 Illumina contigs.

The default Nextflow comparison scope is restricted to the 25 primary contigs, comprising chromosomes 1–22, X, Y and the mitochondrial contig.

The historical per-contig results were restricted to the same primary contigs to obtain an equivalent comparison scope.

| Comparison scope                                     | Case disagreements |
| ---------------------------------------------------- | -----------------: |
| Historical, all 195 contigs                          |         19,043,054 |
| Historical, 25 primary contigs                       |         18,567,412 |
| Nextflow, 25 primary contigs                         |         18,567,412 |
| Historical disagreements outside the primary contigs |            475,642 |

The difference between the historical all-contig total and the Nextflow total is explained by the selected comparison scope.

The primary-contig disagreement counts are identical.

### Disagreement counts

The historical comparison reports are available under:

```text
results/kmer_creation/1.40/
├── illumina_GRCh38/
│   └── comparison.txt
├── igenomes_hg38/
│   └── comparison_vs_illumina.txt
├── ncbi_GRCh38/
│   └── comparison_vs_illumina.txt
└── 1000genomes_GRCh38/
    └── comparison_vs_illumina.txt
```

The corresponding Nextflow comparison results are published under:

```text
nextflow_results/kmer/comparison/
```

The historical case disagreement counts were reconciled using the common primary-contig scope and accounting for the different comparison baselines.

For these particular masks, the additional differences between the modern Illumina mask and the modern candidate masks are additive with the differences between the original and modern Illumina masks.

This relationship is consistent with the observed direction of the case annotation changes: positions classified as unique in the baseline mask are classified as non-unique in the corresponding generated mask.

| Reference    | Historical original vs modern Illumina | Historical modern Illumina vs candidate | Expected total | Nextflow observed |
| ------------ | -------------------------------------: | --------------------------------------: | -------------: | ----------------: |
| Illumina     |                             18,567,412 |                                       0 |     18,567,412 |        18,567,412 |
| iGenomes     |                             18,567,412 |                                       0 |     18,567,412 |        18,567,412 |
| NCBI         |                             18,567,412 |                                 223,324 |     18,790,736 |        18,790,736 |
| 1000 Genomes |                             18,567,412 |                              43,507,530 |     62,074,942 |        62,074,942 |

Additivity is an observed property of these comparison results and is not assumed to hold for arbitrary k-mer masks.

The Nextflow reports distinguish nucleotide identity differences from differences in uniqueness annotations.

All four comparisons include 25 primary contigs with a combined length of 3,088,286,401 bases.

| Reference    | Nucleotide differences | Original unique only | Generated unique only | Case disagreements (%) |
| ------------ | ---------------------: | -------------------: | --------------------: | ---------------------: |
| Illumina     |                      0 |           18,567,412 |                     0 |               0.601221 |
| iGenomes     |                     94 |           18,567,412 |                     0 |               0.601221 |
| NCBI         |                      0 |           18,790,736 |                     0 |               0.608452 |
| 1000 Genomes |                      0 |           62,074,942 |                     0 |               2.010012 |

The 94 nucleotide differences observed for iGenomes are consistent with the historical comparison between the modern Illumina and iGenomes masks.

No positions classified as non-unique in the original mask and unique in the generated mask were identified in any of the four Nextflow comparisons.

The comparison results preserve the historical observation that additional reference sequences can reduce the number of positions classified as unique.

The effect is particularly pronounced for the 1000 Genomes reference distribution.

### Historical discrepancy investigation

The original implementation investigated the first case disagreement between the original Illumina mask and the mask generated using Canvas 1.40.

The investigation results are available under:

```text
results/kmer_creation/investigation/first_discrepancy_annotations.txt
results/kmer_creation/investigation/first_discrepancy_uniqueness.txt
```

The investigated position is `chr13:70441854`, where the original mask contains an uppercase T and the modern mask contains a lowercase t.

The corresponding 35-mer and its reverse complement are:

```text
K-mer:              TAAATAGTGCTGCAATAAACATACTTGTGCATGTA
Reverse complement: TACATGCACAAGTATGTTTATTGCAGCACTATTTA
```

The Nextflow diagnostic reports reproduce the historical investigation.

| Metric                         | Historical implementation | Nextflow implementation |
| ------------------------------ | ------------------------- | ----------------------- |
| Position                       | chr13:70441854            | chr13:70441854          |
| K-mer length                   | 35                        | 35                      |
| Forward occurrences            | 1                         | 1                       |
| Reverse-complement occurrences | 1                         | 1                       |
| Total occurrences              | 2                         | 2                       |
| Forward hit                    | chr13:70441854 (+)        | chr13:70441854 (+)      |
| Reverse-complement hit         | chrX:34774759 (-)         | chrX:34774759 (-)       |
| Classification                 | Non-unique                | Non-unique              |

The investigation confirms that the extracted k-mer occurs twice in the Illumina reference genome when both strands are considered.

The modern Canvas classification of this position as non-unique is therefore supported by the observed sequence occurrences.

### Extended uniqueness investigations

The Nextflow implementation extends the original targeted investigation by automatically selecting individual disagreement positions across the compared primary contigs.

KMERINSPECT verifies the nucleotide identity and case annotations reported for the selected positions.

KMERCHECK investigates selected uniqueness disagreements by extracting the corresponding k-mers and searching for exact occurrences of the forward and reverse-complement sequences across the reference genome.

The default k-mer length is 35.

The uniqueness search includes the complete corresponding reference genome, rather than only the primary contigs used for the mask comparison.

| Reference    | Investigated positions | Non-unique | Unique |
| ------------ | ---------------------: | ---------: | -----: |
| Illumina     |                     60 |         60 |      0 |
| iGenomes     |                     60 |         60 |      0 |
| NCBI         |                    120 |        120 |      0 |
| 1000 Genomes |                    120 |        120 |      0 |
| Total        |                    360 |        360 |      0 |

All investigated positions are classified as non-unique by the occurrence-counting analysis.

These 360 investigations represent reference-specific diagnostic checks rather than necessarily distinct k-mer sequences.

The results provide additional evidence supporting the modern Canvas uniqueness classifications at the investigated positions.

The diagnostic positions are selected deterministically from the comparison results and do not constitute a random sample of all disagreements.

The results therefore cannot be extrapolated to establish that every disagreement across the complete reference genome has been independently validated.

The detailed inspection and uniqueness-checking reports are published under:

```text
nextflow_results/kmer/inspection/
nextflow_results/kmer/check/
```

See [K-mer uniqueness masks](../03_kmer.md) for the historical reproduction experiments and [K-mer integer overflow](../investigations/kmer_integer_overflow.md) for the investigation of historical Canvas software behaviour.

## Exclusion filter analysis

### Exclusion filter generation

The original implementation reconstructed the Illumina GRCh38 exclusion filter using GRC modelled centromere regions.

The historical generated filter is available at:

```text
results/filter_creation/GRC_GRCh38/filter13.bed
```

The Nextflow-generated filter is published at:

```text
nextflow_results/filter/GRC_GRCh38/generated/filter13.bed
```

The corresponding file in the earlier Nextflow output archive was published at:

```text
nextflow_results/filtercreate/filter13.bed
```

The generated BED files from the historical and Nextflow implementations are byte-identical.

Both contain 24 centromere intervals corresponding to chromosomes 1–22, X and Y.

The historical coordinate convention and interval annotations are preserved.

### Comparison against the original filter

The Nextflow comparison report confirms exact agreement between the reconstructed filter and the original Illumina filter.

| Metric                   | Result |
| ------------------------ | -----: |
| Original intervals       |     24 |
| Generated intervals      |     24 |
| Matching intervals       |     24 |
| Original-only intervals  |      0 |
| Generated-only intervals |      0 |
| Annotation differences   |      0 |
| Identical files          |    Yes |

The regression confirms preservation of the historical finding that the original Illumina GRCh38 exclusion filter can be reconstructed from the GRC modelled centromere regions.

### Filter annotation

The original implementation investigated the relationship between the Illumina exclusion filter and UCSC gap and centromere annotations.

The historical reports are available at:

```text
results/filter_creation/UCSC_hg38/centromere_comparison.txt
results/filter_creation/UCSC_hg38/full_comparison.txt
```

The Nextflow implementation provides equivalent interval-level results in structured TSV reports, alongside human-readable reports and MultiQC summaries.

The comparison examines the same primary nuclear chromosomes using normalised chromosome names and BED half-open interval coordinates.

For regression validation, the corresponding interval coordinates, categories, coverage classifications, covered bases and overlapping filter intervals were compared.

The annotation results are consistent between the two implementations.

| Annotation category | Total | Exact | Covered | Partial | Not covered |
| ------------------- | ----: | ----: | ------: | ------: | ----------: |
| UCSC centromeres    |   109 |     0 |      87 |      21 |           1 |
| Contig              |   285 |     0 |     119 |       0 |         166 |
| Heterochromatin     |    11 |     0 |       0 |       0 |          11 |
| Scaffold            |   254 |     0 |      92 |       0 |         162 |
| Short arm           |     5 |     0 |       0 |       0 |           5 |
| Telomere            |    48 |     0 |       0 |       0 |          48 |
| Total UCSC gaps     |   603 |     0 |     211 |       0 |         392 |

The 21 partially covered centromere intervals reproduce the historical differences associated with the one-base start-coordinate convention.

The uncovered centromere annotation corresponds to the HET7 region of chromosome 7.

These differences were already identified in the original investigation and do not represent regressions introduced by the Nextflow implementation.

The optional inclusion of GRC heterochromatin regions is not part of the default filter reconstruction evaluated here.

See [Exclusion filters](../04_filter.md) and [Historical exclusion filters](../investigations/historical_exclusion_filters.md) for the interpretation of these results.

## Ploidy analysis

### Ploidy file generation

The original implementation generated male and female GRCh38 ploidy VCF files matching the nf-core reference templates.

The historical files are available under:

```text
results/ploidy_creation/GRCh38/
├── ploidy_male.vcf
└── ploidy_female.vcf
```

The Nextflow implementation generates the corresponding files separately for each reference genome using its FASTA index and the assembly-specific PAR annotations.

The generated files are published under:

```text
nextflow_results/ploidy/<reference_id>/generated/
├── ploidy_male.vcf
└── ploidy_female.vcf
```

All eight generated Nextflow files are byte-identical to their corresponding historical files.

| Reference    | Male ploidy VCF | Female ploidy VCF |
| ------------ | --------------- | ----------------- |
| Illumina     | Byte-identical  | Byte-identical    |
| iGenomes     | Byte-identical  | Byte-identical    |
| NCBI         | Byte-identical  | Byte-identical    |
| 1000 Genomes | Byte-identical  | Byte-identical    |

All four reference distributions therefore produce the same sex-specific ploidy resources.

The generated records retain the historical GRCh38 coordinates and copy number assignments.

| Sex    | Chromosome |         POS |         END |  CN |
| ------ | ---------- | ----------: | ----------: | --: |
| Male   | chrX       |           0 |      10,001 |   1 |
| Male   | chrX       |   2,781,479 | 155,701,383 |   1 |
| Male   | chrX       | 156,030,895 | 156,040,895 |   1 |
| Male   | chrY       |           0 |  57,227,415 |   1 |
| Female | chrY       |           0 |  57,227,415 |   0 |

The VCF4.1 formatting and historical records with `POS=0` are intentionally preserved.

### Comparison against the reference templates

The Nextflow comparison reports confirm identical results for every reference.

| Metric                  | Male | Female |
| ----------------------- | ---: | -----: |
| Original records        |    4 |      1 |
| Generated records       |    4 |      1 |
| Shared coordinates      |    4 |      1 |
| Matching records        |    4 |      1 |
| Original-only records   |    0 |      0 |
| Generated-only records  |    0 |      0 |
| Copy number differences |    0 |      0 |
| Identical files         |  Yes |    Yes |

Chromosome name normalisation is disabled for these comparisons.

All four ploidy differences TSV files contain only their headers, as expected for identical files.

The results confirm preservation of the historical ploidy generation methodology, interval coordinates and copy number assignments.

See [Ploidy files](../05_ploidy.md) for the original scientific investigation.

## Regression summary

The regression validation covers all reference-specific resource analyses implemented in the current Nextflow pipeline.

| Component                                  | Regression result                                                                                 |
| ------------------------------------------ | ------------------------------------------------------------------------------------------------- |
| FASTA indexes                              | 4/4 byte-identical                                                                                |
| Sequence dictionaries                      | 4/4 equivalent sequence records                                                                   |
| Reference structure comparisons            | Equivalent                                                                                        |
| Normalised sequence comparisons            | Equivalent reported results                                                                       |
| Generated GenomeSize.xml files             | 4/4 byte-identical                                                                                |
| Annotated GenomeSize.xml files             | 4/4 byte-identical                                                                                |
| K-mer disagreement statistics              | Equivalent after reconciling comparison scope and baseline                                        |
| Historical k-mer discrepancy investigation | Reproduced                                                                                        |
| Extended k-mer uniqueness investigations   | 360 additional reference-specific diagnostic checks, including the reproduced historical position |
| Generated exclusion filter                 | Byte-identical                                                                                    |
| Exclusion filter comparison                | Identical                                                                                         |
| Filter annotation                          | Equivalent interval coverage results                                                              |
| Generated ploidy VCFs                      | 8/8 byte-identical                                                                                |
| Ploidy comparison                          | Identical                                                                                         |

A total of 21 generated resource files are byte-identical between the historical and Nextflow implementations.

| Resource                       | Identical files |
| ------------------------------ | --------------: |
| FASTA indexes                  |               4 |
| Generated GenomeSize.xml files |               4 |
| Annotated GenomeSize.xml files |               4 |
| Exclusion filter BED           |               1 |
| Male and female ploidy VCFs    |               8 |
| Total                          |              21 |

No unexpected scientific discrepancies were identified in the reviewed comparable outputs.

The Nextflow implementation preserves the historical results while introducing automated workflow orchestration, structured comparison reports and more extensive k-mer discrepancy investigations.

## Automated testing and continuous integration

The regression validation complements the automated tests implemented using nf-test.

The automated testing strategy covers:

- Individual process behaviour.
- Scientific edge cases and invalid inputs.
- Subworkflow integration and channel contracts.
- Complete pipeline execution using synthetic reference fixtures.
- Deterministic output snapshots.

Synthetic fixtures allow resource generation and analysis to be tested without requiring complete human reference genomes.

The KMERCREATE module is tested using modern, legacy and legacy_patched generation modes.

The main workflow uses only the modern generation mode.

Some tests require the custom locally built Docker images and are excluded from hosted GitHub Actions execution.

The CI results therefore do not represent execution of every locally available test under every inherited execution profile.

Local testing, hosted CI and full-genome regression comparisons provide complementary validation of the pipeline.

See [Workflow architecture](workflow.md) for further information about the testing architecture.

## Validation limitations

The following limitations apply to the regression analysis:

- The full-genome Nextflow execution reused precomputed Canvas 1.40 k-mer masks.
- Fresh full-genome mask generation through Nextflow was not independently repeated.
- The provenance and software version of user-supplied precomputed masks are not independently verified by the pipeline.
- Reference sequence equivalence was assessed using the generated dictionaries and recorded sequence comparison results rather than independently repeating the complete FASTA comparisons.
- K-mer mask comparison was restricted to the primary contigs under the default configuration.
- Individual k-mer investigations cover selected disagreement positions rather than every position with differing uniqueness annotations.
- Historical patched Canvas 1.11 full-genome reproduction was not repeated through the main Nextflow workflow.
- The optional inclusion of GRC heterochromatin regions was not evaluated as part of the default filter regression.
- Complete pipeline execution has been validated locally using Docker.
- The published outputs were compared across development executions, rather than generated by a new independent execution specifically for this regression review.

The original standalone investigation demonstrated that patched Canvas 1.11 could reproduce the original Illumina GRCh38 k-mer mask across all 195 contigs.

That finding remains part of the historical scientific evidence and is not presented as a newly repeated Nextflow experiment.

Similarly, the original GIAB functional validation experiments remain outside the scope of the implemented Nextflow workflow.

The corresponding historical results are documented in [GIAB validation](../06_GIAB_validation.md).

## Conclusion

The regression results support preservation of the historical scientific conclusions within the scope of the current Nextflow implementation.

Reference indexes, GenomeSize.xml files, exclusion filters and ploidy VCFs reproduce the corresponding historical resources exactly.

Reference sequence comparisons, k-mer disagreement statistics and filter annotation results retain their scientific interpretation despite changes in reporting formats and comparison organisation.

The Nextflow implementation additionally automates the verification of individual mask disagreements and extends the historical targeted k-mer uniqueness investigation to multiple positions across the analysed references.

These improvements provide a more reproducible and extensible framework for the reference-resource analysis without changing the established scientific methodology.
