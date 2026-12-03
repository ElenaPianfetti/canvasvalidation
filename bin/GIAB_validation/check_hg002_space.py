#!/usr/bin/env python3
"""Estimate remaining storage for HG002 downloads and downsampling."""

import argparse
import json
import math
import shutil
import subprocess
import sys
from pathlib import Path

GIB = 1024 ** 3
OUTPUT_RATIO = 110 / 163.1
RESERVE_RATIO = 36 / 274
S3_PREFIX = 'data/AshkenazimTrio/HG002_NA24385_son/NIST_Illumina_2x250bps/reads/'


def load_checkpoint(checkpoint, seed, fractions, available, names, force):
    if not checkpoint.is_dir():
        return None
    try:
        saved = json.loads((checkpoint / 'stats.json').read_text())
        previous = saved['metadata']
        if (previous['seed'] == seed and previous['fractions'] == fractions
                and all(previous['inputs'][mate] == value for mate, value in available.items())
                and all((checkpoint / name).stat().st_size == saved['sizes'][name] for name in names.values())
                and (not force or len(available) != 2)):
            return saved
    except (OSError, ValueError, KeyError, TypeError):
        pass
    return None


def remote_sizes(filenames):
    command = ['aws', 's3api', 'list-objects-v2', '--bucket', 'giab', '--prefix', S3_PREFIX, '--no-sign-request', '--output', 'json']
    response = subprocess.run(command, check=True, capture_output=True, text=True)
    sizes = {item['Key'][len(S3_PREFIX):]: item['Size'] for item in json.loads(response.stdout).get('Contents', [])}
    for filename in filenames:
        if sizes.get(filename, 0) <= 0:
            raise ValueError(f'Missing or empty S3 object: {filename}')
    return sizes


def filesystem(path):
    path = path.resolve()
    while not path.exists():
        path = path.parent
    if not path.is_dir():
        raise ValueError(f'Not a directory: {path}')
    return path.stat().st_dev, path


def check_requirements(requirements):
    groups = {}
    for label, destination, required in requirements:
        device, existing_directory = filesystem(destination)
        group = groups.setdefault(device, {'directory': existing_directory, 'items': []})
        group['items'].append((label, destination, required))

    insufficient = False
    print('Checking available disk space')
    for group in groups.values():
        print(f"\nFilesystem containing {group['directory']}")
        print(f'{"Dataset":<26} {"Remaining (GiB)":>16}')
        remaining = 0
        for label, destination, required in group['items']:
            print(f'{label:<26} {required / GIB:>16.2f}')
            print(f'  Destination: {destination}')
            remaining += required
        reserve = math.ceil(remaining * RESERVE_RATIO)
        required = remaining + reserve
        free = shutil.disk_usage(group['directory']).free
        print(f'{"Safety reserve":<26} {reserve / GIB:>16.2f}')
        print(f'{"Total required":<26} {required / GIB:>16.2f}')
        print(f'{"Available":<26} {free / GIB:>16.2f}')
        if free < required:
            print(f'{"Deficit":<26} {(required - free) / GIB:>16.2f}')
            insufficient = True
    if insufficient:
        raise ValueError('Insufficient disk space for HG002 preparation')


def check_space(fastqs, stage, force=False):
    from downsample_hg002 import CHUNKS, DEPTHS, GENOME_SIZE, LANES, SAMPLE_DIR, SEED, TOTAL_BASES

    inputs = {(lane, chunk, mate): fastqs / f'D1_S1_{lane}_R{mate}_{chunk:03d}.fastq.gz'
              for lane in LANES for chunk in CHUNKS for mate in (1, 2)}
    requirements = []
    sizes = {}
    if stage in ('all', 'download'):
        filenames = [path.name for path in inputs.values()] + ['md5_orig', '004to016corrected.md5sum']
        sizes = remote_sizes(filenames)
        remaining_download = 0
        for filename in filenames:
            path = fastqs / filename
            if path.exists() and not path.is_file():
                raise ValueError(f'Not a regular input file: {path}')
            if path.is_file() and path.stat().st_size:
                if path.stat().st_size != sizes[filename]:
                    raise ValueError(f'Existing file differs from S3 object size: {path}. Inspect or move it before rerunning.')
            else:
                remaining_download += sizes[filename]
        requirements.append(('Original FASTQs', fastqs, remaining_download))

    if stage in ('all', 'downsample'):
        fractions = {str(depth): depth * GENOME_SIZE / TOTAL_BASES for depth in DEPTHS}
        names = {(depth, mate): f'{depth}x_R{mate}.fastq.gz' for depth in DEPTHS for mate in (1, 2)}
        checkpoints = SAMPLE_DIR / 'downsampling_chunks'
        remaining_output = 0
        for lane_index, lane in enumerate(LANES):
            for chunk in CHUNKS:
                files = {mate: inputs[lane, chunk, mate] for mate in (1, 2)}
                available = {str(mate): [path.stat().st_size, path.stat().st_mtime_ns]
                             for mate, path in files.items() if path.is_file() and path.stat().st_size}
                seed = SEED + lane_index * len(CHUNKS) + chunk - 1
                checkpoint = checkpoints / f'{lane}_{chunk:03d}'
                # Missing originals will be downloaded in the combined workflow, invalidating their old metadata.
                if (stage != 'all' or len(available) == 2) and load_checkpoint(checkpoint, seed, fractions, available, names, force):
                    continue
                if stage == 'all':
                    input_bytes = sum(sizes[path.name] for path in files.values())
                elif len(available) == 2:
                    input_bytes = sum(value[0] for value in available.values())
                else:
                    continue
                # Existing outputs are retained until replacement succeeds; do not credit their occupied space.
                remaining_output += math.ceil(input_bytes * OUTPUT_RATIO)
        requirements.append(('Downsampled FASTQs', checkpoints, remaining_output))

    check_requirements(requirements)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--fastqs', type=Path, required=True)
    parser.add_argument('--stage', choices=('all', 'download', 'downsample'), default='all')
    parser.add_argument('--force', action='store_true', help='Budget for regenerating available downsampling chunks')
    args = parser.parse_args()
    check_space(args.fastqs, args.stage, args.force)


if __name__ == '__main__':
    try:
        main()
    except subprocess.CalledProcessError as exc:
        print(f'ERROR: Could not obtain S3 object sizes: {exc.stderr.strip()}', file=sys.stderr)
        sys.exit(2)
    except (OSError, ValueError) as exc:
        print(f'ERROR: {exc}', file=sys.stderr)
        sys.exit(2)
