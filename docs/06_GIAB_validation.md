# GIAB functional validation

## Dataset

The Genome in a Bottle (GIAB) HG002 Illumina 2×250 bp WGS dataset is used to prepare nested 10× and 30× read subsets for functional validation of Canvas. The original [paired FASTQs](https://42basepairs.com/browse/s3/giab/data/AshkenazimTrio/HG002_NA24385_son/NIST_Illumina_2x250bps/reads) comprise 34 paired chunks across two sequencing lanes.

## Read preparation

Use the [shared project environment](../README.md#setup-and-reproduction), which includes SeqKit 2.14.0. Run the following commands from the repository root. The original FASTQs may be stored outside the repository.

### Download

```bash
bash bin/GIAB_validation/download_hg002_fastqs.sh --fastqs /path/to/fastqs
```

The script downloads all 68 FASTQs and both published checksum files, reusing existing nonempty files. Checksum verification is a separate step; the script does not verify them automatically.

### Calculate FASTQ statistics

```bash
bash bin/GIAB_validation/calculate_hg002_stats.sh --fastqs /path/to/fastqs
```

The script uses `seqkit stats -j 8 -T` to calculate per-file read counts and sequence lengths for the complete dataset. The report is saved in [`results/GIAB_validation/HG002_fastq_stats.tsv`](../results/GIAB_validation/HG002_fastq_stats.tsv), using filenames without their storage paths. Existing nonempty reports are reused unless `--force` is supplied. All 68 original FASTQs must be present when generating or regenerating the report.

| Metric | Value |
|---|---:|
| Read pairs | 441,957,241 |
| Total sequenced bases | 219,763,641,914 |
| Assumed haploid genome size | 3,100,000,000 bp |
| Estimated raw coverage | 70.89× |

### Downsample

```bash
python3 bin/GIAB_validation/downsample_hg002.py --fastqs /path/to/fastqs
```

Sampling fractions are calculated from the fixed total sequenced bases above and the assumed haploid genome size. The statistics report provides the provenance of these constants; it is not read by the downsampling script.

Each read pair is sampled together using a deterministic seed (2026–2059, one per chunk). The same random draw is used for both target depths, making the 10× subset a subset of the 30× dataset. Pair identifiers and sequence/quality lengths are checked during processing.

Completed chunks are stored in `GIAB/samples/HG002/downsampling_chunks/`, without merged FASTQs. Available input pairs can be processed in batches; completed checkpoints can be reused even when their original FASTQs have been moved elsewhere. Use `--force` to regenerate chunks with available input pairs. Once all 34 chunks are complete, aggregate statistics are written to `GIAB/samples/HG002/downsampling_stats.tsv`.

The target depths describe estimated raw sequencing coverage, not measured alignment coverage. Neither script deletes original FASTQs.


### FASTQ quality control

FastQC was run on the 10× and 30× downsampled HG002 FASTQs to assess sequencing quality before alignment.

The HTML reports are available in [results/GIAB_validation/](../results/GIAB_validation/).


### Alignment and variant compatibility

Compatibility between the eight BAM files, their corresponding reference FASTAs and the HG002 GIAB benchmark VCF was verified using:

```bash
bash bin/GIAB_validation/check_hg002_compatibility.sh
```

All BAM contig names and lengths match their corresponding reference FASTAs. All chromosomes containing variant records are present in each reference, and no reference allele mismatches were detected.

The same benchmark VCF can therefore be used across all four GRCh38 reference distributions and both sequencing depths without reference-specific modifications.

See the [compatibility report](../results/GIAB_validation/HG002_compatibility.txt).

### Alignment statistics

The eight coordinate-sorted, duplicate-marked BAM files were indexed and assessed using samtools.

```bash
bash bin/GIAB_validation/calculate_hg002_alignment_stats.sh
python bin/GIAB_validation/summarise_hg002_alignment_stats.py
```

Individual alignment reports are available in [results/GIAB_validation/alignment_stats/](../results/GIAB_validation/alignment_stats/), alongside the [consolidated summary](../results/GIAB_validation/HG002_alignment_stats.tsv).

Alignment percentages are calculated relative to primary read counts. Mean sequencing depth and coverage breadth are calculated across chromosomes 1–22, weighted by chromosome length to ensure comparability across reference distributions.

Effective autosomal sequencing depth ranges from 9.757× to 9.927× for the 10× datasets and from 29.012× to 29.505× for the 30× datasets.