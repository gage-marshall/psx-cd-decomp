#!/usr/bin/env python3
"""Name a routine by where it is called from inside an already-named caller.

If reference routine R calls A, B, C in that order and the target's R calls
three routines in the same order, the k-th callee in one is the k-th callee
in the other.  That is structure, not resemblance, so it identifies routines
a rewrite has made unrecognisable - the task_tick chain is the clearest
case, a fixed run of calls whose members were each rewritten.

Call counts differ between revisions - calls get added and dropped - so the
two sequences are aligned the way a diff aligns lines, using the callees
whose names already agree as the anchors.  An unnamed callee is named only
when the alignment pairs it with a named one, which means both sit in the
same run between two anchors that match.  A routine two callers disagree
about is dropped.  It still only proposes; the result wants reading.
"""
import sys, os, argparse, collections, difflib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, match

ORDER = ['424666','424660','424684','sc430916','sc430920','sc430924','sc430925',
         'sc430929','sc430930','sc430934','sc430938','sc430939','sc430940',
         'sc430943','sc430944']


def load(path):
    out = {}
    for line in open(path):
        t = line.split(';')[0].split('#')[0].strip()
        if t:
            w = t.split()
            if len(w) >= 2:
                out.setdefault(int(w[0], 16), w[1])
    return out


def callees(mem, code, rts, e):
    """The routines e calls, in address order, with repeats kept."""
    lo, hi = rts[e]
    out, p = [], lo
    while p <= hi:
        if p not in code:
            p += 1
            continue
        ln, mn, o, t, b = code[p]
        if mn in ('JSR', 'BSR', 'JMP') and t is not None and t in rts and t != e:
            out.append(t)
        p += ln
    return out


ap = argparse.ArgumentParser()
ap.add_argument('--ref', default='sc430930')
ap.add_argument('--images', nargs='*')
ap.add_argument('--emit', action='store_true')
a = ap.parse_args()

refmem, refother, refcode = match.profile('build/%s.bin' % a.ref)
refrts, _, _ = match.routines(refmem)
refsyms = load('src/%s/symbols.txt' % a.ref)

lines, report = [], []
for img in (a.images or ORDER):
    if img == a.ref:
        continue
    mem, other, code = match.profile('build/%s.bin' % img)
    rts, _, _ = match.routines(mem)
    syms = load('src/%s/symbols.txt' % img)
    byname = {}
    for ad, nm in syms.items():
        byname.setdefault(nm, ad)
    taken = set(syms.values())
    found, skipped = {}, 0
    for rad, nm in sorted(refsyms.items()):
        if rad not in refrts or nm not in byname:
            continue
        tad = byname[nm]
        if tad not in rts:
            continue
        rc = callees(refmem, refcode, refrts, rad)
        tc = callees(mem, code, rts, tad)
        if not rc or not tc:
            skipped += 1
            continue
        # Align on the callees whose names already match, then read the
        # pairings the alignment implies for the rest.
        rkey = [refsyms.get(x) or '?ref%04X' % x for x in rc]
        tkey = [syms.get(x) or '?tgt%04X' % x for x in tc]
        sm = difflib.SequenceMatcher(a=rkey, b=tkey, autojunk=False)
        pairs = []
        for tag, i1, i2, j1, j2 in sm.get_opcodes():
            if tag == 'equal':
                continue
            if tag == 'replace' and (i2 - i1) == (j2 - j1):
                # same-length run between two matching anchors
                pairs += list(zip(rc[i1:i2], tc[j1:j2]))
        if not pairs:
            skipped += 1
            continue
        for rt, tt in pairs:
            want = refsyms.get(rt)
            if want is None or tt in syms or want in taken:
                continue
            if tt not in other or other[tt][2] < 4:
                continue
            if tt in found and found[tt] != want:
                found[tt] = None            # two callers disagree: drop it
                continue
            found[tt] = want
    good = {t: n for t, n in found.items() if n}
    # one name to one routine only
    byn = collections.Counter(good.values())
    good = {t: n for t, n in good.items() if byn[n] == 1}
    for t, n in sorted(good.items()):
        lines.append((other[t][0], n, img, t, other[t][2]))
    report.append('%-10s %2d proposed (%d callers gave no usable alignment)'
                  % (img, len(good), skipped))

for r in report:
    print('# ' + r)

if a.emit:
    seen = {}
    for fp, nm, img, t, n in lines:
        if fp in seen:
            continue
        seen[fp] = nm
        print('%-14s %-22s # $%04X %3di, call position, from %s' % (fp, nm, t, n, img))
