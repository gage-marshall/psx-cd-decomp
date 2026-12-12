#!/usr/bin/env python3
"""Inventory every routine in the main ROM: extent, callers, callees, what it
touches.  Used to drive the naming/commenting pass and to measure progress."""
import sys, os, collections, bisect, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, hc05, emit

DEC_READ, DEC_WRITE, DEC_STATUS = 0x3FC1, 0x3FCD, 0x3FF1
SERVO = {0x4233: 'shift8', 0x4225: 'send8', 0x421D: 'send16', 0x420F: 'send24'}

ap = argparse.ArgumentParser()
ap.add_argument('image')
ap.add_argument('--symbols')
ap.add_argument('--notes')
ap.add_argument('--todo', action='store_true', help='only unnamed routines')
ap.add_argument('--detail', help='one routine, in hex')
a = ap.parse_args()

mem = rom.load(a.image)
code, tables, tbl_span, calls, branches, tabtgt, dataref = emit.analyse(mem, 0x1000, 0x4FFF)
ents = sorted({e for e in (set(calls) | set(tabtgt) | {0x1000}) if 0x1000 <= e <= 0x4FFF})
pcs = sorted(code)
idx = {p: i for i, p in enumerate(pcs)}

named, noted = {}, set()
if a.symbols:
    for line in open(a.symbols):
        line = line.split(';')[0].split('#')[0].strip()
        if line:
            w = line.split()
            named[int(w[0], 16)] = w[1]
if a.notes:
    for line in open(a.notes):
        t = line.strip()
        if t.startswith('@'):
            noted.add(int(t[1:].split()[0], 16))


def extent(e):
    """the instructions from e up to the next entry point - how the source
    file is laid out, since the original is one flat block"""
    i = ents.index(e)
    hi = ents[i + 1] if i + 1 < len(ents) else 0x5000
    return {p for p in pcs if e <= p < hi}


def latch(pc):
    i = idx[pc] - 1
    s = 0
    while i >= 0 and s < 40:
        p = pcs[i]
        mn = code[p][1]
        op = mem[p]
        if mn == 'INC' and op == 0x3C and mem[p+1] == 0x04:
            b = latch(p)
            return None if b is None else b + 1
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
        i -= 1
        s += 1
    return None


info = {}
for e in ents:
    body = sorted(extent(e))
    callees, io, ram, decr, decw, servo = set(), set(), set(), set(), set(), set()
    for pc in body:
        n, mn, o, t, b = code[pc]
        op = mem[pc]
        if mn in ('JSR', 'BSR') and t:
            callees.add(t)
            if t in (DEC_READ, DEC_STATUS):
                decr.add(latch(pc) if t == DEC_READ else 'status')
            if t == DEC_WRITE:
                decw.add(latch(pc))
            if t in SERVO:
                servo.add(SERVO[t])
        if op >> 4 in (0, 1, 3) or (op >> 4 == 0xB) or (op >> 4 == 0x6):
            v = mem[pc+1]
            (io if v < 0x40 else ram).add(v)
        if op >> 4 in (0xC, 0xD):
            v = (mem[pc+1] << 8) | mem[pc+2]
            if v < 0x0240:
                ram.add(v)
    info[e] = dict(n=len(body), bytes=sum(code[p][0] for p in body), callees=callees,
                   io=io, ram=ram, decr=decr, decw=decw, servo=servo,
                   lo=min(body) if body else e, hi=max(body) if body else e)

if a.detail:
    e = int(a.detail, 16)
    d = info[e]
    print('%s  ($%04X)  %d callers, %d instructions' %
          (named.get(e, 'sub_%04X' % e), e, calls.get(e, 0), d['n']))
    print('  callers:  %s' % ' '.join(sorted(
        '%s' % (named.get(o, 'sub_%04X' % o)) for o in ents
        if any(code[p][3] == e for p in extent(o) if code[p][1] in ('JSR', 'BSR')))))
    print('  callees:  %s' % ' '.join(named.get(c, 'sub_%04X' % c) for c in sorted(d['callees'])))
    print('  io:       %s' % ' '.join('$%02X' % x for x in sorted(d['io'])))
    print('  ram:      %s' % ' '.join(('$%02X' if x < 0x100 else '$%04X') % x for x in sorted(d['ram'])))
    if d['decr']: print('  dec read: %s' % ' '.join(str(x) for x in sorted(d['decr'], key=str)))
    if d['decw']: print('  dec writ: %s' % ' '.join(str(x) for x in sorted(d['decw'], key=str)))
    if d['servo']: print('  servo:    %s' % ' '.join(sorted(d['servo'])))
    print()
    for p in sorted(extent(e)):
        n, mn, o, t, b = code[p]
        tn = (' -> ' + named[t]) if t in named else ''
        print('  %04X: %-8s %-22s%s' % (p, mn, o, tn))
    sys.exit(0)

rows = [e for e in ents if not (a.todo and e in named)]
print('%d routines, %d named (%d%%), %d with notes'
      % (len(ents), sum(1 for e in ents if e in named),
         100 * sum(1 for e in ents if e in named) // len(ents),
         sum(1 for e in ents if e in noted)))
print()
print('  addr   ins  clr  name / what it touches')
for e in rows:
    d = info[e]
    tags = []
    if d['decr'] or d['decw']:
        tags.append('dec r:%s w:%s' % (','.join(str(x) if x == 'status' else '%02X' % x for x in sorted(d['decr'], key=str)) or '-',
                                       ','.join('%02X' % x if x is not None else '??' for x in sorted(d['decw'], key=lambda z: -1 if z is None else z)) or '-'))
    if d['servo']:
        tags.append('servo:' + ','.join(sorted(d['servo'])))
    if d['io']:
        tags.append('io:' + ','.join('%02X' % x for x in sorted(d['io'])))
    print('  %04X  %4d  %3d  %-22s %s' % (e, d['n'], calls.get(e, 0),
                                          named.get(e, ''), '  '.join(tags)[:70]))
