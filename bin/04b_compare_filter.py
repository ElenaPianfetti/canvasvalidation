import argparse
import sys
from collections import Counter, defaultdict
from pathlib import Path


def normalize_contig_name(name):
    return name[3:] if name.startswith('chr') else name


def merge(intervals):
    result = []
    for start, end in sorted(intervals):
        if result and start <= result[-1][1]:
            result[-1] = (result[-1][0], max(end, result[-1][1]))
        else:
            result.append((start, end))
    return result


def main():
    parser = argparse.ArgumentParser(description='Compare UCSC assembly gaps against a Canvas BED filter')
    parser.add_argument('gap', type=Path, help='Uncompressed UCSC gap or centromere annotation table')
    parser.add_argument('filter', type=Path, help='Canvas exclusion BED')
    parser.add_argument('--category', action='append', help='Gap category (repeatable; default: all)')
    parser.add_argument("--format", choices=["gap", "centromeres"], default="gap", help="UCSC annotation table format (default: gap)")
    args = parser.parse_args()
    for path in (args.gap, args.filter):
        if not path.is_file() or not path.stat().st_size:
            parser.error(f"Missing or empty input file: {path}")
    primary = {str(i) for i in range(1, 23)} | {'X', 'Y'}
    filter_intervals = defaultdict(list)
    with open(args.filter) as handle:
        for line in handle:
            if not line.strip() or line.startswith(('#', 'track ', 'browser ')):
                continue
            fields = line.split()
            if len(fields) < 3:
                parser.error(f"Invalid BED interval: {line.strip()}")
            chromosome, start, end = fields[:3]
            start, end = int(start), int(end)
            if not 0 <= start < end:
                parser.error(f'Invalid BED interval: {line.strip()}')
            filter_intervals[normalize_contig_name(chromosome)].append((start, end))
    if not filter_intervals:
        parser.error(f"No BED intervals found in {args.filter}")
    merged_intervals = {chromosome: merge(intervals) for chromosome, intervals in filter_intervals.items()}
    counts = defaultdict(Counter)
    statuses = ('EXACT', 'COVERED', 'PARTIAL', 'NOT_COVERED')
    print(f'Gap table: {args.gap}\nFilter: {args.filter}')
    print('Primary nuclear chromosomes only; names normalized; BED half-open coordinates')
    print(f'{"Chromosome":<10}  {"Start":>12}  {"End":>12}  {"Category":<16}  {"Status":<12}  {"Covered bases":>15}  {"Overlapping filter intervals"}')
    with open(args.gap) as handle:
        for line in handle:
            if not line.strip() or line.startswith('#'):
                continue
            fields = line.split()
            if len(fields) < (8 if args.format == "gap" else 4):
                parser.error(f"Invalid annotation row: {line.strip()}")
            chromosome, start, end = normalize_contig_name(fields[1]), int(fields[2]), int(fields[3])
            category = fields[7] if args.format == "gap" else "centromere"
            if chromosome not in primary or (args.category and category not in args.category):
                continue
            if not 0 <= start < end:
                parser.error(f'Invalid gap interval: {line.strip()}')
            hits = [(filter_start, filter_end) for filter_start, filter_end in filter_intervals[chromosome]
                    if filter_start < end and filter_end > start]
            covered = sum(max(0, min(end, filter_end) - max(start, filter_start))
                          for filter_start, filter_end in merged_intervals.get(chromosome, []))
            if (start, end) in hits:
                status = 'EXACT'
            elif covered == end - start:
                status = 'COVERED'
            elif covered:
                status = 'PARTIAL'
            else:
                status = 'NOT_COVERED'
            counts[category][status] += 1
            overlapping = ', '.join(f'{filter_start}-{filter_end}' for filter_start, filter_end in hits) or '-'
            print(f'{chromosome:<10}  {start:>12}  {end:>12}  {category:<16}  {status:<12}  {covered:>15}  {overlapping}')
    if not counts:
        parser.error('No matching gap annotations')
    print('\n=== SUMMARY ===')

    print(f"{'Category':<16}{'Total':>8}{''.join(f'{status:>14}' for status in statuses)}")
    total = Counter()

    for category, counter in sorted(counts.items()):
        total.update(counter)

        print(f"{category:<16}{sum(counter.values()):>8}{''.join(f'{counter[status]:>14}' for status in statuses)}")

    print(f"{'TOTAL':<16}{sum(total.values()):>8}{''.join(f'{total[status]:>14}' for status in statuses)}")


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(2)
