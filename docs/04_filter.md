# Exclusion filters (`filter13.bed`)

## Background

The Illumina GRCh38 `filter13.bed` contains 24 intervals corresponding to the centromeric regions of chromosomes 1–22, X and Y.

The coordinates were compared against the [GRCh38 modeled regions annotation](https://www.ncbi.nlm.nih.gov/projects/genome/assembly/grc/human/data/38/Modeled_regions_for_GRCh38.tsv) provided by the Genome Reference Consortium (GRC).

All 24 centromere coordinates match the GRC annotation exactly.

## Usage

### Generation

The GRC annotation is downloaded using `00_download_refs.sh`.

The script [`04a_create_filter13.sh`](../bin/04a_create_filter13.sh) generates the filter BED by selecting the centromeric regions, adding the `chr` prefix and labelling each interval as `centromere`.

```bash
bash bin/04a_create_filter13.sh
```

Both filter variants reuse existing nonempty outputs unless `--force` is supplied.

### Validate reproduction

The generated filter was compared against the original Illumina file:

```bash
diff -u \
    references/illumina_GRCh38/filter13.bed \
    results/filter_creation/GRC_GRCh38/filter13.bed
```

The comparison returned no differences, confirming exact reproduction of the original Illumina `filter13.bed`. See the [comparison report](../results/filter_creation/GRC_GRCh38/comparison.txt) and the [generated filter](../results/filter_creation/GRC_GRCh38/filter13.bed).

The original filter is a candidate for reuse with GRCh38 references sharing the same primary chromosome coordinates and naming conventions; end-to-end validation remains pending.

### Optional inclusion of heterochromatic regions

The GRC annotation also contains an additional modeled heterochromatic region on chromosome 7 (`HET7`), which is not included in the original Illumina filter.

Given the [repetitive nature of heterochromatic sequences](https://pmc.ncbi.nlm.nih.gov/articles/PMC9549924/) and their potential impact on read mapping and copy number estimation, the generation script provides an optional argument to include this region:

```bash
bash bin/04a_create_filter13.sh --all-regions
```

This generates [`filter13_extended.bed`](../results/filter_creation/GRC_GRCh38/filter13_extended.bed), containing the original 24 centromeric intervals and the additional heterochromatic interval:

```text
chr7	61377789	61528020	heterochromatin
```

The extended filter follows the same coordinate convention as the original Illumina file.

The impact of including this additional region on Canvas performance has not been evaluated. The centromere-only filter therefore remains the default.

## Comparison utility

`bin/04b_compare_filter.py` compares UCSC annotations with Canvas BED files. It normalises chromosome names, restricts analysis to the 24 primary nuclear chromosomes and calculates union coverage under zero-based half-open semantics.

```bash
python3 bin/04b_compare_filter.py \
    references/UCSC_hg19/gap.txt references/illumina_hg19/filter13.bed --category centromere
```

| Option                 | Description                                                             |
| ---------------------- | ----------------------------------------------------------------------- |
| `--format gap`         | UCSC gap table (default)                                                |
| `--format centromeres` | UCSC centromere model table; all rows labelled centromere by the parser |
| `--category`           | Repeatable category selector; omit to compare all                       |

| Status      | Meaning                                             |
| ----------- | --------------------------------------------------- |
| EXACT       | Identical interval exists                           |
| COVERED     | Entire annotation covered without an exact interval |
| PARTIAL     | Some but not all bases covered                      |
| NOT_COVERED | No overlap                                          |

## Automated reproduction

```bash
bash bin/experiments/reproduce_filter13.sh [--force]
```

This generates both filter variants and runs the original-filter and UCSC annotation comparisons.

## Limitations

The current generator supports GRCh38 only. It does not include all assembly gaps, and the extended filter adds only HET7. The comparison does not correct the historical GRCh38 coordinate convention.

See [historical exclusion filters](investigations/historical_exclusion_filters.md) for the hg19 and GRCh37 investigation, UCSC comparison results and unresolved questions.
