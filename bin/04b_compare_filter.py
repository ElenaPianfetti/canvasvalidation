#!/usr/bin/env python3
import argparse
from collections import Counter, defaultdict


def canonical(name):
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
    parser.add_argument('gap', help='Uncompressed UCSC gap.txt')
    parser.add_argument('filter', help='Canvas exclusion BED')
    parser.add_argument('--category', action='append', help='Gap category (repeatable; default: all)')
    parser.add_argument("--format", choices=["gap", "centromeres"], default="gap", help="UCSC annotation table format (default: gap)")
    args = parser.parse_args()
    primary = {str(i) for i in range(1, 23)} | {'X', 'Y'}
    raw = defaultdict(list)
    with open(args.filter) as handle:
        for line in handle:
            if not line.strip() or line.startswith(('#', 'track ', 'browser ')):
                continue
            chrom, start, end = line.split()[:3]
            start, end = int(start), int(end)
            if not 0 <= start < end:
                parser.error(f'Invalid BED interval: {line.strip()}')
            raw[canonical(chrom)].append((start, end))
    merged = {chrom: merge(intervals) for chrom, intervals in raw.items()}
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
            chrom, start, end = canonical(fields[1]), int(fields[2]), int(fields[3])
            category = fields[7] if args.format == "gap" else "centromere"
            if chrom not in primary or (args.category and category not in args.category):
                continue
            if not 0 <= start < end:
                parser.error(f'Invalid gap interval: {line.strip()}')
            hits = [(a, b) for a, b in raw[chrom] if a < end and b > start]
            covered = sum(max(0, min(end, b) - max(start, a)) for a, b in merged.get(chrom, []))
            if (start, end) in hits:
                status = 'EXACT'
            elif covered == end - start:
                status = 'COVERED'
            elif covered:
                status = 'PARTIAL'
            else:
                status = 'NOT_COVERED'
            counts[category][status] += 1
            overlapping = ', '.join(f'{a}-{b}' for a, b in hits) or '-'
            print(f'{chrom:<10}  {start:>12}  {end:>12}  {category:<16}  {status:<12}  {covered:>15}  {overlapping}')
    if not counts:
        parser.error('No matching gap annotations')
    print('\n=== SUMMARY ===')

    print(f'{"Category":<16}{"Total":>8}' + ''.join(f'{s:>14}' for s in statuses))
    total = Counter()

    for category, counter in sorted(counts.items()):
        total.update(counter)

        print(f'{category:<16}{sum(counter.values()):>8}' + ''.join(f'{counter[s]:>14}' for s in statuses))

    print(f'{"TOTAL":<16}{sum(total.values()):>8}' + ''.join(f'{total[s]:>14}' for s in statuses))


if __name__ == '__main__':
    main()
