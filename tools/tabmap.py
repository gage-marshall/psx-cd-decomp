#!/usr/bin/env python3
"""Name routines by their slot in any of the image's jump tables.

Generalises tools/cmdmap.py and tools/seqmap.py: find every run of
three-byte jmp entries, pair the reference's runs with the target's, and
carry each name across by slot.  A table entry is reached only through the
table, so it has no caller to reason from, and the slot is exact where a
structural match is a guess.

Runs are paired by aligning the two length sequences the way a diff aligns
lines, so an image that has a table the other lacks - the test families are
absent from the oldest two - does not shift everything after it.  Only runs
of equal length are paired, and the pairing is reported so it can be
checked.
"""
import sys, os, argparse, collections, difflib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, match

ORDER = ['424666','424660','424684','sc430916','sc430920','sc430924','sc430925',
         'sc430929','sc430930','sc430934','sc430938','sc430939','sc430940',
         'sc430943','sc430944']


def runs(mem, minlen=3):
    out, a = [], 0x1000
    while a < 0x5000:
        if mem[a] == 0xCC:
            n, p = 0, a
            while p + 2 < 0x5000 and mem[p] == 0xCC and \
                    0x1000 <= ((mem[p+1] << 8) | mem[p+2]) <= 0x4FFF:
                n += 1
                p += 3
            if n >= minlen:
                out.append((a, n))
            a = p if n else a + 1
        else:
            a += 1
    return out


def load(path):
    out = {}
    for line in open(path):
        t = line.split(';')[0].split('#')[0].strip()
        if t:
            w = t.split()
            if len(w) >= 2:
                out.setdefault(int(w[0], 16), w[1])
    return out


ap = argparse.ArgumentParser()
ap.add_argument('--ref', default='sc430930')
ap.add_argument('--images', nargs='*')
ap.add_argument('--fix', action='store_true',
                help='append the names found to each image symbols.txt.  Slot '
                     'names are keyed by address, never by fingerprint: two '
                     'routines can be structurally identical and differ only '
                     'in which slot holds them - Forward and Backward are, in '
                     'gen 1 - so a fingerprint cannot tell them apart where '
                     'the slot can.')
ap.add_argument('--check', action='store_true',
                help='report how often an already-placed name agrees with the '
                     'slot it lands in, which is the test of the pairing')
a = ap.parse_args()

refmem = rom.load('build/%s.bin' % a.ref)
refsyms = load('src/%s/symbols.txt' % a.ref)
refruns = runs(refmem)

lines, report = [], []
for img in (a.images or ORDER):
    if img == a.ref:
        continue
    mem, other, code = match.profile('build/%s.bin' % img)
    syms = load('src/%s/symbols.txt' % img)
    rr = runs(mem)
    sm = difflib.SequenceMatcher(a=[n for _, n in refruns],
                                 b=[n for _, n in rr], autojunk=False)
    pairs = []
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag == 'equal':
            pairs += list(zip(refruns[i1:i2], rr[j1:j2]))
        elif tag == 'replace' and (i2 - i1) == (j2 - j1):
            for (rb, rn), (tb, tn) in zip(refruns[i1:i2], rr[j1:j2]):
                if rn == tn:
                    pairs.append(((rb, rn), (tb, tn)))
    taken = set(syms.values())
    named = agree = dis = 0
    bad = []
    # Aligning by length can pair two runs that are not the same table - the
    # oldest images have four runs against the reference's eight, and there
    # the last 8-entry run is the auth table in one and a test table in the
    # other.  A pair whose already-placed names mostly disagree is exactly
    # that case, so score each pair first and name from it only if the names
    # that are already there back it up.
    scored = []
    for (rb, rn), (tb, tn) in pairs:
        ag = ds = 0
        for i in range(min(rn, tn)):
            rt = (refmem[rb+3*i+1] << 8) | refmem[rb+3*i+2]
            tt = (mem[tb+3*i+1] << 8) | mem[tb+3*i+2]
            nm = refsyms.get(rt)
            if nm is not None and tt in syms:
                if syms[tt] == nm:
                    ag += 1
                else:
                    ds += 1
        if ds > 1 and ds >= ag:
            bad.append('$%04X/$%04X rejected (%d agree, %d disagree)'
                       % (rb, tb, ag, ds))
            continue
        scored.append(((rb, rn), (tb, tn)))
    pairs = scored
    for (rb, rn), (tb, tn) in pairs:
        bn = refsyms.get(rb)
        if bn and tb not in syms and bn not in taken:
            lines.append((None, bn, img, tb, 0))
            taken.add(bn)
        for i in range(min(rn, tn)):
            rt = (refmem[rb+3*i+1] << 8) | refmem[rb+3*i+2]
            tt = (mem[tb+3*i+1] << 8) | mem[tb+3*i+2]
            nm = refsyms.get(rt)
            if nm is None:
                continue
            if tt in syms:
                if syms[tt] == nm:
                    agree += 1
                else:
                    dis += 1
                    if len(bad) < 3:
                        bad.append('$%04X[%d] %s vs %s' % (tb, i, syms[tt], nm))
                continue
            if nm in taken or tt not in other or other[tt][2] < 4:
                continue
            lines.append((other[tt][0], nm, img, tt, other[tt][2]))
            taken.add(nm)
            named += 1
    report.append('%-10s %2d run pairs: %2d newly named, %3d slots agree, '
                  '%2d disagree %s'
                  % (img, len(pairs), named, agree, dis, '; '.join(bad)))

for r in report:
    print('# ' + r)

if a.fix:
    by_img = {}
    for fp, nm, img, t, n in lines:
        by_img.setdefault(img, []).append((t, nm, n))
    for img, items in sorted(by_img.items()):
        seen = set()
        with open('src/%s/symbols.txt' % img, 'a') as f:
            f.write('\n# --- by jump-table slot (tools/tabmap.py) ---\n')
            for t, nm, n in sorted(items):
                if t in seen:
                    continue
                seen.add(t)
                if n:
                    f.write('%04X  %-22s# %d instrs\n' % (t, nm, n))
                else:
                    f.write('%04X  %-22s# table base\n' % (t, nm))
        print('# %-10s %d names appended' % (img, len(seen)))
