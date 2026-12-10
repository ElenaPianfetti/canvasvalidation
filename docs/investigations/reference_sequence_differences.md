# Reference-specific sequence differences

## Summary

The GRCh38 reference distributions share normalised sequences across all 195 Illumina contigs. The hg19 and GRCh37 comparisons identified genuine mitochondrial and chromosome Y differences.

## GRCh38 ambiguous nucleotide representation

Despite the identical contig structure, the per-contig sequence MD5 checksums of the iGenomes and Illumina references do not match.

Conversion of the chromosome 1 sequences to uppercase is not sufficient to resolve the discrepancy, indicating that differences are not exclusively due to letter case.

Inspection of the sequences revealed differences in the representation of ambiguous nucleotides. The Illumina reference contains IUPAC ambiguity codes, such as `M` and `R`, at positions where the iGenomes reference contains `N`.

To account for these differences, both reference sequences are normalised by:

1. Converting all nucleotides to uppercase.
2. Replacing all characters other than A, C, G and T with N.
3. Calculating and comparing the MD5 checksum of each normalised contig.

Following this normalisation, all Illumina contigs match their corresponding iGenomes contigs.

| Comparison                        | Result    |
| --------------------------------- | --------- |
| Contig names, lengths and order   | Match     |
| Sequence dictionary MD5 checksums | Different |
| Uppercase chromosome 1 sequence   | Different |
| IUPAC-normalised sequences        | Match     |

The Illumina and iGenomes references share the same contig structure and nucleotide sequences under the applied normalisation, despite differences in the representation of ambiguous bases.

## Additional GRCh38 contigs

FASTA index comparisons showed that the NCBI and 1000 Genomes references differ from the Illumina reference in contig composition, while iGenomes hg38 matches its contig names, lengths and order.

| Metric                                      | NCBI GRCh38 | 1000 Genomes GRCh38 |
| ------------------------------------------- | ----------: | ------------------: |
| Shared contigs                              |         195 |                 195 |
| Matching normalised sequences               |         195 |                 195 |
| Illumina-only contigs                       |           0 |                   0 |
| Reference-only contigs                      |        2385 |                3171 |
| Contigs with different lengths              |           0 |                   0 |
| Contigs with different normalised sequences |           0 |                   0 |

Both references contain all 195 contigs present in the Illumina GRCh38 reference, with identical lengths and identical sequences after normalisation.

The differences in contig composition are therefore attributable to additional sequences rather than missing or modified normalised Illumina contigs.

**Implications for Canvas input generation**

These results establish normalised sequence equivalence across the shared contigs, but do not establish equivalence of the complete references.

In particular, additional contigs may introduce further occurrences of otherwise unique 35-mers, potentially modifying the k-mer uniqueness annotation even within shared contigs.

Consequently:

- `GenomeSize.xml` should be regenerated to reflect the complete contig composition.
- `kmer.fa` should be regenerated using the complete reference sequence.
- `filter13.bed` and the reference ploidy VCFs are candidates for reuse when the relevant chromosome names, lengths and coordinates agree; functional equivalence has not yet been tested.

This distinction is particularly relevant when generating Canvas inputs for samples aligned to GRCh38 reference distributions containing additional decoy or alternative sequences.

## hg19 and GRCh37 sequence differences

### Metadata comparison

After chromosome name normalisation, the comparison between the iGenomes and Illumina references identified sequence metadata differences restricted to chromosome Y and the mitochondrial chromosome.

| Chromosome | Attribute  | Illumina hg19 | Illumina GRCh37 | iGenomes hg19 |
| ---------- | ---------- | ------------: | --------------: | ------------: |
| Y          | knownBases |      22984529 |        22984529 |      25653566 |
| MT         | totalBases |         16571 |           16569 |         16571 |
| MT         | knownBases |         16571 |           16568 |         16571 |

Both Illumina references have the same chromosome Y MD5 checksum, which differs from that of the iGenomes reference. The iGenomes reference contains 2669037 additional known bases on chromosome Y.

The mitochondrial sequence metadata match between Illumina hg19 and iGenomes hg19 but differ from Illumina GRCh37, including chromosome length and MD5 checksum.

These results demonstrate that chromosome name normalisation enables meaningful comparisons across reference naming conventions without concealing underlying sequence metadata differences.

### Mitochondrial reference differences

The mitochondrial sequence discrepancy between hg19 and GRCh37 reflects the use of different mitochondrial reference sequences.

The UCSC hg19 reference retains a mitochondrial sequence of 16571 bases, while GRCh37 uses the revised Cambridge Reference Sequence (rCRS), containing 16569 bases.

The generated sequence metadata correctly describe the respective input FASTA files. No correction is therefore required.

### Investigation of chromosome Y sequence differences

Both Illumina hg19 and GRCh37 contain 2669037 fewer known bases on chromosome Y than the iGenomes hg19 reference.

Illumina documents the use of reference genomes in which the pseudoautosomal regions (PARs) of chromosome Y are hard-masked to reduce ambiguous read mapping between chromosomes X and Y.

The two PAR intervals were extracted from the Illumina and iGenomes hg19 reference FASTAs and their known and unknown bases were counted.

Coordinates are expressed as 1-based inclusive intervals.

| Region | Coordinates            | Total bases | Illumina known bases | iGenomes known bases |
| ------ | ---------------------- | ----------: | -------------------: | -------------------: |
| PAR1   | chrY:10001-2649520     |     2639520 |                    0 |              2339520 |
| PAR2   | chrY:59034050-59363566 |      329517 |                    0 |               329517 |
| Total  |                        |     2969037 |                    0 |              2669037 |

The iGenomes PAR1 interval already contains 300000 unknown bases, explaining why the difference in known-base counts is smaller than the combined length of the two PAR intervals.

To verify whether PAR masking entirely explains the chromosome Y sequence discrepancy, both chromosome sequences were converted to uppercase and the two PAR intervals of the iGenomes sequence were hard-masked in memory. The original reference FASTA was not modified.

The resulting MD5 checksums were:

```text
Illumina MD5:  1fa3474750af0948bdf97d5a0ee52e51
iGenomes MD5:  1e86411d73e6f00a10590f976be01623
Masked MD5:    1fa3474750af0948bdf97d5a0ee52e51
Exact match after PAR masking: True
```

The exact sequence match demonstrates that PAR masking fully accounts for the observed chromosome Y discrepancy between the Illumina and iGenomes hg19 references.

### Implications for GenomeSize.xml generation

The mitochondrial and chromosome Y discrepancies reflect genuine differences between reference distributions rather than errors in GenomeSize.xml generation.

The generated sequence metadata should therefore be retained, ensuring that GenomeSize.xml describes the actual reference FASTA used for alignment.

Reference-specific k-mer masks must also be generated. The implications of using an unmasked chromosome Y reference for ploidy modelling and Canvas CNV calling remain to be evaluated.

Reference documentation: [Illumina – Reference Genomes](https://support.illumina.com/help/DRAGEN_Germline_Pipeline_v337_OLH_1000000083701/content/source/informatics/apps/refgenomes_swbs_appdraggp.htm).

## Evidence

- [iGenomes hg38 reference comparisons](../../results/reference_comparison/igenomes_hg38_all.txt)
- [NCBI GRCh38 contig structure](../../results/reference_comparison/ncbi_GRCh38_fai.txt)
- [1000 Genomes GRCh38 contig structure](../../results/reference_comparison/1000genomes_GRCh38_fai.txt)
- [NCBI GRCh38 shared-contig comparison](../../results/reference_comparison/ncbi_GRCh38_shared.txt)
- [1000 Genomes GRCh38 shared-contig comparison](../../results/reference_comparison/1000genomes_GRCh38_shared.txt)
- [iGenomes hg19 versus Illumina hg19](../../results/reference_comparison/igenomes_hg19_vs_illumina_hg19_all.txt)
- [Illumina GRCh37 versus Illumina hg19](../../results/reference_comparison/illumina_GRCh37_vs_illumina_hg19_all.txt)
- [iGenomes hg19 versus Illumina GRCh37](../../results/reference_comparison/igenomes_hg19_vs_illumina_GRCh37_all.txt)
- [Chromosome Y PAR masking verification](../../results/reference_comparison/igenomes_hg19_PAR_masking.txt)

See the [GenomeSize comparison reports](../02_genome_size.md#comparison-reports) for the underlying XML metadata comparisons, and the [reference genome guide](../01_reference_genomes.md) for usage.
