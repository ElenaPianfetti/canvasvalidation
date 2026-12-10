# Historical integer overflow in FlagUniqueKmers

## Summary

Regenerating the published Illumina GRCh38 k-mer mask with Canvas 1.40 revealed 19,043,054 case differences, despite identical nucleotide sequences. Investigation of the first discrepancy, historical binaries and controlled synthetic references identified a signed 32-bit genomic position overflow affecting duplicate annotation and multipass termination. A binary-level bookkeeping correction preserving the historical duplicate-handling defect, combined with an 85-million-entry dictionary limit, reproduced the published mask across all 195 contigs with zero nucleotide or case differences.

This case study documents the investigation, not a recommended method for new reference masks. For ordinary generation and comparison see [k-mer usage](../03_kmer.md). All commands are run from the repository root unless a command explicitly changes directory.

## Initial comparison: Canvas 1.40

The k-mer uniqueness mask regenerated using Canvas 1.40 was compared against the publicly distributed Illumina GRCh38 `kmer.fa` across all 195 contigs.

### Overall results

| Metric                                 |     Result |
| -------------------------------------- | ---------: |
| Contigs compared                       |        195 |
| Matching contigs                       |         81 |
| Contigs with differences               |        114 |
| Nucleotide differences                 |          0 |
| Published unique, generated non-unique | 19,043,054 |
| Published non-unique, generated unique |          0 |
| Total case differences                 | 19,043,054 |

No nucleotide differences were detected when ignoring letter case, confirming that the regenerated k-mer FASTA reproduces the nucleotide sequence of the published Illumina file.

However, substantial differences were detected in the uniqueness information encoded by letter case.

### Distribution of differences

| Chromosome group    | Case differences |
| ------------------- | ---------------: |
| Autosomes           |       12,193,004 |
| Allosomes           |        6,374,408 |
| Mitochondria        |                0 |
| Non-primary contigs |          475,642 |
| **Total**           |   **19,043,054** |

The differences are not uniformly distributed across the reference genome:

- Chromosomes 1–12 match the published Illumina mask.
- The first discrepancy is observed at position `chr13:70441854`.
- All remaining autosomes contain discrepancies.
- Both sex chromosomes contain substantial discrepancies.
- The mitochondrial chromosome matches.
- Several non-primary contigs also contain discrepancies.

### Interpretation of initial differences

Two observations are particularly noteworthy.

First, the discrepancies exhibit a non-uniform distribution across the reference genome, with complete agreement for chromosomes 1–12 and the first difference occurring approximately 70.44 Mb into chromosome 13.

Second, all discrepancies occur in the same direction: positions classified as unique in the published Illumina mask are classified as non-unique in the regenerated mask. No positions exhibit the opposite behaviour.

Since the regenerated mask was produced directly from the reference FASTA distributed by Illumina, these differences cannot be attributed to differences between the input reference sequences.

The distribution and directionality of the discrepancies suggest a systematic difference in the behaviour of the k-mer uniqueness algorithm, potentially associated with software version, duplicate handling or the sequential processing of genomic coordinates.

## Integer overflow hypothesis

The location of the first discrepancy is particularly interesting when considering the cumulative length of the chromosomes in the reference FASTA.

Considering the contig order of the Illumina reference, this threshold is reached approximately 70.44 Mb into chromosome 13, quite close to the position of the first observed discrepancy (`chr13:70441854`).

This observation led to the hypothesis that a historical implementation of `FlagUniqueKmers` used a signed 32-bit integer to store cumulative genomic positions, potentially resulting in integer overflow during full-genome processing.

Such an overflow could explain both the distribution of the discrepancies across the reference genome and their systematic directionality.

To investigate this hypothesis, several steps were undertaken:

- Calculation of the genomic position corresponding to the signed 32-bit integer limit.
- Inspection of selected discrepant positions in the published and regenerated k-mer masks.
- Independent verification of 35-mer uniqueness by searching the reference genome for both the forward sequence and its reverse complement.
- Investigation of the Canvas source code and its version history to identify changes in the representation of genomic coordinates.
- Inspection of historical `FlagUniqueKmers` executables to determine the data types used in different Canvas releases.
- Development of controlled experiments using synthetic reference sequences to investigate integer overflow and duplicate k-mer handling.
- Regeneration of the full GRCh38 k-mer mask using a historical Canvas implementation.

The objective of these experiments is to determine whether integer overflow can explain the observed discrepancies and whether the behaviour of the historical implementation can reproduce the publicly distributed Illumina k-mer uniqueness mask.

## Calculation of the integer overflow boundary

The position at which the cumulative genomic coordinate exceeds the maximum signed 32-bit integer value was calculated using the contig lengths and order reported in the Illumina FASTA index.

```bash
awk -v limit=2147483647 '
{
    if (cumulative + $2 > limit) {
        printf "Contig: %s\n", $1
        printf "Cumulative offset: %.0f\n", cumulative
        printf "Local position at INT32_MAX (0-based): %.0f\n", limit - cumulative
        printf "First overflowing position (1-based): %.0f\n", limit - cumulative + 2
        exit
    }

    cumulative += $2
}' references/illumina_GRCh38/Sequence/WholeGenomeFasta/genome.fa.fai
```

Results:

```text
Contig: chr13
Cumulative offset: 2077042982
Local position at INT32_MAX (0-based): 70440665
First overflowing position (1-based): 70440667
```

Assuming zero-based cumulative genomic coordinates, the first overflowing position is only 1,187 bases before the first observed discrepancy.

| Event                      | Genomic position (1-based) |
| -------------------------- | -------------------------- |
| First overflowing position | chr13:70440667             |
| First observed discrepancy | chr13:70441854             |
| Distance                   | 1,187 bp                   |

An exact correspondence between the overflow boundary and the first discrepancy is not necessarily expected. The first observable discrepancy would instead occur when an affected genomic coordinate is involved in an operation that incorrectly handles the overflowed value, such as updating the uniqueness status of a duplicated k-mer.

## Independent verification of k-mer uniqueness

The independent search uses `03c_check_kmer.py` (see the [k-mer guide](../03_kmer.md#check-individual-k-mers) for usage).

The first discrepant position was investigated using:

```bash
python3 -u bin/03c_check_kmer.py \
    --fasta references/illumina_GRCh38/Sequence/WholeGenomeFasta/genome.fa \
    --chr chr13 \
    --pos 70441854
```

Results:

```text
Region:             chr13:70441854-70441888
K-mer:              TAAATAGTGCTGCAATAAACATACTTGTGCATGTA
Reverse complement: TACATGCACAAGTATGTTTATTGCAGCACTATTTA

Hit 1: chr13:70441854 (+)
Hit 2: chrX:34774759 (-)

=== Results ===
Forward occurrences:                     1
Reverse-complement occurrences:          1
Total occurrences:                       2
RESULT: Non-unique 35-mer
```

The independent search identifies two occurrences of the 35-mer across the reference genome, confirming that it is non-unique.

### Inspection of individual mask annotations

The mask annotations were inspected using `03d_inspect_kmer.sh` (see the [k-mer guide](../03_kmer.md#inspect-individual-positions)).

Both occurrences identified by the independent uniqueness search were inspected:

```bash
bash bin/03d_inspect_kmer.sh \
    references/illumina_GRCh38/kmer.fa \
    results/kmer_creation/1.40/illumina_GRCh38/kmer.fa \
    chr13:70441854-70441854 \
    chrX:34774759-34774759
```

Results:

```text
=== chr13:70441854-70441854 ===
FASTA 1: T
FASTA 2: t
CASE DIFFERENCE

=== chrX:34774759-34774759 ===
FASTA 1: t
FASTA 2: t
MATCH
```

| Occurrence         | Published Illumina | Canvas 1.40 | Expected classification |
| ------------------ | ------------------ | ----------- | ----------------------- |
| chr13:70441854 (+) | Unique             | Non-unique  | Non-unique              |
| chrX:34774759 (-)  | Non-unique         | Non-unique  | Non-unique              |

### Interpretation of the duplicate search

The verification confirms that the first discrepancy corresponds to an incorrect uniqueness annotation in the published Illumina mask.

Only the first occurrence of the duplicate k-mer is affected. The subsequent occurrence is correctly classified as non-unique by both masks.

This asymmetric behaviour suggests that the algorithm responsible for generating the published mask may have successfully detected the duplicate but failed to update the uniqueness status of its earlier occurrence.

Together, the following observations support the integer overflow hypothesis:

- The first discrepancy occurs shortly after the signed 32-bit integer boundary.
- No discrepancies are observed on chromosomes preceding that boundary.
- All 19,043,054 mask discrepancies occur in the same direction.
- Independent sequence analysis confirms that the first discrepant k-mer is non-unique.
- The published mask correctly annotates its later occurrence but incorrectly annotates its earlier occurrence.

These observations motivate an investigation of historical Canvas implementations, focusing on the representation of cumulative genomic coordinates and the handling of previously encountered k-mers during duplicate detection.

## Identification of a historical Canvas release

To experimentally reproduce the integer overflow behaviour, a historical version of `FlagUniqueKmers` containing the signed 32-bit `GenomePosition` counter was required.

The [Canvas GitHub repository](https://github.com/Illumina/canvas) was cloned and the declaration of `GenomePosition` inspected across the available Git tags:

```bash
git clone https://github.com/Illumina/canvas.git
(
cd canvas

while IFS= read -r tag; do
    declaration=$(git grep -h -E \
        'private (int|long) GenomePosition;' \
        "$tag" -- '*KmerChecker.cs' 2>/dev/null || true)

    printf "%-30s %s\n" "$tag" "$declaration"
done < <(git tag | sort -V)
)
```

The relevant results are summarised below:

| Git tag                  | GenomePosition type |
| ------------------------ | ------------------- |
| `v1.11.0`                | Int32               |
| `1.19.1`                 | Int32               |
| `v1.25.0`                | Int32               |
| `1.28.0.272`             | Int32               |
| `1.29.0`                 | Int32               |
| `1.30.0-test`            | Int32               |
| `1.30.0.722+master`      | Int64               |
| Subsequent examined tags | Int64               |

Based on these results, Canvas 1.29 was initially selected and downloaded from the official GitHub releases:

```bash
mkdir -p releases/Canvas-1.29

wget https://github.com/Illumina/canvas/releases/download/1.29.0/Canvas-1.29_x64.tar.gz \
    -O releases/Canvas-1.29_x64.tar.gz

tar -xzf releases/Canvas-1.29_x64.tar.gz \
    -C releases/Canvas-1.29 \
    && rm releases/Canvas-1.29_x64.tar.gz
```

The compiled assembly was inspected using `monodis`:

```bash
monodis --fields \
    releases/Canvas-1.29/Tools/FlagUniqueKmers/FlagUniqueKmers.dll \
    | grep GenomePosition
```

The compiled assembly already contained a signed 64-bit counter:

```text
7: int64 GenomePosition: private
```

The assembly metadata was inspected to verify the version:

```bash
monodis --assembly \
    releases/Canvas-1.29/Tools/FlagUniqueKmers/FlagUniqueKmers.dll
```

```text
Name:          FlagUniqueKmers
Version:       1.29.0.277
```

This revealed a discrepancy between the source code associated with the `1.29.0` Git tag and the distributed binary.

An earlier release, Canvas 1.11, was therefore downloaded:

```bash
mkdir -p releases/Canvas-1.11

wget https://github.com/Illumina/canvas/releases/download/v1.11.0/Canvas-1.11.0_x64.zip \
    -O releases/Canvas-1.11.0_x64.zip

unzip releases/Canvas-1.11.0_x64.zip \
    -d releases/Canvas-1.11 \
    && rm releases/Canvas-1.11.0_x64.zip
```

Inspection of the compiled executable confirmed that it retained the signed 32-bit counter:

```bash
monodis --fields \
    releases/Canvas-1.11/1.11.0/Tools/FlagUniqueKmers/FlagUniqueKmers.exe \
    | grep GenomePosition
```

```text
7: int32 GenomePosition: private
```

Canvas 1.11 was consequently selected for the experimental reproduction of the integer overflow behaviour.

The historical runtime is isolated in a Docker image using Ubuntu 26.04 and Mono:

```bash
docker build -t canvas:1.11.0 containers/canvas-1.11/
```

The modern Canvas 1.40 run used the 400-million-entry configuration. The historical full-genome reproduction uses 85 million entries.

> For convenience, the original FlagUniqueKmers assemblies are included in this repository, allowing direct inspection without downloading the complete Canvas distributions.

## Adjustment of the maximum dictionary capacity

The historical `FlagUniqueKmers` implementation defines a maximum dictionary capacity of 400 million entries:

```csharp
static private int MaxDictEntries = 400000000;
Dictionary<string, long> Kmers = new Dictionary<string, long>();
```

Depending on the amount of available RAM, this limit may be too high, causing the application to run out of memory during a pass before reaching the limit, or at the end of the pass before starting the next one.

Reducing the maximum dictionary capacity allows the algorithm to process the reference in smaller batches at the cost of an increased number of passes and longer execution times.

### Patching the dictionary limit

To adjust the dictionary capacity, [`patchKmerLimit.cs`](../../bin/patches/patchKmerLimit.cs) was developed using the `Mono.Cecil` library.

The utility:

- Reads the original compiled assembly.
- Locates the `FlagUniqueKmers.KmerChecker` class and its static constructor (`.cctor`).
- Identifies the IL instruction containing the original dictionary limit of 400 million entries.
- Replaces its operand with a user-specified positive integer.
- Verifies that exactly one instruction has been modified.
- Writes the modified assembly to a separate output file.

### Compilation of the patching utility

The utility can be compiled within the Canvas 1.11 Docker environment using the Mono C# compiler and `Mono.Cecil`:

```bash
docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/bin/patches:/patching" \
    --entrypoint mcs \
    canvas:1.11.0 \
    -r:/usr/lib/mono/gac/Mono.Cecil/0.11.1.0__0738eb9f132ed756/Mono.Cecil.dll \
    -out:/patching/patchKmerLimit.exe \
    /patching/patchKmerLimit.cs
```

### Application of the patch

The automated patch preparation applies a dictionary limit of 85 million entries before applying the bookkeeping correction. The dictionary-only intermediate is temporary; only the final full-genome patched executable is retained.

```bash
bash bin/patches/create_patches.sh
```

The dictionary limit in the final patched executable can be verified using:

```bash
monodis patches/Canvas-1.11/dict85M_bookkeeping/FlagUniqueKmers.exe \
    | grep -B 2 'stsfld.*MaxDictEntries'
```

The expected operand is `85000000`. The automated inspection script records the actual IL instructions.

The dictionary capacity can therefore be adjusted according to the memory available on the execution system, while retaining the historical integer overflow behaviour required for this investigation.

## Attempt to regenerate the full GRCh38 k-mer mask

Following the adjustment of the maximum dictionary capacity, an attempt was made to regenerate the full GRCh38 k-mer mask using Canvas 1.11.

The algorithm eventually became trapped in an infinite loop, repeatedly performing additional passes without completing the uniqueness annotation.

This behaviour was observed when processing chromosome 13, where the cumulative genomic position exceeds the maximum value of a signed 32-bit integer. This observation further supported the integer overflow hypothesis and suggested that the overflow might also interfere with the termination of the multipass algorithm.

Investigating this behaviour directly on the full human reference was computationally expensive.

To isolate the effects of integer overflow, two small synthetic references were generated and an additional patching utility was developed to initialise the genomic position counter close to `Int32.MaxValue`.

## Generation of synthetic test references

To isolate the effects of integer overflow, two deterministic synthetic references were generated using a fixed random seed.

| Reference               | Generator                                                                        | Purpose                                                          |
| ----------------------- | -------------------------------------------------------------------------------- | ---------------------------------------------------------------- |
| `TwoChromOverflowTest`  | [`create_multichrom_ref.py`](../../bin/test_references/create_multichrom_ref.py) | Investigation of duplicate k-mer handling after integer overflow |
| `MultipassOverflowTest` | [`create_multipass_ref.py`](../../bin/test_references/create_multipass_ref.py)   | Investigation of multipass processing after integer overflow     |

The references can be generated using:

```bash
python3 bin/test_references/create_multichrom_ref.py
python3 bin/test_references/create_multipass_ref.py
```

Both references contain 40 initial `N` bases, allowing the genomic position counter to overflow before encountering the first valid 35-mer when initialised sufficiently close to the signed 32-bit integer limit.

The first reference consists of two chromosomes containing three valid 35-mers each, with one 35-mer shared between the two chromosomes.

The second reference consists of a single chromosome containing four distinct valid 35-mers. By reducing the dictionary capacity below four entries, the algorithm can be forced to perform multiple processing passes on a very small reference.

## Controlled reproduction of integer overflow

To reproduce integer overflow, [`patchGenomePosition.cs`](../../bin/patches/patchGenomePosition.cs) was developed.

The utility locates the initialisation of `GenomePosition` within `KmerChecker.Main` and replaces its initial value of zero with a user-specified integer. It verifies that the field is a signed 32-bit integer and that exactly one initialisation instruction is modified, leaving subsequent counter increments unchanged.

### Compilation of the patching utility

```bash
docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/bin/patches:/patching" \
    --entrypoint mcs \
    canvas:1.11.0 \
    -r:/usr/lib/mono/gac/Mono.Cecil/0.11.1.0__0738eb9f132ed756/Mono.Cecil.dll \
    -out:/patching/patchGenomePosition.exe \
    /patching/patchGenomePosition.cs
```

### Application of the patch

The genomic position counter was initialised to `2147483627` (`Int32.MaxValue - 20`), causing integer overflow after 21 increments.

```bash
mkdir -p patches/Canvas-1.11/overflow_test

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/bin/patches:/patching:ro" \
    -v "$PWD/patches:/patches" \
    --entrypoint mono \
    canvas:1.11.0 \
    /patching/patchGenomePosition.exe \
    /opt/FlagUniqueKmers/FlagUniqueKmers.exe \
    /patches/Canvas-1.11/overflow_test/FlagUniqueKmers.exe \
    2147483627
```

The modification can be verified using:

```bash
monodis patches/Canvas-1.11/overflow_test/FlagUniqueKmers.exe \
    | grep -B 3 'stfld.*GenomePosition'
```

Since the synthetic references contain 40 initial `N` bases, the genomic position counter overflows before encountering the first valid 35-mer.

### Investigation of duplicate k-mer handling

The `TwoChromOverflowTest` reference was processed using both the original and the patched Canvas 1.11 executables.

The original executable was used as a control:

```bash
mkdir -p results/kmer_creation/1.11/TwoChromOverflowTest/control

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/references/TwoChromOverflowTest:/reference:ro" \
    -v "$PWD/results/kmer_creation/1.11/TwoChromOverflowTest/control:/output" \
    canvas:1.11.0 \
    /reference/genome.fa \
    /output/kmer.fa
```

The experiment was repeated using the executable with the modified genomic position initialisation:

```bash
mkdir -p results/kmer_creation/1.11/TwoChromOverflowTest/overflow

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/patches/Canvas-1.11/overflow_test/FlagUniqueKmers.exe:/opt/FlagUniqueKmers/FlagUniqueKmers.exe:ro" \
    -v "$PWD/references/TwoChromOverflowTest:/reference:ro" \
    -v "$PWD/results/kmer_creation/1.11/TwoChromOverflowTest/overflow:/output" \
    canvas:1.11.0 \
    /reference/genome.fa \
    /output/kmer.fa
```

The resulting k-mer masks were compared using:

```bash
python3 -u bin/03b_compare_kmer.py \
    results/kmer_creation/1.11/TwoChromOverflowTest/control/kmer.fa \
    results/kmer_creation/1.11/TwoChromOverflowTest/overflow/kmer.fa \
    --all-contigs
```

### Results

The comparison identified a single difference in the uniqueness annotation at position `chrA:41`.

| Metric                              | Result |
| ----------------------------------- | -----: |
| Contigs compared                    |      2 |
| Matching contigs                    |      1 |
| Contigs with differences            |      1 |
| Nucleotide differences              |      0 |
| Control unique, overflow non-unique |      0 |
| Control non-unique, overflow unique |      1 |
| Total case differences              |      1 |

The annotations of the two occurrences of the shared 35-mer were:

| Position  | Control          | Overflow     |
| --------- | ---------------- | ------------ |
| `chrA:41` | `a` (non-unique) | `A` (unique) |
| `chrB:41` | Non-unique       | Non-unique   |

### Discussion

In the control experiment, both occurrences of the duplicated 35-mer were correctly annotated as non-unique.

In the overflow experiment, the first occurrence was incorrectly annotated as unique, while the second occurrence remained correctly annotated as non-unique.

This behaviour is consistent with the historical duplicate-handling implementation:

```csharp
long oldPos = Kmers[key];

if (oldPos >= 0)
{
    // Mark the previous occurrence as non-unique.
}
```

Following integer overflow, the genomic position of the first occurrence becomes negative before being stored in the dictionary. When the duplicated k-mer is subsequently encountered, the condition `oldPos >= 0` is not satisfied, preventing the first occurrence from being marked as non-unique.

The current occurrence, however, is still correctly marked as non-unique.

This experimentally reproduces the asymmetric annotation previously observed for the duplicated 35-mer at `chr13:70441854` and `chrX:34774759` in the Illumina GRCh38 k-mer mask.

The experiment therefore confirms that the signed 32-bit integer overflow can produce the observed incorrect uniqueness annotations.

However, it does not yet explain the failure of the algorithm to terminate during full-genome processing. This behaviour is investigated separately using the `MultipassOverflowTest` reference.

### Investigation of multipass processing

To investigate the infinite loop observed during full-genome processing at chr13, the `MultipassOverflowTest` reference was processed using a dictionary capacity of two entries.

Since the reference contains four distinct valid 35-mers, this configuration forces the algorithm to perform multiple processing passes.

Two patched executables were generated using the previously described patching utilities:

| Executable       | MaxDictEntries | Initial GenomePosition |
| ---------------- | -------------: | ---------------------: |
| `dict2`          |              2 |                      0 |
| `dict2_overflow` |              2 |             2147483627 |

The control executable was generated by applying only the dictionary capacity patch. The overflow executable was generated by subsequently applying the genomic position initialisation patch. With the patching utilities compiled as above, the following commands recreate the two configurations:

```bash
mkdir -p patches/Canvas-1.11/{dict2,dict2_overflow}

docker run --rm --user "$(id -u):$(id -g)" \
    -v "$PWD/bin/patches:/patching:ro" \
    -v "$PWD/patches:/patches" --entrypoint mono canvas:1.11.0 \
    /patching/patchKmerLimit.exe /opt/FlagUniqueKmers/FlagUniqueKmers.exe \
    /patches/Canvas-1.11/dict2/FlagUniqueKmers.exe 2

docker run --rm --user "$(id -u):$(id -g)" \
    -v "$PWD/bin/patches:/patching:ro" \
    -v "$PWD/patches:/patches" --entrypoint mono canvas:1.11.0 \
    /patching/patchGenomePosition.exe /patches/Canvas-1.11/dict2/FlagUniqueKmers.exe \
    /patches/Canvas-1.11/dict2_overflow/FlagUniqueKmers.exe 2147483627
```

These commands reconstruct the documented configurations from the supplied patch interfaces; they have not been rerun during the documentation refactor.

**Control experiment**

```bash
mkdir -p results/kmer_creation/1.11/MultipassOverflowTest/control

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/patches/Canvas-1.11/dict2/FlagUniqueKmers.exe:/opt/FlagUniqueKmers/FlagUniqueKmers.exe:ro" \
    -v "$PWD/references/MultipassOverflowTest:/reference:ro" \
    -v "$PWD/results/kmer_creation/1.11/MultipassOverflowTest/control:/output" \
    canvas:1.11.0 \
    /reference/genome.fa \
    /output/kmer.fa
```

The control experiment successfully completed after two processing passes:

```text
>>>Pass 1: flagged 2 unique kmers
>>>Pass 2: flagged 2 unique kmers

Flagging complete
Output written to /output/kmer.fa
```

**Overflow experiment**

The experiment was repeated using the executable containing both patches. A two-second timeout was introduced to prevent uncontrolled execution.

```bash
mkdir -p results/kmer_creation/1.11/MultipassOverflowTest/overflow

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/patches/Canvas-1.11/dict2_overflow/FlagUniqueKmers.exe:/opt/FlagUniqueKmers/FlagUniqueKmers.exe:ro" \
    -v "$PWD/references/MultipassOverflowTest:/reference:ro" \
    -v "$PWD/results/kmer_creation/1.11/MultipassOverflowTest/overflow:/output" \
    --entrypoint timeout \
    canvas:1.11.0 \
    2s mono /opt/FlagUniqueKmers/FlagUniqueKmers.exe \
    /reference/genome.fa \
    /output/kmer.fa \
    > results/kmer_creation/1.11/MultipassOverflowTest/overflow/run.log 2>&1
```

Unlike the control experiment, the overflow experiment repeatedly performed additional passes without flagging any unique k-mers.

An excerpt from the end of the execution log is shown below:

```text
>>>Pass 95865: flagged 0 unique kmers
>>>Pass 95866: flagged 0 unique kmers
>>>Pass 95867: flagged 0 unique kmers
```

**Results**

| Metric                         | Control | Overflow |
| ------------------------------ | ------: | -------: |
| Dictionary capacity            |       2 |        2 |
| Distinct valid 35-mers         |       4 |        4 |
| Unique k-mers flagged per pass |       2 |        0 |
| Processing passes observed     |       2 |    95867 |
| Successful termination         |     Yes |       No |

**Discussion**

The historical implementation contains an additional check during the finalisation of dictionary entries at the end of each processing pass:

```csharp
long oldPos = Kmers[key];

if (oldPos < 0)
    continue;
```

This condition is intended to exclude dictionary entries corresponding to k-mers already identified as non-unique.

However, following integer overflow, valid genomic positions are also represented by negative integers. Consequently, these positions are incorrectly skipped and are not marked as finished.

When the dictionary capacity is insufficient to process all distinct k-mers in a single pass, the algorithm requires additional passes. Since the overflowed positions are never finalized, subsequent passes repeatedly process the same unfinished positions without making progress.

This experimentally reproduces the apparent infinite loop previously observed during full-genome processing at chr13.

Together, the two controlled experiments demonstrate two distinct consequences of the signed 32-bit integer overflow:

- Incorrect annotation of the first occurrence of duplicated k-mers.
- Failure of multipass processing to finalize unique k-mers and terminate.

To regenerate the historical Illumina k-mer mask using a reduced dictionary capacity, the multipass bookkeeping must therefore be corrected while preserving the incorrect duplicate-handling behaviour associated with integer overflow.

## Correction of multipass bookkeeping

The controlled experiments demonstrated that integer overflow affects both duplicate k-mer annotation and the termination of multipass processing.

To reproduce the historical Illumina k-mer mask, the termination problem must be resolved while preserving the incorrect duplicate annotation behaviour.

The [`patchBookkeeping.cs`](../../bin/patches/patchBookkeeping.cs) patch modifies only the end-of-pass bookkeeping:

- Replaces the negative-position check with an explicit check for the duplicate sentinel (`-1`).
- Recovers the unsigned genomic coordinate represented by the overflowed signed 32-bit integer.
- Compensates for the artificial starting offset used in the synthetic experiments.
- Uses a 64-bit integer for cumulative chromosome offsets during finalisation.

The `GenomePosition` field remains a signed 32-bit integer, and the duplicate-handling instructions remain unchanged.

### Compilation of the patching utility

```bash
docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/bin/patches:/patching" \
    --entrypoint mcs \
    canvas:1.11.0 \
    -r:/usr/lib/mono/gac/Mono.Cecil/0.11.1.0__0738eb9f132ed756/Mono.Cecil.dll \
    -out:/patching/patchBookkeeping.exe \
    /patching/patchBookkeeping.cs
```

### Application of the patch

The bookkeeping patch was applied to the executable previously used to reproduce the multipass termination failure:

```bash
mkdir -p patches/Canvas-1.11/dict2_overflow_bookkeeping

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/bin/patches:/patching:ro" \
    -v "$PWD/patches:/patches" \
    --entrypoint mono \
    canvas:1.11.0 \
    /patching/patchBookkeeping.exe \
    /patches/Canvas-1.11/dict2_overflow/FlagUniqueKmers.exe \
    /patches/Canvas-1.11/dict2_overflow_bookkeeping/FlagUniqueKmers.exe \
    2147483627
```

### Validation of multipass termination

The `MultipassOverflowTest` experiment was repeated using the bookkeeping-patched executable.

```bash
mkdir -p results/kmer_creation/1.11/MultipassOverflowTest/bookkeeping

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/patches/Canvas-1.11/dict2_overflow_bookkeeping/FlagUniqueKmers.exe:/opt/FlagUniqueKmers/FlagUniqueKmers.exe:ro" \
    -v "$PWD/references/MultipassOverflowTest:/reference:ro" \
    -v "$PWD/results/kmer_creation/1.11/MultipassOverflowTest/bookkeeping:/output" \
    canvas:1.11.0 \
    /reference/genome.fa \
    /output/kmer.fa
```

Unlike the previous overflow experiment, the patched executable terminated successfully.

Comparison against the control experiment identified no nucleotide or case differences.

### Validation of historical duplicate annotation

To verify that the bookkeeping correction did not alter the historical duplicate-handling behaviour, the same patch was applied to the executable used in the `TwoChromOverflowTest` experiment.

```bash
mkdir -p patches/Canvas-1.11/overflow_bookkeeping

docker run --rm \
    --user "$(id -u):$(id -g)" \
    -v "$PWD/bin/patches:/patching:ro" \
    -v "$PWD/patches:/patches" \
    --entrypoint mono \
    canvas:1.11.0 \
    /patching/patchBookkeeping.exe \
    /patches/Canvas-1.11/overflow_test/FlagUniqueKmers.exe \
    /patches/Canvas-1.11/overflow_bookkeeping/FlagUniqueKmers.exe \
    2147483627
```

The two-chromosome reference was processed again using the resulting executable. Its output can be regenerated using the same Docker invocation as the overflow experiment, substituting the `overflow_bookkeeping` executable and a separate output directory.

The following comparisons summarize the validation; the original reports are linked at the end of this document.

| Reference             | Comparison               | Nucleotide differences | Case differences |
| --------------------- | ------------------------ | ---------------------: | ---------------: |
| MultipassOverflowTest | Control vs. bookkeeping  |                      0 |                0 |
| TwoChromOverflowTest  | Overflow vs. bookkeeping |                      0 |                0 |
| TwoChromOverflowTest  | Control vs. bookkeeping  |                      0 |                1 |

The single difference against the two-chromosome control remained at `chrA:41`, where the first occurrence of the duplicated 35-mer was incorrectly annotated as unique.

### Discussion

The controlled experiments demonstrate that the bookkeeping correction resolves the multipass termination problem while preserving the historical integer overflow behaviour responsible for incorrect duplicate annotation.

The patched executable can therefore be used to investigate whether the historical Illumina GRCh38 k-mer mask can be reproduced using a reduced dictionary capacity.

For full-genome processing, the artificial genomic position offset must be set to zero.

## Reproduction of the historical Illumina GRCh38 k-mer mask

Following the identification of the integer overflow bug and the correction of the multipass bookkeeping, the full Illumina GRCh38 reference was processed using the historical Canvas 1.11 implementation.

The following configuration was used for the successful reproduction:

| Parameter                               | Value      |
| --------------------------------------- | ---------- |
| Canvas version                          | 1.11.0     |
| K-mer length                            | 35         |
| Maximum dictionary capacity             | 85,000,000 |
| GenomePosition type                     | Int32      |
| Initial GenomePosition                  | 0          |
| Multipass bookkeeping                   | Corrected  |
| Historical duplicate-handling behaviour | Preserved  |

The original release executable was modified directly using `patchKmerLimit.cs` and `patchBookkeeping.cs` with an initial genomic position of zero. No source recompilation was required.

The generated k-mer mask was compared against the original Illumina mask using `03b_compare_kmer.py`, including all reference contigs.

### Results

```text
============================================================
FINAL SUMMARY
============================================================
Contigs compared:                               195
Matching contigs:                               195
Contigs with differences:                         0
Total nucleotide differences:                     0
Total downloaded unique, generated non-unique:    0
Total downloaded non-unique, generated unique:    0
Total case differences:                           0
```

Comparison with the initial regeneration attempt using Canvas 1.40:

| Metric                   | Canvas 1.40 | Patched Canvas 1.11 |
| ------------------------ | ----------: | ------------------: |
| Contigs compared         |         195 |                 195 |
| Matching contigs         |          81 |                 195 |
| Contigs with differences |         114 |                   0 |
| Nucleotide differences   |           0 |                   0 |
| Case differences         |  19,043,054 |                   0 |

### Discussion

The reconstructed k-mer mask exhibits complete nucleotide and case agreement with the original Illumina GRCh38 k-mer mask across all 195 contigs.

These results strongly support the hypothesis that the discrepancies observed when regenerating the mask using Canvas 1.40 originate from the historical signed 32-bit integer overflow in `FlagUniqueKmers`.

By preserving the historical duplicate-handling behaviour while correcting the multipass bookkeeping, it was possible to reproduce the original uniqueness annotations using a reduced dictionary capacity.

## Reproducibility and evidence

The manual commands above document the original investigation. The current independent experiment scripts automate the same controlled experiments and reproduce the 85M binary-level full-genome run. With the shared environment and reference downloads prepared as described in the [README](../../README.md#setup-and-reproduction), run:

```bash
bash bin/patches/create_patches.sh
bash bin/experiments/check_kmer_overflow.sh
bash bin/experiments/generate_synthetic_masks.sh
bash bin/experiments/generate_fullgenome_masks.sh
bash bin/experiments/compare_kmer_masks.sh
bash bin/experiments/inspect_canvas_versions.sh
```

Omit the full-genome generation command to analyse existing masks. The two generation wrappers accept `--force`. Patch creation prepares the five synthetic experiment patches and the final full-genome patched executable together. Historical generation retains raw logs locally and writes timestamp-sanitised logs; the timeout summary retains the actual pass counts and can differ between runs.

- [Modern mask comparison](../../results/kmer_creation/1.40/illumina_GRCh38/comparison.txt)
- [Integer overflow boundary calculation](../../results/kmer_creation/investigation/overflow_boundary.txt)
- [Independent 35-mer uniqueness verification](../../results/kmer_creation/investigation/first_discrepancy_uniqueness.txt)
- [Inspection of individual mask annotations](../../results/kmer_creation/investigation/first_discrepancy_annotations.txt)
- [GenomePosition declarations across source versions](../../results/kmer_creation/investigation/genome_position_source_versions.txt)
- [Compiled binary inspection](../../results/kmer_creation/investigation/genome_position_binary_versions.txt)
- [IL patch verification](../../results/kmer_creation/investigation/patch_verification.txt)
- [Two-chromosome overflow comparison](../../results/kmer_creation/1.11/TwoChromOverflowTest/comparison.txt)
- [Multipass failure log summary](../../results/kmer_creation/1.11/MultipassOverflowTest/overflow_summary.txt)
- [Multipass bookkeeping comparison](../../results/kmer_creation/1.11/MultipassOverflowTest/comparison_bookkeeping.txt)
- [Overflow versus bookkeeping](../../results/kmer_creation/1.11/TwoChromOverflowTest/comparison_overflow_bookkeeping.txt)
- [Control versus bookkeeping](../../results/kmer_creation/1.11/TwoChromOverflowTest/comparison_control_bookkeeping.txt)
- [Successful full-genome comparison](../../results/kmer_creation/1.11/dict85M_bookkeeping/illumina_GRCh38/comparison.txt)
- [Full-genome sanitised execution log](../../results/kmer_creation/1.11/dict85M_bookkeeping/illumina_GRCh38/run_sanitized.log)

Full-genome agreement does not prove which exact historical executable originally generated the published file, nor establish functional equivalence in CNV calling.
