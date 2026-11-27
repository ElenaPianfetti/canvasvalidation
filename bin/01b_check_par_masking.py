#!/usr/bin/env python3
import hashlib, subprocess, sys
from pathlib import Path

root = Path(__file__).resolve().parents[1] / "references"


def sequence(path):
    return b''.join(subprocess.check_output(['samtools','faidx',str(path),'chrY']).splitlines()[1:]).upper()


a = sequence(root/'illumina_hg19/WholeGenomeFasta/genome.fa')
b = sequence(root/'igenomes_hg19/genome.fa')
masked = bytearray(b)

for name, start, end in [('PAR1',10001,2649520),('PAR2',59034050,59363566)]:
    print(name, start, end)
    for label, seq in [('Illumina',a),('iGenomes',b)]:
        region = seq[start-1:end]
        known = sum(region.count(bytes([base])) for base in b'ACGT')
        print(label, 'known:',known,'unknown:',len(region)-known)
    masked[start-1:end] = b'N'*(end-start+1)

for label, seq in [('Illumina',a),('iGenomes',b),('Masked',masked)]:
    print(label, 'MD5:',hashlib.md5(seq).hexdigest())

print('Exact match after PAR masking:',a == masked)
