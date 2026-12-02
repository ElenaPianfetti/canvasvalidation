import argparse
import gzip
import json
import os
import random
import shutil
import sys
from contextlib import ExitStack
from pathlib import Path


ROOT_DIR = Path(__file__).resolve().parents[2]
SAMPLE_DIR = ROOT_DIR / "GIAB/samples/HG002"
GENOME_SIZE = 3_100_000_000
TOTAL_BASES = 219_763_641_914
TOTAL_PAIRS = 441_957_241
SEED = 2026
LANES = ("L001", "L002")
CHUNKS = range(1, 18)
DEPTHS = (10, 30)


def read_record(handle):
    header = handle.readline()
    if not header:
        return None
    sequence, separator, quality = (handle.readline() for _ in range(3))
    if not header.startswith(b"@") or not separator.startswith(b"+") or not sequence or not quality:
        raise ValueError("Invalid or truncated FASTQ record")
    if len(sequence.rstrip(b"\r\n")) != len(quality.rstrip(b"\r\n")):
        raise ValueError(f"Sequence and quality lengths differ: {header.rstrip()!r}")
    return header, sequence, separator, quality


def read_id(header):
    name = header.split()[0]
    return name[:-2] if name.endswith((b"/1", b"/2")) else name


def sync_directory(path):
    directory_fd = os.open(path, os.O_RDONLY | os.O_DIRECTORY)
    try:
        os.fsync(directory_fd)
    finally:
        os.close(directory_fd)


def sample_chunk(lane, chunk, seed, inputs, checkpoint, fractions, force):
    files = {mate: inputs[lane, chunk, mate] for mate in (1, 2)}
    available = {str(mate): [path.stat().st_size, path.stat().st_mtime_ns]
                 for mate, path in files.items() if path.is_file() and path.stat().st_size}
    metadata = {"seed": seed, "fractions": fractions, "inputs": available}
    names = {(depth, mate): f"{depth}x_R{mate}.fastq.gz" for depth in DEPTHS for mate in (1, 2)}
    if checkpoint.is_dir():
        try:
            saved = json.loads((checkpoint / "stats.json").read_text())
            previous = saved["metadata"]
            if (previous["seed"] == seed and previous["fractions"] == fractions
                    and all(previous["inputs"][mate] == value for mate, value in available.items())
                    and all((checkpoint / name).stat().st_size == saved["sizes"][name] for name in names.values())
                    and (not force or len(available) != 2)):
                print(f"Reusing {lane} chunk {chunk:03d}", flush=True)
                return saved
        except (OSError, ValueError, KeyError, TypeError):
            pass

    if len(available) != 2:
        print(f"Skipping {lane} chunk {chunk:03d}: missing or empty input FASTQ", file=sys.stderr, flush=True)
        return None

    stage = checkpoint.with_name(checkpoint.name + ".part")
    if stage.exists():
        shutil.rmtree(stage)
    stage.mkdir()
    print(f"Sampling {lane} chunk {chunk:03d} (seed {seed})", flush=True)
    random_generator = random.Random(seed)
    counts = {str(depth): [0, 0, 0] for depth in DEPTHS}
    total_pairs = total_bases = 0
    with ExitStack() as stack:
        writers = {key: stack.enter_context(gzip.open(stage / name, "wb", compresslevel=1)) for key, name in names.items()}
        first_mate_handle, second_mate_handle = (stack.enter_context(gzip.open(files[mate], "rb")) for mate in (1, 2))
        while True:
            first_record, second_record = read_record(first_mate_handle), read_record(second_mate_handle)
            if first_record is None and second_record is None:
                break
            if first_record is None or second_record is None or read_id(first_record[0]) != read_id(second_record[0]):
                raise ValueError(f"Unsynchronised read pairs in {lane} chunk {chunk:03d}")
            first_mate_bases = len(first_record[1].rstrip(b"\r\n"))
            second_mate_bases = len(second_record[1].rstrip(b"\r\n"))
            total_pairs += 1
            total_bases += first_mate_bases + second_mate_bases
            random_value = random_generator.random()
            for depth in DEPTHS:
                if random_value < fractions[str(depth)]:
                    writers[depth, 1].write(b"".join(first_record))
                    writers[depth, 2].write(b"".join(second_record))
                    counts[str(depth)][0] += 1
                    counts[str(depth)][1] += first_mate_bases
                    counts[str(depth)][2] += second_mate_bases
    saved = {"metadata": metadata, "counts": counts, "total_pairs": total_pairs, "total_bases": total_bases,
             "sizes": {name: (stage / name).stat().st_size for name in names.values()}}
    (stage / "stats.json").write_text(json.dumps(saved) + "\n")
    for path in stage.iterdir():
        with path.open("rb") as handle:
            os.fsync(handle.fileno())
    sync_directory(stage)
    if checkpoint.exists():
        shutil.rmtree(checkpoint)
    stage.rename(checkpoint)
    sync_directory(checkpoint.parent)
    print(f"Completed {lane} chunk {chunk:03d}: {total_pairs} input pairs", flush=True)
    return saved


def main():
    parser = argparse.ArgumentParser(description="Generate nested 10x and 30x HG002 paired FASTQ chunks (no merging)")
    parser.add_argument("--fastqs", type=Path, required=True, help="Directory containing original HG002 FASTQ pairs")
    parser.add_argument("--force", action="store_true", help="Regenerate chunks whose two input FASTQs are available")
    args = parser.parse_args()
    if not args.fastqs.is_dir():
        parser.error(f"FASTQ directory does not exist: {args.fastqs}")
    inputs = {(lane, chunk, mate): args.fastqs / f"D1_S1_{lane}_R{mate}_{chunk:03d}.fastq.gz"
              for lane in LANES for chunk in CHUNKS for mate in (1, 2)}
    fractions = {str(depth): depth * GENOME_SIZE / TOTAL_BASES for depth in DEPTHS}
    checkpoints = SAMPLE_DIR / "downsampling_chunks"
    checkpoints.mkdir(parents=True, exist_ok=True)
    counts = {(depth, lane): [0, 0, 0] for depth in DEPTHS for lane in LANES}
    total_pairs = total_bases = completed = 0
    for lane_index, lane in enumerate(LANES):
        for chunk in CHUNKS:
            seed = SEED + lane_index * len(CHUNKS) + chunk - 1
            saved = sample_chunk(lane, chunk, seed, inputs, checkpoints / f"{lane}_{chunk:03d}", fractions, args.force)
            if saved is None:
                continue
            completed += 1
            total_pairs += saved["total_pairs"]
            total_bases += saved["total_bases"]
            for depth in DEPTHS:
                for count_index, count in enumerate(saved["counts"][str(depth)]):
                    counts[depth, lane][count_index] += count
    expected = len(LANES) * len(CHUNKS)
    if completed != expected:
        print(f"Completed chunks: {completed}/{expected}. Final statistics will be written when all chunks are complete.")
        return 0
    if (total_pairs, total_bases) != (TOTAL_PAIRS, TOTAL_BASES):
        raise ValueError(f"Unexpected input totals: {total_pairs} pairs, {total_bases} bases")

    report = SAMPLE_DIR / "downsampling_stats.tsv"
    stage = report.with_suffix(".tsv.part")
    with stage.open("w") as handle:
        handle.write("target_depth\tlane\tsampling_fraction\tread_pairs\tR1_bases\tR2_bases\traw_coverage\n")
        for depth in DEPTHS:
            for lane in (*LANES, "ALL"):
                pairs, first_mate_bases, second_mate_bases = (counts[depth, lane] if lane != "ALL" else
                                        [sum(counts[depth, other_lane][count_index] for other_lane in LANES) for count_index in range(3)])
                coverage = (first_mate_bases + second_mate_bases) / GENOME_SIZE
                handle.write(f"{depth}\t{lane}\t{fractions[str(depth)]:.12f}\t{pairs}\t{first_mate_bases}\t{second_mate_bases}\t{coverage:.6f}\n")
                if lane == "ALL":
                    print(f"{depth}x: {pairs} read pairs, estimated raw coverage {coverage:.4f}x")
        handle.flush()
        os.fsync(handle.fileno())
    stage.replace(report)
    sync_directory(SAMPLE_DIR)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, EOFError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(2)
