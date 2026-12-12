#!/usr/bin/env python3
"""Print a target routine beside the reference routine suggested for it.

Reading both openings together is usually enough to accept or reject a
suggestion: the same job done by rewritten code still tends to start by
testing the same flag or latching the same register.
"""
import sys, os, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, hc05, match

ap = argparse.ArgumentParser()
ap.add_argument('image')
ap.add_argument('addr')
ap.add_argument('refname')
ap.add_argument('--ref', default='sc430930')
ap.add_argument('--lines', type=int, default=14)
a = ap.parse_args()


def load(path):
    out = {}
    for line in open(path):
        line = line.split(';')[0].split('#')[0].strip()
        if line:
            w = line.split()
            if len(w) >= 2:
                out[int(w[0], 16)] = w[1]
    return out


def body(img, ad, n):
    mem, other, code = match.profile('build/%s.bin' % img)
    rts, _, _ = match.routines(mem)
    lo, hi = rts.get(ad, (ad, ad + 60))
    syms = load('src/%s/symbols.txt' % img)
    out, p = [], lo
    while p <= hi and p in code and len(out) < n:
        ln, mn, o, t, b = code[p]
        if t is not None and t in syms:
            o = syms[t]
        out.append('%-7s %s' % (mn.lower(), o))
        p += ln
    return out


tad = int(a.addr, 16)
refsyms = load('src/%s/symbols.txt' % a.ref)
rad = {v: k for k, v in refsyms.items()}.get(a.refname)
if rad is None:
    sys.exit('no %s in %s' % (a.refname, a.ref))
L = body(a.image, tad, a.lines)
R = body(a.ref, rad, a.lines)
print('%-34s | %s' % ('%s $%04X' % (a.image, tad), '%s %s $%04X' % (a.ref, a.refname, rad)))
print('%-34s-+-%s' % ('-' * 34, '-' * 34))
for i in range(max(len(L), len(R))):
    print('%-34s | %s' % (L[i] if i < len(L) else '', R[i] if i < len(R) else ''))
