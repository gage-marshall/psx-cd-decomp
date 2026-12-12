#!/usr/bin/env python3
"""Suggest a reference name for each unnamed routine, by behaviour.

Most routines the fingerprint matcher misses are not new code: they are
routines the reference also has, rewritten enough that the instruction
stream no longer matches.  What survives a rewrite is *what the routine
touches* - the RAM bytes, the I/O registers, the routines it calls, the
immediates it uses - so that is what this scores.

Score is a weighted Jaccard over four sets, plus a size term.  It proposes;
it does not decide.  Every suggestion needs reading before it is accepted,
and the score is there to say how hard to look.
"""
import sys, os, argparse, collections, bisect
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, hc05, match


def features(mem, code, rts, e):
    lo, hi = rts[e]
    ram, io, calls, imm, mnem = set(), set(), set(), set(), collections.Counter()
    n = 0
    p = lo
    while p <= hi:
        if p not in code:
            p += 1
            continue
        ln, mn, o, t, b = code[p]
        op = mem[p]
        n += 1
        mnem[mn] += 1
        if ln == 2 and op >> 4 == 0xA:
            imm.add(mem[p+1])
        elif ln == 2 and op >> 4 in (0xB, 0x3, 0x6, 0x7):
            (io if mem[p+1] < 0x40 else ram).add(mem[p+1])
        elif ln == 3 and (op >> 4) in (0xC, 0xD):
            v = (mem[p+1] << 8) | mem[p+2]
            if v < 0x1000:
                ram.add(v)
        elif ln == 3 and op in (0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07,
                                0x08, 0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x0E, 0x0F):
            (io if mem[p+1] < 0x40 else ram).add(mem[p+1])
        if t is not None and mn in ('JSR', 'BSR'):
            calls.add(t)
        p += ln
    return dict(ram=ram, io=io, calls=calls, imm=imm, n=n, mnem=mnem)


def jac(a, b):
    return len(a & b) / len(a | b) if (a or b) else 0.0


def load_syms(path):
    out = {}
    for line in open(path):
        line = line.split(';')[0].split('#')[0].strip()
        if line:
            w = line.split()
            if len(w) >= 2:
                out[int(w[0], 16)] = w[1]
    return out


ap = argparse.ArgumentParser()
ap.add_argument('image')
ap.add_argument('--ref', default='sc430930')
ap.add_argument('--min-score', type=float, default=0.0)
ap.add_argument('--limit', type=int, default=200)
ap.add_argument('--accept', type=float,
                help='emit shared_names.txt lines for suggestions at or above '
                     'this score, instead of the table')
a = ap.parse_args()

refmem, ref, refcode = match.profile('build/%s.bin' % a.ref)
refrts, _, _ = match.routines(refmem)
refsyms = load_syms('src/%s/symbols.txt' % a.ref)
reffeat = {e: features(refmem, refcode, refrts, e) for e in refrts}
# name -> callee names, resolved
refname = {e: refsyms.get(e, 'sub_%04X' % e) for e in refrts}
for e, f in reffeat.items():
    f['callnames'] = {refname.get(c, '?') for c in f['calls']}

mem, other, code = match.profile('build/%s.bin' % a.image)
rts, _, _ = match.routines(mem)
syms = load_syms('src/%s/symbols.txt' % a.image)
feat = {e: features(mem, code, rts, e) for e in rts}
for e, f in feat.items():
    f['callnames'] = {syms.get(c, 'sub_%04X' % c) for c in f['calls']}

taken = set(syms.values())
rows = []
for e in sorted(rts):
    if e in syms:
        continue
    f = feat[e]
    best = []
    for re_, rf in reffeat.items():
        nm = refsyms.get(re_)
        if nm is None:
            continue
        s = (0.40 * jac(f['ram'], rf['ram']) +
             0.20 * jac(f['io'], rf['io']) +
             0.25 * jac(f['callnames'], rf['callnames']) +
             0.10 * jac(set(f['imm']), set(rf['imm'])) +
             0.05 * (1 - abs(f['n'] - rf['n']) / max(f['n'], rf['n'], 1)))
        best.append((s, nm, rf['n']))
    best.sort(reverse=True)
    if best and best[0][0] >= a.min_score:
        rows.append((e, f['n'], best[:3]))

if a.accept is not None:
    print('# %s: suggestions from %s scoring >= %.2f' % (a.image, a.ref, a.accept))
    for e, n, best in rows:
        s0, nm, rn = best[0]
        if s0 < a.accept:
            continue
        sfp, lfp, _ = other[e]
        where = ' '.join(sorted({a.image}))
        print('%-14s %-22s # $%04X %3d instrs, %.2f vs %s (%d) in %s'
              % (sfp, nm, e, n, s0, nm, rn, where))
    sys.exit()

print('# %s: %d unnamed routines, ranked suggestions from %s'
      % (a.image, len(rows), a.ref))
print('# %-6s %5s  %-24s %-24s %s' % ('addr', 'instr', 'best', 'second', 'third'))
for e, n, best in rows[:a.limit]:
    cells = ['%-24s' % ('%s %.2f' % (nm, s)) for s, nm, rn in best]
    print('%04X    %5d  %s' % (e, n, ' '.join(cells)))
