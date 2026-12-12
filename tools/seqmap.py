#!/usr/bin/env python3
"""Name the start-up sequence handlers by their slot in the sequence tables.

The sequence is driven by two parallel tables indexed (seq_step - 1) * 3:
one of handlers to run while a step is in progress, one of handlers to run
when it finishes.  Most entries are reached only through those tables, so
they have no callers to reason from - but the slot is exact, the same
argument as tools/cmdmap.py.

The tables are found as the first two runs of three-byte jmp entries in the
image, which in every one of the fifteen images are 19 and 18 entries long,
in that order.  Pairing is by run position, and the run lengths are checked
against the reference before anything is named.
"""
import sys, os, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, match

ORDER = ['424666','424660','424684','sc430916','sc430920','sc430924','sc430925',
         'sc430929','sc430930','sc430934','sc430938','sc430939','sc430940',
         'sc430943','sc430944']


def runs(mem, minlen=8):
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
a = ap.parse_args()

refmem = rom.load('build/%s.bin' % a.ref)
refsyms = load('src/%s/symbols.txt' % a.ref)
refruns = runs(refmem)[:2]
shape = [n for _, n in refruns]
print('# %s: sequence tables at %s, %s entries'
      % (a.ref, ' '.join('$%04X' % b for b, _ in refruns), shape))

want = []           # [(run index, slot) -> name]
for ri, (base, n) in enumerate(refruns):
    for i in range(n):
        t = (refmem[base+3*i+1] << 8) | refmem[base+3*i+2]
        want.append(((ri, i), refsyms.get(t)))
want = dict(want)

lines, report = [], []
for img in (a.images or ORDER):
    if img == a.ref:
        continue
    mem, other, code = match.profile('build/%s.bin' % img)
    syms = load('src/%s/symbols.txt' % img)
    rr = runs(mem)[:2]
    if [n for _, n in rr] != shape:
        report.append('%-10s table shape %s, not %s - skipped'
                      % (img, [n for _, n in rr], shape))
        continue
    taken = set(syms.values())
    # The bases.  Run 0's table proper starts one entry in: the jmp before it
    # is an ordinary instruction that happens to decode as an entry, and the
    # indexed dispatch reads from the entry after it.
    for b, bn in ((rr[0][0] + 3, 'tbl_seq_done'), (rr[1][0], 'tbl_seq_run')):
        if b not in syms and bn not in taken:
            lines.append((None, bn, img, b, 0))
            taken.add(bn)
    named = already = clash = 0
    for ri, (base, n) in enumerate(rr):
        for i in range(n):
            t = (mem[base+3*i+1] << 8) | mem[base+3*i+2]
            nm = want.get((ri, i))
            if nm is None or t not in other:
                continue
            if t in syms:
                already += 1
                continue
            if nm in taken:
                clash += 1
                continue
            if other[t][2] < 4:
                continue
            lines.append((other[t][0], nm, img, t, other[t][2]))
            taken.add(nm)
            named += 1
    report.append('%-10s tables at %s: %2d newly named, %2d already, %2d clash'
                  % (img, ' '.join('$%04X' % b for b, _ in rr), named, already, clash))

for r in report:
    print('# ' + r)

if a.fix:
    by_img = {}
    for fp, nm, img, t, n in lines:
        by_img.setdefault(img, []).append((t, nm, n))
    for img, items in sorted(by_img.items()):
        seen = set()
        with open('src/%s/symbols.txt' % img, 'a') as f:
            f.write('\n# --- by sequence-table slot (tools/seqmap.py) ---\n')
            for t, nm, n in sorted(items):
                if t in seen:
                    continue
                seen.add(t)
                if n:
                    f.write('%04X  %-22s# %d instrs\n' % (t, nm, n))
                else:
                    f.write('%04X  %-22s# table base\n' % (t, nm))
        print('# %-10s %d names appended' % (img, len(seen)))
