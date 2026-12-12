#!/usr/bin/env python3
"""Derive the CXD1815Q sub-CPU register map from how the firmware drives it.

For every call to dec_read/dec_write, walk backwards through the instruction
stream to the most recent store to the address latch (PORTE), following
`inc PORTE` steps.  Reports which routines touch each register.
"""
import sys, os, collections, bisect, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, hc05, emit

DEC_READ, DEC_WRITE, DEC_STATUS = 0x3FC1, 0x3FCD, 0x3FF1

ap = argparse.ArgumentParser()
ap.add_argument('image')
a = ap.parse_args()

mem = rom.load(a.image)
code, tables, tbl_span, calls, branches, tabtgt, dataref = emit.analyse(mem, 0x1000, 0x4FFF)
ents = sorted({e for e in (set(calls) | set(tabtgt) | {0x1000}) if 0x1000 <= e <= 0x4FFF})
pcs = sorted(code)
idx = {pc: i for i, pc in enumerate(pcs)}


def owner(pc):
    i = bisect.bisect_right(ents, pc) - 1
    return ents[i] if i >= 0 else None


def latch_at(pc):
    """most recent value stored to PORTE before pc, or None if not static"""
    i = idx[pc] - 1
    steps = 0
    while i >= 0 and steps < 40:
        p = pcs[i]
        n, mn, o, t, b = code[p]
        op = mem[p]
        if mn == 'INC' and op == 0x3C and mem[p+1] == 0x04:
            base = latch_at(p)
            return None if base is None else (base + steps_inc(p)) & 0xFF
        if mn == 'STX' and op == 0xBF and mem[p+1] == 0x04:
            j = i - 1
            while j >= 0:
                q = pcs[j]
                if code[q][1] == 'LDX' and mem[q] == 0xAE:
                    return mem[q+1]
                if code[q][1] in ('LDX', 'TAX', 'INCX', 'DECX', 'CLRX'):
                    return None
                j -= 1
            return None
        if mn == 'STA' and op == 0xB7 and mem[p+1] == 0x04:
            return None
        i -= 1
        steps += 1
    return None


def steps_inc(pc):
    return 1


reg = collections.defaultdict(lambda: {'r': set(), 'w': set(), 'rn': 0, 'wn': 0})
unknown = {'r': 0, 'w': 0}
for pc in pcs:
    n, mn, o, t, b = code[pc]
    if mn not in ('JSR', 'BSR') or t not in (DEC_READ, DEC_WRITE):
        continue
    v = latch_at(pc)
    kind = 'r' if t == DEC_READ else 'w'
    if v is None:
        unknown[kind] += 1
        continue
    reg[v][kind].add(owner(pc))
    reg[v][kind + 'n'] += 1

print('CXD1815Q sub-CPU registers, as the firmware drives them')
print('(dec_read / dec_write call sites, address latch resolved by backward scan)')
print()
print('  reg    reads            writes')
for r in sorted(reg):
    d = reg[r]
    print('  $%02X   %3d from %2d   %4d from %2d' % (r, d['rn'], len(d['r']), d['wn'], len(d['w'])))
print()
print('  unresolved latch: %d reads, %d writes' % (unknown['r'], unknown['w']))
print('  dec_read_status: %d call sites (reads $01 and $11 directly)'
      % sum(1 for pc in pcs if code[pc][1] in ('JSR', 'BSR') and code[pc][3] == DEC_STATUS))
