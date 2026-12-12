#!/usr/bin/env python3
"""Re-key a notes.txt from one image's addresses to another's, via names.

notes.txt is keyed by address, so it cannot be shared between images
directly.  But with a symbols file for each, every address resolves to a
name and most names exist in both, so the commentary moves across even
though the addresses do not.

Trailing (=ADDR) notes are re-keyed by their offset from the start of the
routine they sit in, which only holds when the two routines have the same
instruction stream - so one that cannot be placed is dropped and counted
rather than guessed at.
"""
import sys, os, argparse, bisect
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))


def load(path):
    out = {}
    for line in open(path):
        line = line.split(';')[0].split('#')[0].strip()
        if line:
            w = line.split()
            if len(w) >= 2:
                out[int(w[0], 16)] = w[1]
    return out


ap = argparse.ArgumentParser()
ap.add_argument('--from-symbols', required=True)
ap.add_argument('--to-symbols', required=True)
ap.add_argument('--notes', required=True)
a = ap.parse_args()

src, dst = load(a.from_symbols), load(a.to_symbols)
srcname = {v: k for k, v in src.items()}
dstname = {v: k for k, v in dst.items()}
srcents, dstents = sorted(src), sorted(dst)

blocks, trail, order = {}, {}, []
cur = None
for raw in open(a.notes):
    line = raw.rstrip('\n')
    t = line.strip()
    if t.startswith('#'):
        continue
    if t.startswith('@'):
        cur = int(t[1:].split()[0], 16)
        blocks[cur] = []
        order.append(cur)
        continue
    if t.startswith('='):
        w = t[1:].split(None, 1)
        trail[int(w[0], 16)] = w[1] if len(w) > 1 else ''
        continue
    if cur is not None:
        blocks[cur].append(line)

moved = dropped = 0
out = []
for ad in order:
    nm = src.get(ad)
    if nm is None or nm not in dstname:
        dropped += 1
        continue
    out.append('@%04X' % dstname[nm])
    body = blocks[ad]
    while body and not body[-1].strip():
        body.pop()
    out.extend(body)
    out.append('')
    moved += 1

tmoved = tdropped = 0
tout = []
for ad, txt in sorted(trail.items()):
    i = bisect.bisect_right(srcents, ad) - 1
    if i < 0:
        tdropped += 1
        continue
    nm = src[srcents[i]]
    if nm not in dstname:
        tdropped += 1
        continue
    tout.append('=%04X %s' % (dstname[nm] + (ad - srcents[i]), txt))
    tmoved += 1

print('# annotations re-keyed from %s by tools/portnotes.py'
      % os.path.basename(a.from_symbols))
print('# %d block comments moved, %d dropped (no routine of that name here).'
      % (moved, dropped))
print('# %d trailing comments moved by offset, %d dropped.' % (tmoved, tdropped))
print()
print('\n'.join(out))
print('\n'.join(tout))
sys.stderr.write('blocks %d moved / %d dropped; trailing %d moved / %d dropped\n'
                 % (moved, dropped, tmoved, tdropped))
