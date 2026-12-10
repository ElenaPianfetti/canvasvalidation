# Historical Illumina exclusion filters

## Summary

The GRCh38 filter contains 24 modeled centromeric regions and was reproduced exactly from GRC annotations. The hg19 and GRCh37 filters contain 416 intervals and their additional selection criteria remain unresolved.

## Investigation of filter13.bed for hg19 and GRCh37

The investigation was extended to the original Illumina hg19 and GRCh37 exclusion filters.

Both files contain 416 exclusion intervals, compared with only 24 intervals in the GRCh38 version. After chromosome name normalisation, the hg19 and GRCh37 filters are identical, including interval coordinates and annotations.

Unlike the GRCh38 filter, which contains only centromeric regions, the hg19 and GRCh37 filters contain:

- Explicit centromere intervals.
- Extended exclusion intervals encompassing centromeres and surrounding regions.
- Additional intervals labelled `filter13`.
- Numerous unannotated exclusion intervals.

### Assembly gap annotations

In GRCh37, centromeres are represented by assembly gaps rather than modeled sequences, as introduced in GRCh38.

The UCSC hg19 assembly gap table was therefore selected as the annotation source for the investigation:

https://hgdownload.soe.ucsc.edu/goldenPath/hg19/database/gap.txt.gz

The table contains several categories of assembly gaps, including centromeres, heterochromatin, clone gaps, contig gaps, short arms and telomeres.

The download and decompression of this annotation file were integrated into `00_download_refs.sh`.

The comparison uses `04b_compare_filter.py`; see [filter usage](../04_filter.md) for status definitions and coordinate conventions.

### Centromere comparison

The centromere-specific comparison was performed using:

```bash
python3 bin/04b_compare_filter.py \
    references/UCSC_hg19/gap.txt \
    references/illumina_hg19/filter13.bed \
    --category centromere
```

All 24 centromeres were found to be fully covered by the Illumina exclusion filter.

| Total centromeres | Exact | Covered | Partial | Not covered |
| ----------------: | ----: | ------: | ------: | ----------: |
|                24 |    17 |       7 |       0 |           0 |

The seven centromeres contained within larger exclusion intervals are:

| Chromosome | UCSC centromere     | Illumina exclusion interval |
| ---------- | ------------------- | --------------------------- |
| chr1       | 121535434–124535434 | 121353623–142542394         |
| chr6       | 58830166–61830166   | 58753131–61887716           |
| chr11      | 51644205–54644205   | 51569059–54799555           |
| chr15      | 17000000–20000000   | 0–20052798                  |
| chr16      | 35335801–38335801   | 35271805–46500223           |
| chr17      | 22263006–25263006   | 22258903–25303219           |
| chr20      | 26369569–29369569   | 26280165–29470984           |

All seven intervals are explicitly labelled `covers centromere` in the original Illumina file.

### Comparison of all assembly gap categories

The comparison was subsequently extended to all assembly gap categories by omitting the `--category` argument:

```bash
python3 bin/04b_compare_filter.py \
    references/UCSC_hg19/gap.txt \
    references/illumina_hg19/filter13.bed
```

| Category        |   Total |  Exact | Covered | Partial | Not covered |
| --------------- | ------: | -----: | ------: | ------: | ----------: |
| Centromere      |      24 |     17 |       7 |       0 |           0 |
| Clone           |     107 |      0 |      49 |       0 |          58 |
| Contig          |     163 |      0 |      64 |       0 |          99 |
| Heterochromatin |      12 |      0 |       4 |       0 |           8 |
| Short arm       |       5 |      0 |       2 |       0 |           3 |
| Telomere        |      46 |      0 |      12 |       0 |          34 |
| **Total**       | **357** | **17** | **138** |   **0** |     **202** |

Of the 357 assembly gaps located on the primary nuclear chromosomes, 155 are fully covered by the Illumina exclusion filter, while 202 are not covered. No partially covered gaps were identified under the coordinate convention used for this comparison.

Some of the extended centromeric exclusion intervals can be explained by the presence of adjacent assembly gaps.

For example:

- On chromosome 1, the exclusion interval encompasses the centromere, an adjacent clone gap and an 18 Mb heterochromatic region.
- On chromosome 16, the exclusion interval encompasses the centromere, two adjacent clone gaps and an 8 Mb heterochromatic region.
- On chromosome 15, the exclusion interval encompasses the centromere, the short arm and the telomeric gap.

However, assembly gap annotations alone are insufficient to reproduce the original Illumina filter. Many assembly gaps are not explicitly excluded, and additional exclusion intervals cannot be explained solely by assembly gaps.

Several consecutive exclusion intervals have variable lengths and adjacent or nearly adjacent boundaries, suggesting a possible relationship with genomic binning or empirical coverage filtering. This hypothesis remains to be investigated.

### Interpretation and further investigation

The UCSC hg19 assembly gap table provides a validated annotation source for GRCh37 centromere coordinates, but does not explain the complete set of historical Illumina exclusion intervals.

Further investigation will distinguish between two objectives:

- Generation of assembly-specific exclusion filters based on annotated centromeres, heterochromatin and optionally other assembly gaps.
- Reconstruction of the historical Illumina hg19 and GRCh37 exclusion filters.

The same assembly gap comparison procedure was applied to GRCh38, as described below.

The historical selection criteria for the additional Illumina exclusion intervals remain unresolved. Consequently, newly generated annotation-based filters should not be considered equivalent to the original 416-interval filter without further functional validation.

## Comparison with UCSC hg38 annotations

The investigation was extended to the UCSC hg38 annotation tables to further characterize the original Illumina GRCh38 exclusion filter.

Two additional annotation sources were downloaded:

- Assembly gap annotations: https://hgdownload.soe.ucsc.edu/goldenPath/hg38/database/gap.txt.gz
- Centromere model annotations: https://hgdownload.soe.ucsc.edu/goldenPath/hg38/database/centromeres.txt.gz

Unlike hg19, where centromeres are represented by assembly gaps, hg38 describes centromere models in a separate annotation table.

The `04b_compare_filter.py` script was therefore extended with an optional `--format` argument to support both UCSC annotation formats:

- `--format gap`: UCSC assembly gap table (default).
- `--format centromeres`: UCSC centromere model table.

### Comparison of centromere models

The comparison was performed using:

```bash
python3 bin/04b_compare_filter.py \
    references/UCSC_hg38/centromeres.txt \
    references/illumina_GRCh38/filter13.bed \
    --format centromeres \
    --category centromere
```

| Total model intervals | Exact | Covered | Partial | Not covered |
| --------------------: | ----: | ------: | ------: | ----------: |
|                   109 |     0 |      87 |      21 |           1 |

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

### Comparison of assembly gaps

The assembly gap comparison was performed using:

```bash
python3 bin/04b_compare_filter.py \
    references/UCSC_hg38/gap.txt \
    references/illumina_GRCh38/filter13.bed
```

| Category        |   Total | Exact | Covered | Partial | Not covered |
| --------------- | ------: | ----: | ------: | ------: | ----------: |
| Contig          |     285 |     0 |     119 |       0 |         166 |
| Heterochromatin |      11 |     0 |       0 |       0 |          11 |
| Scaffold        |     254 |     0 |      92 |       0 |         162 |
| Short arm       |       5 |     0 |       0 |       0 |           5 |
| Telomere        |      48 |     0 |       0 |       0 |          48 |
| **Total**       | **603** | **0** | **211** |   **0** |     **392** |

Of the 603 assembly gaps located on the primary nuclear chromosomes, 211 are fully contained within the Illumina centromeric exclusion intervals.

The covered gaps belong exclusively to the `contig` and `scaffold` categories and are included as a consequence of their location within the excluded centromeric regions.

None of the annotated heterochromatin, short arm or telomere gaps are covered by the original Illumina GRCh38 filter.

### Comparison between GRCh37 and GRCh38 exclusion strategies

The original Illumina filters differ substantially in their scope.

| Property                                     | hg19 / GRCh37 | GRCh38 |
| -------------------------------------------- | ------------: | -----: |
| Exclusion intervals                          |           416 |     24 |
| Assembly gaps on primary nuclear chromosomes |           357 |    603 |
| Fully covered assembly gaps                  |           155 |    211 |
| Uncovered assembly gaps                      |           202 |    392 |
| Heterochromatin gaps covered                 |          4/12 |   0/11 |

While the historical hg19 and GRCh37 filters contain numerous additional exclusion intervals of unresolved origin, the GRCh38 filter is restricted to centromeric regions.

The GRC modeled regions table remains the preferred annotation source for reproducing the original Illumina GRCh38 filter. The UCSC assembly gap tables provide complementary annotation sources for generating extended exclusion filters for both assemblies.

The functional impact of including additional assembly gaps or heterochromatic regions remains to be evaluated.

## Evidence

- [hg19 and GRCh37 filter identity](../../results/filter_creation/UCSC_hg19/GRCh37_filter_comparison.txt)

- [hg19 centromeres](../../results/filter_creation/UCSC_hg19/centromere_comparison.txt)
- [hg19 all gaps](../../results/filter_creation/UCSC_hg19/full_comparison.txt)
- [hg38 centromere models](../../results/filter_creation/UCSC_hg38/centromere_comparison.txt)
- [hg38 all gaps](../../results/filter_creation/UCSC_hg38/full_comparison.txt)

See [GRCh38 filter validation](../04_filter.md#validate-reproduction) for the exact reproduction report and generated BED.
