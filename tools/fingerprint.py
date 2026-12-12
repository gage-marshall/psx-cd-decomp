#!/usr/bin/env python3
"""List unnamed routines by fingerprint, for naming in src/shared_names.txt.

One line per distinct routine, not per instance: a routine that eleven
images share is named once.  --show dumps a representative disassembly.
"""
import sys, os, argparse, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, hc05, match

ORDER = ['424666','424660','424684','sc430916','sc430920','sc430924','sc430925',
         'sc430929','sc430930','sc430934','sc430938','sc430939','sc430940',
         'sc430943','sc430944']

ap = argparse.ArgumentParser()
ap.add_argument('--show', help='fingerprint to disassemble')
ap.add_argument('--min', type=int, default=0)
ap.add_argument('--images', nargs='*', help='restrict to these')
ap.add_argument('--limit', type=int, default=40)
a = ap.parse_args()

imgs = a.images or ORDER
groups = collections.defaultdict(list)
cache = {}
for n in imgs:
    mem, other, code = match.profile('build/%s.bin' % n)
    cache[n] = (mem, other, code)
    syms = {}
    for line in open('src/%s/symbols.txt' % n):
        line = line.split(';')[0].split('#')[0].strip()
        if line:
            w = line.split()
            if len(w) >= 2:
                syms[int(w[0], 16)] = w[1]
    for e, (s, l, nn) in other.items():
        if e not in syms:
            groups[l].append((n, e, nn, s))

if a.show:
    for l, v in groups.items():
        if l.startswith(a.show) or any(x[3].startswith(a.show) for x in v):
            n, e, nn, s = v[0]
            mem, other, code = cache[n]
            rts, _, _ = match.routines(mem)
            lo, hi = rts[e]
            print('# %s  $%04X  %d instrs, in %s'
                  % (l, e, nn, ' '.join(x[0] for x in v)))
            p = lo
            while p <= hi and p in code:
                ln, mn, o, t, b = code[p]
                print('  %04X: %-8s %s' % (p, mn, o))
                p += ln
            break
    sys.exit()

rows = sorted(groups.items(), key=lambda kv: -max(x[2] for x in kv[1]))
print('# %d distinct unnamed routines in %d images' % (len(rows), len(imgs)))
print('# %-12s %5s %4s  %s' % ('fingerprint', 'instr', 'x', 'images'))
for l, v in rows[:a.limit]:
    if max(x[2] for x in v) < a.min:
        continue
    print('%-14s %5d %4d  %s' % (l, max(x[2] for x in v), len(v),
          ' '.join(sorted({x[0] for x in v}))))
