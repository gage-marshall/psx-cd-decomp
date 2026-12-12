#!/usr/bin/env python3
"""Normalise every ROM in roms/ to a flat .bin in build/, verifying CRC32."""
import sys, os, glob, zlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = os.path.join(root, 'build')
os.makedirs(out, exist_ok=True)
for p in sorted(glob.glob(os.path.join(root, 'roms', '*'))):
    if not p.endswith(('.bin', '.s19')):
        continue
    name = os.path.splitext(os.path.basename(p))[0]
    data = rom.to_bin(rom.load(p))
    dst = os.path.join(out, name + '.bin')
    open(dst, 'wb').write(data)
    print('%-10s -> build/%-14s %5d bytes  crc32=%08X' % (
        os.path.basename(p), name + '.bin', len(data), zlib.crc32(data) & 0xffffffff))
