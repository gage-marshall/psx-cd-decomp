#!/usr/bin/env python3
"""Record a verified name in src/shared_names.txt, keyed by fingerprint.

Takes image and address because that is how you find a routine while
reading; stores the fingerprint because that is what makes the name land in
every image carrying the same code.  Refuses a fingerprint that already has
a different name, and reports which images will pick each one up.
"""
import sys, os, argparse, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, match

TABLE = 'src/shared_names.txt'
ORDER = ['424666','424660','424684','sc430916','sc430920','sc430924','sc430925',
         'sc430929','sc430930','sc430934','sc430938','sc430939','sc430940',
         'sc430943','sc430944']

ap = argparse.ArgumentParser()
ap.add_argument('pairs', nargs='+', metavar='IMAGE:ADDR:NAME')
ap.add_argument('--note', default='', help='comment to append to each line')
a = ap.parse_args()

have = {}
for line in open(TABLE):
    t = line.split('#')[0].strip()
    if t:
        w = t.split()
        have[w[0]] = w[1]

cache = {}
added = []
for pair in a.pairs:
    img, ad, nm = pair.split(':')
    ad = int(ad, 16)
    if img not in cache:
        cache[img] = match.profile('build/%s.bin' % img)
    mem, other, code = cache[img]
    if ad not in other:
        sys.exit('%s: $%04X is not a routine entry' % (img, ad))
    n_instr = other[ad][2]
    # A fingerprint over one or two instructions says almost nothing - a
    # lone `jmp` matches every other lone `jmp` in the tree - so the name
    # would land on unrelated routines in other images.  Those belong in the
    # image's own extra.txt, which is keyed by address.
    if n_instr < 4:
        sys.exit('%s:$%04X is only %d instruction(s): too short to fingerprint, '
                 'put it in src/%s/extra.txt instead' % (img, ad, n_instr, img))
    fp = other[ad][0]
    if fp in have and have[fp] != nm:
        sys.exit('%s already names that code %s, not %s' % (TABLE, have[fp], nm))
    if fp in have:
        print('already present: %s %s' % (fp, nm))
        continue
    where = []
    for other_img in ORDER:
        if other_img not in cache:
            cache[other_img] = match.profile('build/%s.bin' % other_img)
        if any(s == fp for s, l, n in cache[other_img][1].values()):
            where.append(other_img)
    # If an image already has that name on a different routine, one of the
    # two is wrong, and this is the moment to find out which.
    for w in where:
        existing = {}
        for line in open('src/%s/symbols.txt' % w):
            t = line.split(';')[0].split('#')[0].strip()
            if t:
                q = t.split()
                if len(q) >= 2:
                    existing[q[1]] = int(q[0], 16)
        if nm in existing:
            at = existing[nm]
            if not any(s == fp and e == at
                       for e, (s, l, n) in cache[w][1].items()):
                sys.exit('%s already has %s at $%04X - %s:$%04X is something '
                         'else' % (w, nm, at, img, ad))
    added.append((fp, nm, where, img, ad, other[ad][2]))
    have[fp] = nm

if added:
    with open(TABLE, 'a') as f:
        for fp, nm, where, img, ad, n in added:
            f.write('%-14s %-22s # $%04X %3di, found in %s: %s\n'
                    % (fp, nm, ad, n, img, ' '.join(w.replace('sc4309', '9')
                                                    .replace('4246', '4') for w in where)))
    for fp, nm, where, img, ad, n in added:
        print('%-22s -> %d image(s): %s' % (nm, len(where), ' '.join(where)))
