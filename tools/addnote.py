#!/usr/bin/env python3
"""Append notes keyed by routine NAME instead of address.

Reads blocks from stdin:

    == name
    text...
    == other_name
    text...

Resolves each name through symbols.txt and appends @ADDR blocks to notes.txt.
Refuses an unknown name, and refuses one that already has a block.
"""
import sys, os, re, argparse

ap = argparse.ArgumentParser()
ap.add_argument('--symbols', required=True)
ap.add_argument('--notes', required=True)
a = ap.parse_args()

syms = {}
for line in open(a.symbols):
    line = line.split(';')[0].strip()
    if line:
        w = line.split()
        if len(w) >= 2:
            syms[w[1]] = int(w[0], 16)

have = set(re.findall(r'^@([0-9A-F]{4})', open(a.notes).read(), re.M))
blocks, name, buf = [], None, []
for line in sys.stdin.read().splitlines():
    if line.startswith('== '):
        if name:
            blocks.append((name, buf))
        name, buf = line[3:].strip(), []
    elif name:
        buf.append(line)
if name:
    blocks.append((name, buf))

out, bad = [], []
for n, body in blocks:
    if n not in syms:
        bad.append('unknown name: %s' % n); continue
    ad = '%04X' % syms[n]
    if ad in have:
        bad.append('%s ($%s) already has a block' % (n, ad)); continue
    have.add(ad)
    while body and not body[-1].strip():
        body.pop()
    out.append('\n@%s\n' % ad + '\n'.join(' ' + l if l.strip() else '' for l in body))
if bad:
    sys.exit('\n'.join(bad))
open(a.notes, 'a').write('\n'.join(out) + '\n')
print('added %d blocks' % len(out))
