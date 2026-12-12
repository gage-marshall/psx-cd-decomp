#!/usr/bin/env python3
"""Decode every CXD2545 command the firmware sends, per routine.

Command meanings come from the CXD2545Q datasheet in docs/ (command tables
for $0X-$3X and $4X-$EX, and the CLV mode table).  Only the high nibble
selects a register; the low nibble is D19-D16.
"""
import sys, os, collections, bisect, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, hc05, emit

SEND = {0x4233: 'shift8', 0x4225: 'send8', 0x421D: 'send16', 0x420F: 'send24'}
REG = {0x0: 'FOCUS CONTROL', 0x1: 'TRACKING CONTROL', 0x2: 'TRACKING MODE',
       0x3: 'SELECT', 0x4: 'auto sequence', 0x5: 'blind/brake/overflow',
       0x6: 'sled kick/brake', 0x7: 'auto-seq jump count', 0x8: 'MODE setting',
       0x9: 'function spec', 0xA: 'audio control', 0xB: 'traverse counter',
       0xC: 'spindle coefficient', 0xD: 'CLV control', 0xE: 'CLV mode'}
SENS = {0x0: 'FZC', 0x1: 'AS', 0x2: 'TZC', 0x3: 'SSTP/AGOK', 0x4: 'XBUSY',
        0x5: 'FOK', 0xA: 'GFS', 0xB: 'COMP', 0xC: 'COUT', 0xE: 'OV64'}
CLV = {0x0: 'STOP', 0x8: 'KICK (forward)', 0xA: 'BRAKE (reverse)',
       0xE: 'CLVS (rough servo)', 0xC: 'CLVH', 0xF: 'CLVP (PLL servo)',
       0x6: 'CLVA (auto, normal play)'}


def decode(c):
    r, d = c >> 4, c & 0xF
    if r == 0:
        if d & 8:
            return 'focus servo ON, gain %s' % ('down' if d & 4 else 'normal')
        if not (d & 2):
            return 'focus servo OFF, 0V out'
        return 'focus search voltage %s' % ('up' if d & 1 else 'down/out')
    if r == 1:
        return 'anti-shock %s, brake %s, tracking gain %s, filter %d' % (
            'on' if d & 8 else 'off', 'on' if d & 4 else 'off',
            'up' if d & 2 else 'normal', 1 if d & 1 else 2)
    if r == 2:
        trk = ['tracking servo OFF', 'tracking servo ON',
               'forward track jump', 'reverse track jump'][(d >> 2) & 3]
        sld = ['sled servo OFF', 'sled servo ON',
               'forward sled move', 'reverse sled move'][d & 3]
        return '%s, %s' % (trk, sld)
    if r == 3:
        # only $30-$33 are the one-byte kick level; $34x/$38/$39/$3Fx are
        # longer commands addressing sub-registers (filters, AVRG, misc)
        if d < 4:
            return 'sled kick level +/-%d' % (d + 1)
        if d == 8:
            return 'AGT/AGF/AVRG measure'
        if d == 9:
            return 'AVRG register read'
        if d == 4:
            return 'filter / coefficient sub-register'
        return 'sub-register $3%X' % d
    if r == 0xE:
        return 'spindle %s' % CLV.get(d, '?')
    return REG.get(r, '?')


ap = argparse.ArgumentParser()
ap.add_argument('image')
ap.add_argument('--symbols')
a = ap.parse_args()
mem = rom.load(a.image)
code, tables, tbl_span, calls, branches, tabtgt, dataref = emit.analyse(mem, 0x1000, 0x4FFF)
ents = sorted({e for e in (set(calls) | set(tabtgt) | {0x1000}) if 0x1000 <= e <= 0x4FFF})
pcs = sorted(code)
idx = {p: i for i, p in enumerate(pcs)}
named = {}
if a.symbols:
    for line in open(a.symbols):
        line = line.split(';')[0].split('#')[0].strip()
        if line:
            w = line.split()
            named[int(w[0], 16)] = w[1]


def owner(pc):
    i = bisect.bisect_right(ents, pc) - 1
    return ents[i] if i >= 0 else None


byroutine = collections.defaultdict(list)
for pc in pcs:
    n, mn, o, t, b = code[pc]
    if mn not in ('JSR', 'BSR', 'JMP') or t not in SEND:
        continue
    i = idx[pc] - 1
    cmd = None
    while i >= 0 and idx[pc] - i < 8:
        q = pcs[i]
        if code[q][1] == 'LDA' and mem[q] == 0xA6:
            cmd = mem[q+1]
            break
        if code[q][1] in ('LDA', 'CLRA'):
            break
        i -= 1
    byroutine[owner(pc)].append((pc, SEND[t], cmd))

print('CXD2545 commands sent, by routine  (%d sites in %d routines)'
      % (sum(len(v) for v in byroutine.values()), len(byroutine)))
for e in sorted(byroutine):
    print()
    print('%s  ($%04X, %d callers)' % (named.get(e, 'sub_%04X' % e), e, calls.get(e, 0)))
    for pc, how, cmd in byroutine[e]:
        if cmd is None:
            print('    %04X  %-7s  <computed>' % (pc, how))
        else:
            print('    %04X  %-7s  $%02X  reg $%X %-22s  %s   [SENS->%s]'
                  % (pc, how, cmd, cmd >> 4, REG.get(cmd >> 4, '?'), decode(cmd),
                     SENS.get(cmd >> 4, '-')))
