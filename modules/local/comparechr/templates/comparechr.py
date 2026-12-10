
#!/usr/bin/env python3

import hashlib
import json
import platform
import re
import subprocess
from pathlib import Path


def canonical_name(name):
    bare = name.removeprefix("chr")

    if bare in {str(i) for i in range(1, 23)} | {"X", "Y"}:
        return bare
    if bare in {"M", "MT"}:
        return "MT"

    return name


def resolve_contig(fai, contig):
    target = canonical_name(contig)
    matches = []

    with fai.open() as handle:
        for line in handle:
            name = line.rstrip("\\n").split("\\t")[0]

            if canonical_name(name) == target:
                matches.append(name)

    if not matches:
        raise ValueError(f"Contig {contig} not found in {fai}")

    if len(matches) > 1:
        raise ValueError(f"Ambiguous contig {contig} in {fai}: {matches}")

    return matches[0]


def sequence_metrics(fasta, contig):
    raw_md5 = hashlib.md5()
    normalized_md5 = hashlib.md5()

    length = 0
    known_bases = 0

    with subprocess.Popen(
        ["samtools", "faidx", str(fasta), contig],
        stdout=subprocess.PIPE,
    ) as process:

        for line in process.stdout:
            if line.startswith(b">"):
                continue

            sequence = line.rstrip(b"\\r\\n").upper()

            length += len(sequence)

            known_bases += sum(
                sequence.count(base)
                for base in (b"A", b"C", b"G", b"T")
            )

            raw_md5.update(sequence)

            normalized = re.sub(b"[^ACGT]", b"N", sequence)
            normalized_md5.update(normalized)

        returncode = process.wait()

        if returncode != 0:
            raise subprocess.CalledProcessError(
                returncode, process.args
            )

    if length == 0:
        raise ValueError(f"Empty sequence for {contig} in {fasta}")

    return {
        "length": length,
        "raw_md5": raw_md5.hexdigest(),
        "normalized_md5": normalized_md5.hexdigest(),
        "known_bases": known_bases,
    }


def compare_sequences(original, candidate):
    return {
        "original_length": original["length"],
        "candidate_length": candidate["length"],
        "original_raw_md5": original["raw_md5"],
        "candidate_raw_md5": candidate["raw_md5"],
        "raw_md5_match": (
            "Yes" if original["raw_md5"] == candidate["raw_md5"]
            else "No"
        ),
        "original_normalized_md5": original["normalized_md5"],
        "candidate_normalized_md5": candidate["normalized_md5"],
        "normalized_md5_match": (
            "Yes"
            if original["normalized_md5"] == candidate["normalized_md5"]
            else "No"
        ),
        "original_known_bases": original["known_bases"],
        "candidate_known_bases": candidate["known_bases"],
        "known_bases_difference": (
            candidate["known_bases"] - original["known_bases"]
        ),
    }


def main():
    contig = "${contig}"

    original_contig = resolve_contig(Path("${original_fai}"), contig)
    candidate_contig = resolve_contig(Path("${candidate_fai}"), contig)

    original = sequence_metrics(Path("${original_fasta}"), original_contig)
    candidate = sequence_metrics(Path("${candidate_fasta}"), candidate_contig)

    summary = compare_sequences(original, candidate)

    summary = {
        "contig": contig,
        "original_contig": original_contig,
        "candidate_contig": candidate_contig,
        **summary,
    }

    report = {
        "id": "comparechr",
        "section_name": "Contig sequence comparison",
        "description": (
            "Direct sequence comparison of contigs selected for "
            "investigation following sequence dictionary comparison."
        ),
        "plot_type": "table",
        "pconfig": {
            "id": "comparechr_table",
            "col1_header": "Comparison",
        },
        "data": {
            "${prefix}": summary,
        },
    }

    with open("${prefix}.chr_mqc.json", "w") as handle:
        json.dump(report, handle, indent=4)
        handle.write("\\n")

    samtools_version = subprocess.check_output(
        ["samtools", "--version-only"],
        text=True,
    ).strip().split("+")[0]

    with open("versions.yml", "w") as handle:
        handle.write(
            '"${task.process}":\\n'
            f'    python: {platform.python_version()}\\n'
            f'    samtools: {samtools_version}\\n'
        )


if __name__ == "__main__":
    main()
