#!/usr/bin/env python3
"""Disassemble a PSX CD controller ROM: recursive descent from the vectors."""
import sys, os, argparse, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, hc05

ap = argparse.ArgumentParser()
ap.add_argument('image')
ap.add_argument('--from', dest='lo', type=lambda s: int(s, 16), default=None)
ap.add_argument('--to', dest='hi', type=lambda s: int(s, 16), default=None)
ap.add_argument('--funcs', action='store_true', help='list discovered subroutines')
a = ap.parse_args()

mem = rom.load(a.image)
vec = rom.vectors(mem)
code = hc05.sweep(mem, [t for t in vec.values() if t in mem])

# subroutine entries = JSR/BSR targets
calls = collections.Counter()
for pc, (n, mn, o, t, bad) in code.items():
    if mn in ('JSR', 'BSR') and t is not None:
        calls[t] += 1
entries = sorted(calls)

if a.funcs:
    print('%d subroutine entries' % len(entries))
    for e in entries:
        print('  $%04X  callers=%d' % (e, calls[e]))
    sys.exit()

lo = a.lo if a.lo is not None else 0x1000
hi = a.hi if a.hi is not None else 0x4FFF
for pc in sorted(code):
    if not (lo <= pc <= hi):
        continue
    n, mn, o, t, bad = code[pc]
    lbl = ''
    if pc in calls:
        lbl = '\nsub_%04X:            ; %d caller(s)\n' % (pc, calls[pc])
    print('%s%04X: %-9s %-8s %s' % (lbl, pc, ' '.join('%02X' % mem[pc + i] for i in range(n)), mn, o))
