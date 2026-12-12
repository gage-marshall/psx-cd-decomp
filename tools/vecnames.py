#!/usr/bin/env python3
"""Name the normal-mode interrupt handlers from their vector position.

$FFF0-$FFFF is eight vectors in a fixed order, so the slot a routine sits
in says what it is without any similarity judgement - the same reason
tools/cmdmap.py prefers the dispatch slot.  Worth doing separately because
the live tick handler is short, is reached only through its vector, and gets
rewritten between revisions, so the structural matcher regularly leaves it
unnamed.

Only the names the reference gives those slots are used, and a name already
placed in the target is left alone.
"""
import sys, os, argparse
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


ap = argparse.ArgumentParser()
ap.add_argument('--ref', default='sc430930')
ap.add_argument('--images', nargs='*')
ap.add_argument('--fix', action='store_true')
a = ap.parse_args()

refmem = rom.load('build/%s.bin' % a.ref)
refsyms = load('src/%s/symbols.txt' % a.ref)
want = {}
for i, ad in enumerate(range(0xFFF0, 0x10000, 2)):
    t = (refmem[ad] << 8) | refmem[ad+1]
    nm = refsyms.get(t)
    if nm:
        want[i] = nm

for img in (a.images or ORDER):
    if img == a.ref:
        continue
    mem = rom.load('build/%s.bin' % img)
    path = 'src/%s/symbols.txt' % img
    syms = load(path)
    taken = set(syms.values())
    add = {}
    for i, ad in enumerate(range(0xFFF0, 0x10000, 2)):
        t = (mem[ad] << 8) | mem[ad+1]
        nm = want.get(i)
        if nm is None or t in syms or t in add or nm in taken:
            continue
        add[t] = nm
        taken.add(nm)
    if not add:
        print('%-10s nothing to add' % img)
        continue
    if not a.fix:
        print('%-10s would add %s' % (img, ', '.join(
            '%s at $%04X' % (n, t) for t, n in sorted(add.items()))))
        continue
    with open(path, 'a') as f:
        f.write('\n# --- interrupt handlers, by vector slot (tools/vecnames.py) ---\n')
        for t, n in sorted(add.items()):
            f.write('%04X  %s\n' % (t, n))
    print('%-10s added %s' % (img, ', '.join(
        '%s at $%04X' % (n, t) for t, n in sorted(add.items()))))
