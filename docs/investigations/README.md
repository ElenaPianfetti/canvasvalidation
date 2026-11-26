# Technical investigations

The investigations below document the reasoning, experiments and validation behind the Canvas input generation utilities.

## [Historical integer overflow in FlagUniqueKmers](kmer_integer_overflow.md)

**Main technical case study.** A comparison of published and regenerated GRCh38 uniqueness masks revealed 19,043,054 case differences. The investigation combines independent sequence checks, historical binary inspection, controlled synthetic references and targeted bookkeeping patches. The source-level historical reproduction matches all 195 contigs with zero differences; the assembly-level patch has passed synthetic validation but awaits full-genome testing.

## [Reference-specific sequence differences](reference_sequence_differences.md)

Normalized sequence comparisons, additional decoy/ALT/HLA contigs, mitochondrial reference differences and experimental verification of chromosome Y PAR masking.

## [Historical Illumina exclusion filters](historical_exclusion_filters.md)

Exact GRCh38 filter reproduction and comparison of historical hg19/GRCh37 exclusion intervals against UCSC and GRC annotations, including coordinate conventions and unresolved selection criteria.

For practical generation instructions, return to the [project overview](../../README.md).
