#!/usr/bin/env python3
"""Replace the body of existing note blocks, keyed by routine name.

Same input format as addnote.py:

    == name
    Title
    -----
    body...

but this REPLACES an existing block rather than adding one, so it refuses a
name that has no block yet.
"""
import sys, re, argparse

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

s = open(a.notes).read()
blocks, name, buf = [], None, []
for line in sys.stdin.read().splitlines():
    if line.startswith('== '):
        if name:
            blocks.append((name, buf))
        name, buf = line[3:].strip(), []
    elif name is not None:
        buf.append(line)
if name:
    blocks.append((name, buf))

bad, done = [], 0
for n, body in blocks:
    if n not in syms:
        bad.append('unknown name: %s' % n); continue
    ad = '%04X' % syms[n]
    m = re.search(r'(\n@%s\n)(.*?)(?=\n@[0-9A-F]{4}\n|\Z)' % ad, s, re.S)
    if not m:
        bad.append('%s ($%s) has no block to replace' % (n, ad)); continue
    while body and not body[-1].strip():
        body.pop()
    new = '\n'.join(' ' + l if l.strip() else '' for l in body)
    s = s[:m.start()] + m.group(1) + new + '\n' + s[m.end():]
    done += 1
if bad:
    sys.exit('\n'.join(bad))
open(a.notes, 'w').write(s)
print('replaced %d blocks' % done)
