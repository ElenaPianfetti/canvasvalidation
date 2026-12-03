import gzip
import importlib.util
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / 'bin/GIAB_validation/compare_canvas_intermediates.py'
spec = importlib.util.spec_from_file_location('compare', SCRIPT)
compare = importlib.util.module_from_spec(spec)
spec.loader.exec_module(compare)


class PartitionTests(unittest.TestCase):
    def test_segments_and_gaps(self):
        bins = {'chr6': {(0, 2): (4, '178'), (2, 4): (8, '178'),
                         (4, 6): (0, '179'), (10, 12): (6, '179')},
                'chr19': {(0, 3): (9, '178')}}
        self.assertEqual(compare.reconstruct_segments(bins), {
            'chr6': {(0, 4): (6,), (4, 12): (3,)}, 'chr19': {(0, 3): (9,)}})

    def test_ids_are_local(self):
        a = {'chr1': {(0, 2): (4, '1'), (2, 4): (8, '1')}}
        b = {'chr1': {(0, 2): (4, '99'), (2, 4): (8, '99')}}
        self.assertEqual(compare.reconstruct_segments(a), compare.reconstruct_segments(b))

    def test_invalid_bins(self):
        for bins in ({(0, 3): (1, '1'), (2, 4): (2, '2')},
                     {(0, 1): (1, '1'), (1, 2): (2, '2'), (2, 3): (3, '1')}):
            with self.assertRaises(ValueError):
                compare.reconstruct_segments({'chr1': bins})

    def test_cli_ignores_missing_or_malformed_bedgraph(self):
        with tempfile.TemporaryDirectory() as tmp:
            roots = [Path(tmp) / name for name in ('a', 'b')]
            for root in roots:
                for _, rel, columns in compare.INTERVAL_FILES:
                    p = root / rel
                    p.parent.mkdir(parents=True, exist_ok=True)
                    with gzip.open(p, 'wt') as out:
                        for start, end, value, label in [(0, 2, 4, 1), (2, 4, 8, 1), (4, 6, 2, 2)]:
                            out.write(f'chr6\t{start}\t{end}\t{value}' + (f'\t{label}' if columns == 5 else '') + '\n')
                for _, rel, compressed in compare.OTHER_FILES:
                    p = root / rel
                    p.parent.mkdir(parents=True, exist_ok=True)
                    with (gzip.open if compressed else open)(p, 'wt') as out:
                        out.write('1\n')
            with gzip.open(roots[0] / 'TempCNV_HG002/partition.bedgraph.gz', 'wt') as out:
                out.write('chr6\t0\t6\t4\nchr6\t4\t6\t2\n')
            result = subprocess.run([sys.executable, str(SCRIPT), *map(str, roots)], capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn('Reconstructed intervals and median values identical: YES', result.stdout)
            with gzip.open(roots[1] / 'TempCNV_HG002/HG002.partitioned', 'wt') as out:
                out.write('chr6\t0\t2\t4\t1\nchr6\t2\t4\t8\t2\nchr6\t4\t6\t2\t2\n')
            result = subprocess.run([sys.executable, str(SCRIPT), *map(str, roots)], capture_output=True, text=True)
            self.assertEqual(result.returncode, 1, result.stderr)
            self.assertIn('Reconstructed intervals and median values identical: NO', result.stdout)


if __name__ == '__main__':
    unittest.main()
