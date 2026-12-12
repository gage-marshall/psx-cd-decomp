#!/usr/bin/env python3
"""Audit a ROM for genuinely unreachable regions, and test deadness claims.

Reachability closure from the hardware vectors plus every dispatch table the
sweeper found.  Then, for a named span, report EVERY way it could be touched:
control transfers in, extended data operands, and indexed operands whose base
sits close enough below the span for an 8-bit index to reach it.
"""
import sys, os, argparse, bisect
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, hc05, emit

ap = argparse.ArgumentParser()
ap.add_argument('image')
ap.add_argument('--symbols')
ap.add_argument('--span', action='append', default=[],
                help='LO-HI[:label], hex, to test for deadness')
ap.add_argument('--gaps', action='store_true', help='list every uncovered run')
a = ap.parse_args()

mem = rom.load(a.image)
code, tables, tbl_span, calls, branches, tabtgt, dataref = emit.analyse(mem, 0x1000, 0x4FFF)
syms = {}
if a.symbols:
    for line in open(a.symbols):
        line = line.split(';')[0].split('#')[0].strip()
        if line:
            w = line.split()
            if len(w) >= 2:
                syms[int(w[0], 16)] = w[1]
nm = lambda x: syms.get(x, 'sub_%04X' % x)
ents = sorted(e for e in (set(calls) | set(tabtgt) | {0x1000}) if 0x1000 <= e <= 0x4FFF)
own = lambda pc: ents[bisect.bisect_right(ents, pc) - 1] if ents and pc >= ents[0] else None

# every operand that names an address, by mode
xfer, extop, idxop = {}, {}, {}
for pc in sorted(code):
    n, mnem, o, tgt, bad = code[pc]
    op = mem[pc]
    if tgt is not None:
        xfer.setdefault(tgt, []).append((pc, mnem))
    if n >= 3 and (op >> 4) in (0xC, 0xD):
        v = (mem[pc+1] << 8) | mem[pc+2]
        (idxop if (op >> 4) == 0xD else extop).setdefault(v, []).append((pc, mnem))

def report(lo, hi, label):
    R = range(lo, hi + 1)
    print('=== %s  $%04X-$%04X  (%d bytes)' % (label, lo, hi, hi - lo + 1))
    inn = [(p, m, t) for t, v in xfer.items() if t in R for p, m in v]
    outside = [(p, m, t) for p, m, t in inn if p not in R]
    print('  control transfers in from outside : %s'
          % (', '.join('$%04X %s->$%04X (%s)' % (p, m, t, nm(own(p))) for p, m, t in outside) or 'none'))
    e = [(p, m, v) for v, lst in extop.items() if v in R for p, m in lst]
    print('  extended data operands            : %s'
          % (', '.join('$%04X %s $%04X' % x for x in e) or 'none'))
    i = [(p, m, v) for v, lst in idxop.items() if v in R for p, m in lst]
    print('  indexed operands with base inside : %s'
          % (', '.join('$%04X %s $%04X' % x for x in i) or 'none'))
    # an 8-bit index can carry a base up to 255 bytes below into the span
    near = [(p, m, v) for v, lst in idxop.items() if lo - 255 <= v < lo for p, m in lst]
    print('  indexed bases within 255 below    : %s'
          % (', '.join('$%04X %s $%04X (%s)' % (p, m, v, nm(own(p))) for p, m, v in near) or 'none'))
    cov = [x for x in R if x in code]
    print('  decoded by the reachability sweep : %s'
          % (', '.join('$%04X' % x for x in cov[:8]) + ('...' if len(cov) > 8 else '') if cov else 'none'))
    dead = not outside and not e and not i and not cov
    print('  --> %s' % ('UNREACHABLE' if dead else 'REACHABLE - claim is wrong'))
    print()

for sp in a.span:
    rng, _, label = sp.partition(':')
    lo, _, hi = rng.partition('-')
    report(int(lo, 16), int(hi, 16), label or rng)

if a.gaps:
    print('=== uncovered runs of 8+ bytes in $1000-$4FFF')
    spans = {s: e for s, e, n in [(s, e, n) for s, e, n in tables]}
    p = 0x1000
    while p <= 0x4FFF:
        if p in code:
            p += code[p][0]; continue
        q = p
        while q <= 0x4FFF and q not in code:
            q += 1
        if q - p >= 8:
            intbl = any(s <= p <= e for s, e in spans.items())
            allz = all(mem[x] == 0 for x in range(p, q))
            kind = 'table' if intbl else ('zero fill' if allz else 'DATA or CODE')
            print('  $%04X-$%04X  %5d bytes  %-12s %s'
                  % (p, q - 1, q - p, kind, syms.get(p, '')))
        p = q
