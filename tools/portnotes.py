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

A routine the reference does not have gets no commentary this way, so a
second file holds blocks keyed by name instead of address (--shared): one
block serves every image carrying that routine, the same arrangement
src/shared_names.txt uses for the names themselves.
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
ap.add_argument('--image', help='target .bin: validates re-keyed trailing '
                               'comments land on a real instruction')
ap.add_argument('--from-dead', help="the reference's deadcode.txt, so its "
                                    'dead-block commentary can be re-keyed '
                                    'by name like everything else')
ap.add_argument('--dead', help="the target's deadcode.txt: its block names "
                               'are added to the name table, so a shared '
                               'note can be keyed to a dead block too')
ap.add_argument('--shared', default='src/shared_notes.txt',
                help='blocks keyed by @name rather than @address, for routines '
                     'the reference does not have')
a = ap.parse_args()

code = None
if a.image:
    import rom, hc05, match
    _m, _o, code = match.profile(a.image)

src, dst = load(a.from_symbols), load(a.to_symbols)
# Dead blocks are listed in deadcode.txt rather than symbols.txt, so without
# this they have names that no note can be attached to.
def merge_dead(table, path):
    if not path or not os.path.exists(path):
        return
    for raw in open(path):
        raw = raw.split('#')[0].strip()
        if raw:
            rng, _, nm = raw.partition(' ')
            if nm.strip() and '-' in rng:
                table.setdefault(int(rng.split('-')[0], 16), nm.strip())


merge_dead(dst, a.dead)
merge_dead(src, a.from_dead)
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

# Blocks keyed by name, for routines the reference has no note for.
shared, scur = {}, None
if a.shared and os.path.exists(a.shared):
    for raw in open(a.shared):
        line = raw.rstrip('\n')
        t = line.strip()
        if t.startswith('#'):
            continue
        if t.startswith('@'):
            scur = t[1:].split()[0]
            shared[scur] = []
            continue
        if scur is not None:
            shared[scur].append(line)
smoved = 0
for nm, body in sorted(shared.items()):
    ad = dstname.get(nm)
    if ad is None or ad in [dstname.get(src.get(x)) for x in order]:
        continue
    while body and not body[-1].strip():
        body.pop()
    if not body:
        continue
    out.append('@%04X' % ad)
    out.extend(body)
    out.append('')
    smoved += 1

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
    tgt = dstname[nm] + (ad - srcents[i])
    # An offset only carries across when the two routines really are the
    # same shape.  If the result is not an instruction boundary in the
    # target, the comment would attach to the wrong thing - or to nothing -
    # so drop it rather than place it badly.
    if code is not None and tgt not in code:
        tdropped += 1
        continue
    tout.append('=%04X %s' % (tgt, txt))
    tmoved += 1

print('# annotations re-keyed from %s by tools/portnotes.py'
      % os.path.basename(a.from_symbols))
print('# %d block comments moved, %d dropped (no routine of that name here).'
      % (moved, dropped))
print('# %d trailing comments moved by offset, %d dropped.' % (tmoved, tdropped))
print()
print('\n'.join(out))
print('\n'.join(tout))
sys.stderr.write('blocks %d moved / %d dropped / %d from shared; '
                 'trailing %d moved / %d dropped\n'
                 % (moved, dropped, smoved, tmoved, tdropped))
