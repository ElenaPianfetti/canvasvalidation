# FlagUniqueKmers modification notices

## Modified application

This repository provides a modified variant of the historical Illumina Canvas FlagUniqueKmers utility, version 1.11.0.

The modifications were introduced on 25 November 2026 as part of the Canvas reference input reproducibility investigation.

The modified application is not an official Illumina release.

The original historical application remains available without modification alongside the reproduction variant.

## Original upstream application

- Project: Illumina Canvas
- Application: FlagUniqueKmers
- Version: 1.11.0
- Release tag: `v1.11.0`
- Source commit: `421b37d64f1d972341eea85bfb663b6c0f81c61b`
- Historical licence: GNU General Public License version 3
- Upstream repository: https://github.com/Illumina/canvas

The original upstream copyright and licensing notices are preserved in the accompanying licensing documentation.

The modified FlagUniqueKmers application remains subject to the applicable GPLv3 terms.

## Modification 1: Dictionary size limit

### Identification

- Modification date: 2026-11-25
- Patching utility: `bin/patches/patchKmerLimit.cs`
- Introduction commit: `1ccec2f855c4615f321348eca44c821e68dbc95d`

### Description

The original FlagUniqueKmers implementation uses a maximum dictionary size of 400,000,000 entries.

The patching utility uses Mono.Cecil to locate the static constructor of the `FlagUniqueKmers.KmerChecker` class.

It identifies the integer load instruction containing the original dictionary size constant and replaces its operand with the requested limit.

The utility requires exactly one matching instruction before writing the modified assembly.

The historical reproduction configuration uses a dictionary limit of 85,000,000 entries.

| Parameter                  | Original value | Modified value |
| -------------------------- | -------------- | -------------- |
| Maximum dictionary entries | 400,000,000    | 85,000,000     |

### Scope

The modification changes the dictionary size limit and therefore the partitioning of k-mer processing across multiple passes.

It does not replace the original k-mer encoding or duplicate-detection implementation.

The modification is intended to reproduce the historical uniqueness mask generation behaviour investigated in this repository.

## Modification 2: End-of-pass genomic position bookkeeping

### Identification

- Modification date: 2026-11-25
- Patching utility: `bin/patches/patchBookkeeping.cs`
- Introduction commit: `e70e088d74c036ea0c0f3c2e0afa599350606eb7`

### Description

The historical FlagUniqueKmers implementation uses a signed 32-bit genomic position counter.

The bookkeeping patch modifies the end-of-pass finalisation logic in `KmerChecker.Main()`.

The utility first checks that the input assembly has the expected version, field types, local variable types and instruction patterns.

It also verifies that the supplied offset matches the counter initialisation already present in the input assembly.

The patch then applies the following changes.

#### Duplicate sentinel check

The original end-of-pass condition skips all negative stored positions.

The modified condition skips only the duplicate sentinel value of `-1`.

#### Stored genomic position decoding

The patch interprets the stored signed 32-bit position as an unsigned 32-bit value and widens it to 64 bits.

The supplied offset is then subtracted.

The decoded position is validated to ensure that it is non-negative.

This operation modifies the local copy of the stored genomic position used during finalisation. It does not modify the values stored in the k-mer dictionary.

The production reproduction configuration uses an offset of zero.

The utility does not change the original genomic counter initialisation.

#### Cumulative chromosome offset arithmetic

The local variable used to accumulate chromosome offsets during end-of-pass finalisation is widened from a signed 32-bit integer to a signed 64-bit integer.

The corresponding initialisation and arithmetic instructions are adjusted accordingly.

#### Branch instruction representation

Short intermediate-language branch instructions are expanded to their long forms within the modified method to accommodate the inserted instructions.

### Summary of changes

| Operation                        | Original behaviour        | Modified behaviour                                                  |
| -------------------------------- | ------------------------- | ------------------------------------------------------------------- |
| End-of-pass sentinel check       | Skip negative positions   | Skip only `-1`                                                      |
| Stored genomic position decoding | Signed interpretation     | Unsigned 32-bit decoding, widened to 64 bits and adjusted by offset |
| Cumulative chromosome offset     | 32-bit integer            | 64-bit integer                                                      |
| Genomic counter initialisation   | Zero                      | Unchanged                                                           |
| Genomic counter field type       | 32-bit integer            | Unchanged                                                           |
| Stored dictionary values         | Historical representation | Unchanged                                                           |
| Duplicate-detection logic        | Historical implementation | Unchanged                                                           |

### Scope and limitations

The bookkeeping patch is deliberately restricted to end-of-pass finalisation.

It preserves the original 32-bit genomic position counter and the original duplicate-detection behaviour.

It does not provide a comprehensive correction of integer overflow throughout FlagUniqueKmers.

The modified implementation is intended for historical reproduction and should not be interpreted as a generally corrected k-mer uniqueness implementation.

## Patch application order

The reproduction executable is generated by applying the dictionary limit patch first and the bookkeeping patch second.

The production patch arguments are:

- Dictionary limit: `85000000`
- Bookkeeping offset: `0`

The build procedure is documented in `BUILD.md`.

Both patching utilities are compiled from source during container construction. No precompiled patching utilities or previously generated modified application binaries are required.

## Executable identification

The original and modified application assemblies are stored separately.

| Variant  | Installed path                                     | Command                   |
| -------- | -------------------------------------------------- | ------------------------- |
| Original | `/opt/FlagUniqueKmers/FlagUniqueKmers.exe`         | `FlagUniqueKmers`         |
| Modified | `/opt/FlagUniqueKmers-patched/FlagUniqueKmers.exe` | `FlagUniqueKmers-patched` |

### Original executable SHA-256

```text
d6a0e16080aa59388599a0bce34663f86f889bafa4ccd646285e6e9638820252
```

### Modified executable SHA-256

```text
3c72b9615e079eaee445bf1d6f7baf341b74cf7c819010e2627b416aa738c97b
```

The modified executable generated by the reduced multi-stage container was byte-identical to the modified executable generated by the previous single-stage container.

## Source availability and licensing

The patching utilities are maintained in source form under `bin/patches/` in this repository.

The historical upstream application source is identified in `SOURCE.md`.

These materials document the locally applied modifications and provide the procedure used to reproduce the modified executable.

They do not constitute a verified complete corresponding-source distribution for the modified application.

In particular, the licence terms and corresponding source of the historical external Illumina managed dependencies remain unresolved.

Public redistribution of the modified application and its prebuilt container remains deferred pending resolution of the outstanding licensing and corresponding-source questions.
