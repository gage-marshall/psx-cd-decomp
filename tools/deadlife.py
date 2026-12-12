#!/usr/bin/env python3
"""For each block dead in the reference image, is it present and live,
present but unreachable, or absent, in every other image?

Blocks are matched on the strict fingerprint from match.py: opcodes,
immediates and RAM operands kept, ROM operands blinded.  Presence is tested
by disassembling at every offset, not just at reachable entries, so a block
that nothing calls is still found.
"""
import sys, os, glob, argparse, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, hc05, match

ap = argparse.ArgumentParser()
ap.add_argument('--ref', default='build/sc430930.bin')
ap.add_argument('--dead', default='src/sc430930/deadcode.txt')
ap.add_argument('--min', type=int, default=6, help='skip blocks below this many instructions')
a = ap.parse_args()

refmem = rom.load(a.ref)
spans = []
for line in open(a.dead):
    line = line.split('#')[0].strip()
    if line:
        rng, _, name = line.partition(' ')
        lo, hi = [int(x, 16) for x in rng.split('-')]
        spans.append((lo, hi, name.strip()))

def linear(mem, lo, hi):
    """Fingerprint a straight run of instructions, lo to hi inclusive.

    Deliberately linear, not reachability-driven: a block with an internal
    jump forward has instructions the sweeper never decodes from the entry,
    and leaving those out makes a fingerprint that cannot match any linear
    scan - which is what it has to be compared against.
    """
    import hashlib
    out, p = [], lo
    while p <= hi:
        ln, mn, o, t, bad = hc05.decode(mem, p)
        if bad:
            return None, 0
        op = mem[p]
        if ln == 1:
            out.append(mn)
        elif ln == 2 and op >> 4 == 0xA:
            out.append('%s#%02X' % (mn, mem[p+1]))
        elif ln == 2 and op >> 4 in (0xB, 0x3, 0x6, 0x7):
            out.append('%s d%02X' % (mn, mem[p+1]))
        elif ln == 3:
            v = (mem[p+1] << 8) | mem[p+2]
            out.append('%s @' % mn if v >= 0x1000 else '%s %04X' % (mn, v))
        elif t is not None:
            out.append('%s @' % mn)
        else:
            out.append('%s x' % mn)
        p += ln
    return hashlib.sha1('|'.join(out).encode()).hexdigest()[:12], len(out)

want = {}
for lo, hi, name in spans:
    s, n = linear(refmem, lo, hi)
    want[name] = (s, n, lo, hi)


def scan(path):
    """Fingerprint a linear disassembly from every offset; return fp -> addr."""
    mem = rom.load(path)
    rts, code, _ = match.routines(mem)
    # a block counts as live if a reachable entry starts it: fingerprint the
    # same number of instructions linearly from each entry
    live = set()
    for e in rts:
        for lo, hi, name in spans:
            s0, n0, blo, bhi = want[name]
            if n0 < a.min:
                continue
            s, n = linear(mem, e, min(e + (bhi - blo), 0x4FFF))
            if s == s0:
                live.add(s0)
    # presence: disassemble from each offset far enough to cover the block
    present = {}
    for lo, hi, name in spans:
        s0, n0, _, _ = want[name]
        if n0 < a.min:
            continue
        hit = None
        width = hi - lo
        for start in range(0x1000, 0x5000 - width):
            s, n = linear(mem, start, start + width)
            if s == s0:
                hit = start
                break
        present[name] = hit
    return live, present


imgs = [i for i in sorted(glob.glob('build/*.bin')) if os.path.basename(i)[:-4] not in a.ref]
order = ['424666', '424660', '424684', 'sc430916', 'sc430920', 'sc430924',
         'sc430925', 'sc430929', 'sc430934', 'sc430938', 'sc430939',
         'sc430940', 'sc430943', 'sc430944']
imgs = [('build/%s.bin' % n) for n in order if os.path.exists('build/%s.bin' % n)]

res = {}
for img in imgs:
    res[os.path.basename(img)[:-4]] = scan(img)

big = [(lo, hi, nm) for lo, hi, nm in spans if want[nm][1] >= a.min]
print('L = present and reachable   . = present but dead   - = absent')
print()
hdr = ''.join('%-4s' % n[-3:] for n in [os.path.basename(i)[:-4] for i in imgs])
print('%-20s %4s  %s' % ('', 'inst', hdr))
for lo, hi, nm in big:
    s0, n0, _, _ = want[nm]
    row = ''
    for img in imgs:
        live, present = res[os.path.basename(img)[:-4]]
        if s0 in live:
            row += '%-4s' % 'L'
        elif present.get(nm) is not None:
            row += '%-4s' % '.'
        else:
            row += '%-4s' % '-'
    print('%-20s %4d  %s' % (nm, n0, row))
