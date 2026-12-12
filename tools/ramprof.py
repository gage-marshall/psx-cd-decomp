#!/usr/bin/env python3
"""Profile each RAM byte: who touches it, how, and with what bits/values."""
import sys, os, collections, bisect, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, hc05, emit

ap = argparse.ArgumentParser()
ap.add_argument('image')
ap.add_argument('--symbols')
ap.add_argument('--only-unnamed', action='store_true')
a = ap.parse_args()
mem = rom.load(a.image)
code, tables, tbl_span, calls, branches, tabtgt, dataref = emit.analyse(mem, 0x1000, 0x4FFF)
ents = sorted({e for e in (set(calls) | set(tabtgt) | {0x1000}) if 0x1000 <= e <= 0x4FFF})
named = {}
if a.symbols:
    for line in open(a.symbols):
        line = line.split(';')[0].strip()
        if line:
            w = line.split()
            named[int(w[0], 16)] = w[1]


def owner(pc):
    i = bisect.bisect_right(ents, pc) - 1
    return ents[i] if i >= 0 else None


prof = collections.defaultdict(lambda: dict(bits=collections.Counter(), rd=0, wr=0,
                                            rmw=0, imm=collections.Counter(),
                                            who=set(), bitops=0))
for pc in sorted(code):
    n, mn, o, t, b = code[pc]
    op = mem[pc]
    hi, lo = op >> 4, op & 0xF
    addr = None
    if hi in (0x0, 0x1, 0x3) or (hi == 0xB):
        addr = mem[pc+1]
    elif hi in (0xC, 0xD):
        v = (mem[pc+1] << 8) | mem[pc+2]
        if v < 0x0240:
            addr = v
    if addr is None or addr < 0x40:
        continue
    d = prof[addr]
    d['who'].add(owner(pc))
    if hi == 0x0:
        d['bits'][lo >> 1] += 1; d['bitops'] += 1; d['rd'] += 1
    elif hi == 0x1:
        d['bits'][lo >> 1] += 1; d['bitops'] += 1; d['wr'] += 1
    elif hi == 0x3:
        d['rmw'] += 1
    elif mn in ('STA', 'STX'):
        d['wr'] += 1
        # immediate just loaded?
        j = pc - 2
        if j in code and code[j][1] in ('LDA', 'LDX') and mem[j] in (0xA6, 0xAE):
            d['imm'][mem[j+1]] += 1
        elif mn == 'STA' and pc - 1 in code and code[pc-1][1] == 'CLRA':
            d['imm'][0] += 1
    else:
        d['rd'] += 1

for addr in sorted(prof):
    if a.only_unnamed and addr in named:
        continue
    d = prof[addr]
    tag = named.get(addr, '')
    bits = ','.join(str(k) for k in sorted(d['bits'])) if d['bits'] else '-'
    imm = ' '.join('$%02X' % v for v, _ in d['imm'].most_common(5))
    print('%-6s %-16s r%-3d w%-3d rmw%-2d  bits:%-16s %2d routines  imm: %s'
          % (('$%02X' if addr < 0x100 else '$%04X') % addr, tag,
             d['rd'], d['wr'], d['rmw'], bits, len(d['who']), imm))
