#!/usr/bin/env python3
"""Name host-command handlers by their slot in the dispatch table.

host_command_exec indexes two parallel 30-entry tables by (command - 1):
one of checks, jsr'd to vet the command, one of handlers, jmp'd to run it.
A routine's slot therefore says which command it serves, exactly - no
similarity judgement involved.  That is worth preferring wherever it
applies, because a handler can share most of its code with a sibling
(ReadTOC and Init both start by initialising the decoder) and fool a
structural or behavioural match.

The two tables sit adjacent, so the pair is found as one 60-entry run of
three-byte jmp entries.
"""
import sys, os, argparse, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, match

ORDER = ['424666','424660','424684','sc430916','sc430920','sc430924','sc430925',
         'sc430929','sc430930','sc430934','sc430938','sc430939','sc430940',
         'sc430943','sc430944']


def tables(mem):
    """The longest run of three-byte jmp entries: the check and handler tables."""
    best = (0, None)
    a = 0x1000
    while a < 0x5000:
        if mem[a] == 0xCC:
            n, p = 0, a
            while p + 2 < 0x5000 and mem[p] == 0xCC and \
                    0x1000 <= ((mem[p+1] << 8) | mem[p+2]) <= 0x4FFF:
                n += 1
                p += 3
            if n > best[0]:
                best = (n, a)
            a = p if n else a + 1
        else:
            a += 1
    n, base = best
    if base is None or n < 40:
        return None
    half = n // 2
    chk = [(mem[base+3*i+1] << 8) | mem[base+3*i+2] for i in range(half)]
    hnd = [(mem[base+3*(i+half)+1] << 8) | mem[base+3*(i+half)+2] for i in range(half)]
    return base, half, chk, hnd


def load(path):
    out = {}
    for line in open(path):
        t = line.split(';')[0].split('#')[0].strip()
        if t:
            w = t.split()
            if len(w) >= 2:
                out[int(w[0], 16)] = w[1]
    return out


ap = argparse.ArgumentParser()
ap.add_argument('--ref', default='sc430930')
ap.add_argument('--images', nargs='*')
ap.add_argument('--fix', action='store_true',
                help='append the names found to each image symbols.txt.  Slot '
                     'names are keyed by address, never by fingerprint: two '
                     'routines can be structurally identical and differ only '
                     'in which slot holds them - Forward and Backward are, in '
                     'gen 1 - so a fingerprint cannot tell them apart where '
                     'the slot can.')
a = ap.parse_args()

refmem = rom.load('build/%s.bin' % a.ref)
refsyms = load('src/%s/symbols.txt' % a.ref)
rt = tables(refmem)
if rt is None:
    sys.exit('no dispatch table in the reference')
rbase, rhalf, rchk, rhnd = rt
print('# %s: tables at $%04X, %d commands' % (a.ref, rbase, rhalf))

# command number -> (check name, handler name) in the reference
want = {}
for i in range(rhalf):
    want[i+1] = (refsyms.get(rchk[i]), refsyms.get(rhnd[i]))

lines, report = [], []
for img in (a.images or ORDER):
    if img == a.ref:
        continue
    mem, other, code = match.profile('build/%s.bin' % img)
    syms = load('src/%s/symbols.txt' % img)
    t = tables(mem)
    if t is None:
        report.append('%-10s no dispatch table found' % img)
        continue
    base, half, chk, hnd = t
    taken = set(syms.values())
    # The four tables sit in a row, all indexed by (command - 1): two of
    # single bytes then the two of jmp entries, so the byte tables are one
    # and two command-counts below the first jmp table.
    for b, bn in ((base - 2 * half, 'tbl_cmd_operation'),
                  (base - half, 'tbl_cmd_argcount'),
                  (base, 'tbl_cmd_check'), (base + 3 * half, 'tbl_cmd_handler')):
        if b not in syms and bn not in taken:
            lines.append((None, bn, img, b, 0))
            taken.add(bn)
    named = clash = already = 0
    for i in range(min(half, rhalf)):
        for slot, nm in ((chk[i], want[i+1][0]), (hnd[i], want[i+1][1])):
            if nm is None or slot not in other:
                continue
            if slot in syms:
                already += 1
                continue
            if nm in taken:
                clash += 1
                continue
            fp = other[slot][0]
            lines.append((fp, nm, img, slot, other[slot][2]))
            named += 1
    report.append('%-10s tables at $%04X, %2d commands: %2d newly named, '
                  '%2d already, %2d name already used elsewhere'
                  % (img, base, half, named, already, clash))

for r in report:
    print('# ' + r)

if a.fix:
    by_img = {}
    for fp, nm, img, t, n in lines:
        by_img.setdefault(img, []).append((t, nm, n))
    for img, items in sorted(by_img.items()):
        seen = set()
        with open('src/%s/symbols.txt' % img, 'a') as f:
            f.write('\n# --- by dispatch slot (tools/cmdmap.py) ---\n')
            for t, nm, n in sorted(items):
                if t in seen:
                    continue
                seen.add(t)
                if n:
                    f.write('%04X  %-22s# %d instrs\n' % (t, nm, n))
                else:
                    f.write('%04X  %-22s# table base\n' % (t, nm))
        print('# %-10s %d names appended' % (img, len(seen)))
