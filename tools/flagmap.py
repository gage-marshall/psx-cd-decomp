#!/usr/bin/env python3
"""For each bit of each flag byte, list who sets, clears and tests it."""
import sys, os, collections, bisect, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, hc05, emit

ap = argparse.ArgumentParser()
ap.add_argument('image')
ap.add_argument('--symbols')
ap.add_argument('bytes', nargs='*')
a = ap.parse_args()
mem = rom.load(a.image)
code, tables, tbl_span, calls, branches, tabtgt, dataref = emit.analyse(mem, 0x1000, 0x4FFF)
ents = sorted({e for e in (set(calls) | set(tabtgt) | {0x1000}) if 0x1000 <= e <= 0x4FFF})
named = {}
if a.symbols:
    for line in open(a.symbols):
        line = line.split(';')[0].split('#')[0].strip()
        if line:
            w = line.split()
            named[int(w[0], 16)] = w[1]
nm = lambda x: named.get(x, 'sub_%04X' % x)


def owner(pc):
    i = bisect.bisect_right(ents, pc) - 1
    return ents[i] if i >= 0 else None


want = [int(x, 16) for x in a.bytes] or list(range(0x40, 0x4D))
acc = collections.defaultdict(lambda: collections.defaultdict(set))
for pc in sorted(code):
    op = mem[pc]
    if op >> 4 not in (0, 1):
        continue
    addr = mem[pc+1]
    if addr not in want:
        continue
    bit = (op & 0xF) >> 1
    kind = ('test' if op >> 4 == 0 else ('set' if (op & 1) == 0 else 'clear'))
    acc[addr][(bit, kind)].add(owner(pc))
for addr in want:
    if addr not in acc:
        continue
    print('$%02X  %s' % (addr, named.get(addr, '')))
    for bit in range(8):
        parts = []
        for kind in ('set', 'clear', 'test'):
            who = acc[addr].get((bit, kind), set())
            if who:
                parts.append('%s=%d' % (kind, len(who)))
        if not parts:
            continue
        setters = sorted(nm(x) for x in acc[addr].get((bit, 'set'), set()))
        testers = sorted(nm(x) for x in acc[addr].get((bit, 'test'), set()))
        print('   bit %d  %-22s set by: %s' % (bit, ' '.join(parts), ', '.join(setters[:4]) or '-'))
        print('                                 tested by: %s' % (', '.join(testers[:4]) or '-'))
    print()
