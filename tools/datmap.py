#!/usr/bin/env python3
"""Name a data label by matching its contents against the reference's.

The emitter's data labels are placed by finding an instruction that refers to
them, which gets the address right but says nothing about what the bytes are.
Most names cross over from the reference by name already; the stragglers are
labels whose referring instruction changed shape, and for those the contents
are the handle - a table of masks, a seek-time curve, a chip's part number
and a build date all look like themselves in any revision.

The signature is the first SIG bytes.  A signature that occurs more than once
on either side is dropped rather than guessed at, so a run of zeroes or a
common constant never carries a name.

The target is scanned for each signature directly, not read out of its
main.asm: main.asm is itself generated from the names, so consulting it would
make this pass depend on the previous one's output and the names would
oscillate between runs.
"""
import sys, os, argparse, collections, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, match

ORDER = ['424666','424660','424684','sc430916','sc430920','sc430924','sc430925',
         'sc430929','sc430930','sc430934','sc430938','sc430939','sc430940',
         'sc430943','sc430944']
SIG = 8


def load(path):
    out = {}
    for line in open(path):
        t = line.split(';')[0].split('#')[0].strip()
        if t:
            w = t.split()
            if len(w) >= 2:
                out.setdefault(int(w[0], 16), w[1])
    return out


def sig(mem, ad):
    b = []
    for i in range(SIG):
        if ad + i not in mem:
            return None
        b.append(mem[ad+i])
    return bytes(b)


ap = argparse.ArgumentParser()
ap.add_argument('--ref', default='sc430930')
ap.add_argument('--images', nargs='*')
ap.add_argument('--fix', action='store_true')
a = ap.parse_args()

refmem = rom.load('build/%s.bin' % a.ref)
refsyms = load('src/%s/symbols.txt' % a.ref)
# Data labels only.  A routine's opening bytes can match uniquely too, but
# routines are identified by the slot, caller and fingerprint passes, which
# reason about what the code does; carrying a routine name on eight bytes of
# content would put it wherever those bytes happen to recur.
# "Not a routine entry" is not enough on its own: a block reached only
# through a jump table, or one that is dead and swept only because
# deadcode.txt names it, is code without being an entry.  Anything the
# disassembler decodes at that address is code.
_rm, refother, refcode = match.profile('build/%s.bin' % a.ref)
refmain = {ad: nm for ad, nm in refsyms.items()
           if 0x1000 <= ad <= 0x4FFF and ad not in refother and ad not in refcode}

# reference signatures, dropping any that is not unique
counts = collections.Counter()
bysig = {}
for ad, nm in refmain.items():
    s = sig(refmem, ad)
    if s is None:
        continue
    counts[s] += 1
    bysig[s] = nm
bysig = {s: nm for s, nm in bysig.items() if counts[s] == 1}

for img in (a.images or ORDER):
    if img == a.ref:
        continue
    mem = rom.load('build/%s.bin' % img)
    path = 'src/%s/symbols.txt' % img
    syms = load(path)
    taken = set(syms.values())
    # Where does each reference signature occur in this image?  Once is
    # usable; more than once is ambiguous and dropped.
    where = collections.defaultdict(list)
    for ad in range(0x1000, 0x5000 - SIG):
        s = sig(mem, ad)
        if s is not None and s in bysig:
            where[s].append(ad)
    add = {}
    for s, places in where.items():
        if len(places) != 1:
            continue
        ad = places[0]
        nm = bysig[s]
        if nm in taken or ad in syms:
            continue
        add[ad] = nm
        taken.add(nm)
    if not add:
        print('%-10s nothing matched' % img)
        continue
    if not a.fix:
        print('%-10s %s' % (img, ', '.join('%s at $%04X' % (n, d)
                                           for d, n in sorted(add.items()))))
        continue
    with open(path, 'a') as f:
        f.write('\n# --- data labels matched on contents (tools/datmap.py) ---\n')
        for d, n in sorted(add.items()):
            f.write('%04X  %s\n' % (d, n))
    print('%-10s %d names appended' % (img, len(add)))
