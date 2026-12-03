#!/usr/bin/env python3
"""Transfer primary chromosome uniqueness annotations between indexed Canvas masks."""

import argparse
import json
import shutil
from pathlib import Path
import sys

PRIMARY_CONTIGS = {f'chr{number}' for number in range(1, 23)} | {'chrX', 'chrY', 'chrM'}
CHUNK_SIZE = 1_200_000
LINE_LENGTH = 60


def read_index(fasta):
    index = {}
    with Path(f'{fasta}.fai').open() as handle:
        for line in handle:
            name, length, offset, line_bases, line_bytes = line.rstrip('\n').split('\t')[:5]
            length, offset, line_bases, line_bytes = map(int, (length, offset, line_bases, line_bytes))
            if name in index or length <= 0 or offset < 0 or not 0 < line_bases <= line_bytes:
                raise ValueError(f'Invalid index entry for {name}: {fasta}.fai')
            index[name] = (length, offset, line_bases, line_bytes)
    if not PRIMARY_CONTIGS <= index.keys():
        raise ValueError(f'Missing primary contigs in {fasta}.fai: {sorted(PRIMARY_CONTIGS - index.keys())}')
    return index


def read_sequence(handle, entry, start, end):
    _, offset, line_bases, line_bytes = entry
    first_byte = offset + start // line_bases * line_bytes + start % line_bases
    last_base = end - 1
    last_byte = offset + last_base // line_bases * line_bytes + last_base % line_bases
    handle.seek(first_byte)
    sequence = handle.read(last_byte - first_byte + 1).replace(b'\n', b'').replace(b'\r', b'')
    if len(sequence) != end - start:
        raise ValueError(f'FASTA/index mismatch: {handle.name}, bases {start + 1}-{end}')
    return sequence


def file_metadata(path):
    metadata = path.stat()
    return {'path': str(path), 'size': metadata.st_size, 'mtime_ns': metadata.st_mtime_ns}


def create_hybrid(recipient, donor, output):
    sources = (recipient, Path(f'{recipient}.fai'), donor, Path(f'{donor}.fai'))
    if output.resolve() in {path.resolve() for path in sources}:
        raise ValueError('Output must not overwrite an input mask or index')
    manifest = Path(f'{output}.json')
    if manifest.resolve() in {path.resolve() for path in sources}:
        raise ValueError('Manifest must not overwrite an input')
    provenance = {'format': 1, 'sources': [file_metadata(path) for path in sources], 'primary_contigs': sorted(PRIMARY_CONTIGS)}
    for fasta in (recipient, donor):
        if fasta.stat().st_mtime_ns > Path(f'{fasta}.fai').stat().st_mtime_ns:
            raise ValueError(f'Stale FASTA index: {fasta}.fai')
    recipient_index = read_index(recipient)
    donor_index = read_index(donor)
    for contig in PRIMARY_CONTIGS:
        if recipient_index[contig][0] != donor_index[contig][0]:
            raise ValueError(f'Primary chromosome length differs: {contig}')
    if output.exists() or manifest.exists():
        if output.is_file() and manifest.is_file():
            expected = {**provenance, 'output': file_metadata(output)}
            if json.loads(manifest.read_text()) == expected:
                print(f'Reusing hybrid mask: {output}')
                return
        raise ValueError(f'Existing hybrid mask or manifest is stale/incomplete: {output}. Move both before regenerating.')
    output.parent.mkdir(parents=True, exist_ok=True)
    required_bytes = sum(length + (length + LINE_LENGTH - 1) // LINE_LENGTH + len(name) + 2
                         for name, (length, *_) in recipient_index.items())
    if shutil.disk_usage(output.parent).free < required_bytes:
        raise ValueError(f'Insufficient disk space for hybrid mask: {required_bytes:,} bytes required')
    partial = Path(f'{output}.part')
    manifest_partial = Path(f'{manifest}.part')
    # Use exclusive creation so concurrent executions cannot overwrite staged data.
    with partial.open('xb') as output_handle:
        try:
            with recipient.open('rb') as recipient_handle, donor.open('rb') as donor_handle:
                for contig, entry in recipient_index.items():
                    output_handle.write(f'>{contig}\n'.encode('ascii'))
                    length = entry[0]
                    for start in range(0, length, CHUNK_SIZE):
                        end = min(start + CHUNK_SIZE, length)
                        sequence = read_sequence(recipient_handle, entry, start, end)
                        if contig in PRIMARY_CONTIGS:
                            donor_sequence = read_sequence(donor_handle, donor_index[contig], start, end)
                            if sequence.upper() != donor_sequence.upper():
                                raise ValueError(f'Primary nucleotide sequences differ: {contig}:{start + 1}-{end}')
                            # Exact case-insensitive equality makes copying donor case safe.
                            sequence = donor_sequence
                        wrapped = b'\n'.join(sequence[offset:offset + LINE_LENGTH] for offset in range(0, len(sequence), LINE_LENGTH))
                        output_handle.write(wrapped + b'\n')
            if provenance['sources'] != [file_metadata(path) for path in sources]:
                raise ValueError('Input masks or indexes changed during generation')
            output_handle.flush()
            output_metadata = {**file_metadata(partial), 'path': str(output)}
            with manifest_partial.open('x') as manifest_handle:
                json.dump({**provenance, 'output': output_metadata}, manifest_handle, indent=2)
                manifest_handle.write('\n')
            partial.rename(output)
            manifest_partial.rename(manifest)
            print(f'Created hybrid mask: {output}')
        except (OSError, ValueError):
            partial.unlink(missing_ok=True)
            # A staged manifest may have been left by a prior interrupted execution; retain it for inspection.
            raise


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('recipient', type=Path, help='Mask defining contig dictionary and unchanged non-primary sequences')
    parser.add_argument('donor', type=Path, help='Mask donating primary chromosome case annotations')
    parser.add_argument('output', type=Path, help='New hybrid FASTA (inputs must have current .fai indexes)')
    args = parser.parse_args()
    try:
        create_hybrid(args.recipient, args.donor, args.output)
    except (OSError, ValueError) as error:
        print(f'ERROR: {error}', file=sys.stderr)
        return 2
    return 0


if __name__ == '__main__':
    sys.exit(main())
