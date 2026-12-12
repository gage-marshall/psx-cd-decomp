#!/usr/bin/env python3
"""Check a roms/ directory against roms.manifest.

The dumps are not in this repository. This tells you whether the ones you
have are the same fifteen files the source was reconstructed against, before
you spend time on a build that would fail for the wrong reason.

Reports each file as OK, WRONG (present but not the expected bytes) or
MISSING, and exits non-zero unless all fifteen are OK.
"""
import sys, os, zlib, hashlib, argparse

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

ap = argparse.ArgumentParser()
ap.add_argument('--roms', default=os.path.join(ROOT, 'roms'))
ap.add_argument('--manifest', default=os.path.join(ROOT, 'roms.manifest'))
a = ap.parse_args()

want = {}
for line in open(a.manifest):
    if line.startswith('#') or not line.strip():
        continue
    name, size, crc, md5, sha1 = line.split()
    want[name] = (int(size), crc.lower(), md5.lower(), sha1.lower())

ok = bad = missing = 0
for name in sorted(want):
    size, crc, md5, sha1 = want[name]
    path = os.path.join(a.roms, name)
    if not os.path.exists(path):
        print('  MISSING  %s' % name)
        missing += 1
        continue
    d = open(path, 'rb').read()
    got = (len(d), '%08x' % (zlib.crc32(d) & 0xffffffff),
           hashlib.md5(d).hexdigest(), hashlib.sha1(d).hexdigest())
    if got == (size, crc, md5, sha1):
        print('  OK       %s' % name)
        ok += 1
    else:
        print('  WRONG    %s  (%d bytes, crc %s; expected %d, %s)'
              % (name, got[0], got[1], size, crc))
        bad += 1

print('\n%d OK, %d wrong, %d missing, of %d' % (ok, bad, missing, len(want)))
if bad or missing:
    print('The dumps are the canonical MAME ones; see roms.manifest.')
    sys.exit(1)
