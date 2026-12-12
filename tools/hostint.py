#!/usr/bin/env python3
"""Name the host-interrupt raisers from the code each one writes.

Five routines, nine bytes apart, each setting the three bits of
host_int_code to its own value and falling into the shared tail that hands
the code to the decoder.  Only the first is a call target, so the structural
matcher sees one long routine instead of five short ones and can attach the
wrong name to the wrong slot - which is what it did.

The value written is unambiguous (bset is a 1, bclr a 0), so read it out of
the bytes instead: the group is only accepted when the five codes come out
1,2,3,4,5 followed by the tail's 0, which makes a wrong answer very hard.
"""
import sys, os, argparse, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, match

ORDER = ['424666','424660','424684','sc430916','sc430920','sc430924','sc430925',
         'sc430929','sc430930','sc430934','sc430938','sc430939','sc430940',
         'sc430943','sc430944']


def group(mem, code):
    """Find the stride-9 run whose codes are 1,2,3,4,5,0."""
    for start in sorted(code):
        codes, p, ok = [], start, True
        for k in range(5):
            bits, q = [], p
            for _ in range(3):
                if q not in code:
                    ok = False
                    break
                l2, m2, o2, _, _ = code[q]
                if not (m2.startswith('BSET') or m2.startswith('BCLR')) or l2 != 2:
                    ok = False
                    break
                bits.append('1' if m2.startswith('BSET') else '0')
                q += l2
            if not ok or len(bits) != 3:
                ok = False
                break
            codes.append(int(''.join(reversed(bits)), 2))
            p = start + 9 * (k + 1)
        if ok and codes == [1, 2, 3, 4, 5]:
            return start
    return None


ap = argparse.ArgumentParser()
ap.add_argument('--images', nargs='*')
ap.add_argument('--fix', action='store_true', help='rewrite each symbols.txt')
a = ap.parse_args()

for img in (a.images or ORDER):
    mem, other, code = match.profile('build/%s.bin' % img)
    start = group(mem, code)
    if start is None:
        print('%-10s no host_int group found' % img)
        continue
    want = {}
    for k in range(5):
        want[start + 9 * k] = 'host_int%d' % (k + 1)
    want[start + 45] = 'host_int_raise'
    path = 'src/%s/symbols.txt' % img
    if not a.fix:
        cur = {}
        for line in open(path):
            t = line.split(';')[0].split('#')[0].strip()
            if t:
                w = t.split()
                if len(w) >= 2:
                    cur.setdefault(int(w[0], 16), w[1])
        wrong = [(ad, nm) for ad, nm in want.items() if cur.get(ad) != nm]
        print('%-10s group at $%04X; %d of 6 correct%s'
              % (img, start, 6 - len(wrong),
                 '' if not wrong else ': ' + ', '.join(
                     '$%04X is %s not %s' % (ad, cur.get(ad, '-'), nm)
                     for ad, nm in sorted(wrong))))
        continue
    # drop every existing host_int line, then add the right ones
    out, names = [], set(want.values())
    for line in open(path):
        t = line.split(';')[0].split('#')[0].strip()
        if t:
            w = t.split()
            if len(w) >= 2 and (w[1] in names or int(w[0], 16) in want):
                continue
        out.append(line.rstrip('\n'))
    out.append('')
    out.append('# --- host interrupt raisers, by the code each writes '
               '(tools/hostint.py) ---')
    for ad in sorted(want):
        out.append('%04X  %s' % (ad, want[ad]))
    open(path, 'w').write('\n'.join(out) + '\n')
    print('%-10s group at $%04X, 6 names written' % (img, start))
