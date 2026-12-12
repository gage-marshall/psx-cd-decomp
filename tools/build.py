#!/usr/bin/env python3
"""Assemble a source file with ASL and diff the result against a ROM image."""
import sys, os, subprocess, tempfile, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASL = os.path.join(ROOT, 'toolchain', 'asl', 'bin')

ap = argparse.ArgumentParser()
ap.add_argument('source')
ap.add_argument('--against', required=True, help='ROM image to compare with')
ap.add_argument('--from', dest='lo', type=lambda s: int(s, 16), required=True)
ap.add_argument('--to', dest='hi', type=lambda s: int(s, 16), required=True)
a = ap.parse_args()

d = tempfile.mkdtemp(prefix='psxcd-build-')
src = os.path.abspath(a.source)
inc = [os.path.dirname(src), os.path.join(ROOT, 'src')]  # per-image files win
r = subprocess.run([os.path.join(ASL, 'asl'), '-cpu', '68HC08', '-q',
                    '-i', os.pathsep.join(inc), '-o', os.path.join(d, 'o.p'), src],
                   capture_output=True, text=True)
if r.returncode:
    sys.stdout.write(r.stdout + r.stderr)
    sys.exit('assembly failed')
subprocess.run([os.path.join(ASL, 'p2bin'), os.path.join(d, 'o.p'), os.path.join(d, 'o.bin'),
                '-r', '$%04X-$%04X' % (a.lo, a.hi)], capture_output=True, check=True)
got = open(os.path.join(d, 'o.bin'), 'rb').read()
mem = rom.load(a.against)
want = bytes(mem[x] for x in range(a.lo, a.hi + 1))
if got == want:
    print('%s -> $%04X-$%04X (%d bytes): OK, byte identical to %s'
          % (os.path.basename(src), a.lo, a.hi, len(want), os.path.basename(a.against)))
    sys.exit(0)
diff = [i for i in range(min(len(got), len(want))) if got[i] != want[i]]
print('MISMATCH: %d of %d bytes differ' % (len(diff), len(want)))
for i in diff[:24]:
    print('   $%04X   rom %02X   built %02X' % (a.lo + i, want[i], got[i]))
sys.exit(1)
