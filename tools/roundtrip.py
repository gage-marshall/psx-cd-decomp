#!/usr/bin/env python3
"""Emit ASL source for a ROM range, reassemble it, and compare to the ROM.

Proves the toolchain can reproduce the original bytes. ASL has no 68HC05
setting with a 16-bit address space (it caps 6805/68HC05 at $1FFF), so we
assemble as 68HC08, whose base-set encodings are identical. The disassembler
is strictly 68HC05, so a clean round-trip also proves no HC08-only
instruction crept in.
"""
import sys, os, subprocess, tempfile, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, hc05

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASL = os.path.join(ROOT, 'toolchain', 'asl', 'bin')

# ASL spells the bit ops `bset n,addr` / `brclr n,addr,dest`
def operand(mem, pc, n, mn, o):
    if mn[-1].isdigit() and (mn.startswith('BSET') or mn.startswith('BCLR')):
        return mn[:-1].lower(), '%s,$%02X' % (mn[-1], mem[pc + 1])
    if mn[-1].isdigit() and (mn.startswith('BRSET') or mn.startswith('BRCLR')):
        d = (mem[pc + 2] ^ 0x80) - 0x80
        return mn[:-1].lower(), '%s,$%02X,$%04X' % (mn[-1], mem[pc + 1], (pc + 3 + d) & 0xFFFF)
    return mn.lower(), o.replace('LSL', 'lsl')


def emit(mem, lo, hi, code):
    out = ['\tcpu\t68HC08', '\tpadding\toff', '\torg\t$%04X' % lo]
    a = lo
    while a <= hi:
        if a in code:
            n, mn, o, t, bad = code[a]
            if a + n - 1 > hi:
                break
            m, ops = operand(mem, a, n, mn, o)
            out.append('\t%s\t%s' % (m, ops) if ops else '\t%s' % m)
            a += n
        else:
            run = []
            while a <= hi and a not in code:
                run.append(mem[a]); a += 1
            for i in range(0, len(run), 8):
                out.append('\tdb\t' + ','.join('$%02X' % b for b in run[i:i + 8]))
    return '\n'.join(out) + '\n'


ap = argparse.ArgumentParser()
ap.add_argument('image')
ap.add_argument('--from', dest='lo', type=lambda s: int(s, 16), default=0x1000)
ap.add_argument('--to', dest='hi', type=lambda s: int(s, 16), default=0x4FFF)
a = ap.parse_args()

mem = rom.load(a.image)
code, tabs, covered = hc05.sweep_all(mem, [t for t in rom.vectors(mem).values() if t in mem])
src = emit(mem, a.lo, a.hi, code)

d = tempfile.mkdtemp(prefix='psxcd-rt-')
asm = os.path.join(d, 'r.asm')
open(asm, 'w').write(src)
r = subprocess.run([ASL + '/asl', '-cpu', '68HC08', '-q', asm], capture_output=True, text=True, cwd=d)
if r.returncode:
    print(r.stdout[-2000:], r.stderr[-2000:]); sys.exit(1)
subprocess.run([ASL + '/p2bin', 'r.p', 'r.bin', '-r', '$%04X-$%04X' % (a.lo, a.hi)],
               capture_output=True, cwd=d, check=True)
got = open(os.path.join(d, 'r.bin'), 'rb').read()
want = bytes(mem[x] for x in range(a.lo, a.hi + 1))
diff = [i for i in range(min(len(got), len(want))) if got[i] != want[i]]
print('range $%04X-$%04X: %d source lines, %d bytes out (want %d)' % (
    a.lo, a.hi, len(src.splitlines()), len(got), len(want)))
if len(got) == len(want) and not diff:
    print('ROUND TRIP OK - byte identical')
else:
    print('MISMATCH: %d differing bytes; first at $%04X' % (len(diff), a.lo + diff[0]) if diff
          else 'MISMATCH: length %d vs %d' % (len(got), len(want)))
    for i in diff[:10]:
        print('   $%04X  rom %02X  asl %02X' % (a.lo + i, want[i], got[i]))
