#!/usr/bin/env python3
"""Carry the reference's dead-code census to the other images, and verify it.

Two sources of candidates, because neither alone is enough:

  - the reference's own blocks, located in the target by content.  A dead
    block is usually byte-identical across revisions, since nothing has been
    editing it.

  - gaps in the target's reachability closure that disassemble as a
    self-contained block of instructions.  This is what finds dead code the
    reference does not have, but on its own it also mistakes data for code:
    on sc430930 it offers tbl_error_code and str_region, whose bytes happen
    to decode to instructions ending in a return.  Both are named data
    labels, so candidates starting at a tbl_ or str_ label are dropped.

Neither source is trusted.  Every surviving candidate is put to
tools/audit.py, and only the ones it calls UNREACHABLE are written out - so
the file records verdicts, not guesses, and tools/checkdead.py re-tests them
on each build.
"""
import sys, os, argparse, subprocess, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, hc05, emit

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHARED = 'src/shared_dead.txt'   # fingerprint -> name, for blocks the
                                 # reference image does not have
ORDER = ['424666','424660','424684','sc430916','sc430920','sc430924','sc430925',
         'sc430929','sc430934','sc430938','sc430939','sc430940','sc430943','sc430944']
ENDS = ('RTS', 'RTI', 'JMP', 'BRA')


def blockfp(mem, lo, hi):
    """A content key for a dead block, with ROM operands blinded.

    The same block sits at a different address in each image and its calls
    point at different places, so the key keeps the mnemonics and the
    direct-page and immediate operands and drops the rest.  That is enough
    to tell these blocks apart - no two of the twenty-three collide - and
    stable enough that one name covers every image holding the block.
    """
    out, p = [], lo
    while p <= hi:
        try:
            n, mnem, ops, tgt, byt = hc05.decode(mem, p)
        except Exception:
            return None
        out.append(mnem if (tgt is not None and tgt >= 0x1000) else mnem + ' ' + ops)
        p += n
    return '|'.join(out)


def load_shared():
    """fingerprint -> name, from SHARED."""
    out = {}
    if os.path.exists(os.path.join(ROOT, SHARED)):
        for line in open(os.path.join(ROOT, SHARED)):
            # Only a leading # is a comment: a fingerprint holds immediates
            # like "#$0A", so splitting on the first # truncates it.
            if line.startswith('#') or not line.strip():
                continue
            nm, _, fp = line.rstrip('\n').partition('\t')
            if fp:
                out[fp] = nm.strip()
    return out


def load(path):
    out = {}
    for line in open(path):
        t = line.split(';')[0].split('#')[0].strip()
        if t:
            w = t.split()
            if len(w) >= 2:
                out.setdefault(int(w[0], 16), w[1])
    return out


def is_code(mem, lo, hi):
    bounds, p, last = set(), lo, None
    while p <= hi:
        try:
            n, mnem, ops, tgt, byt = hc05.decode(mem, p)
        except Exception:
            return False
        if mnem == '???' or mnem == '.byte' or n == 0:
            return False
        bounds.add(p)
        last = mnem
        p += n
    if p != hi + 1 or last not in ENDS:
        return False
    p = lo
    while p <= hi:
        n, mnem, ops, tgt, byt = hc05.decode(mem, p)
        if tgt is not None and lo <= tgt <= hi and tgt not in bounds:
            return False
        p += n
    return True


def audit(img, spans):
    """Ask audit.py about each span; return the set it calls unreachable."""
    if not spans:
        return set()
    cmd = [sys.executable, '-I', os.path.join(ROOT, 'tools', 'audit.py'),
           'build/%s.bin' % img, '--symbols', 'src/%s/symbols.txt' % img]
    for lo, hi, nm in spans:
        cmd += ['--span', '%04X-%04X:%s' % (lo, hi, nm)]
    out = subprocess.run(cmd, capture_output=True, text=True, cwd=ROOT).stdout
    ok, cur = set(), None
    for line in out.splitlines():
        m = re.match(r'=== (\S+)\s+\$([0-9A-F]{4})-\$([0-9A-F]{4})', line)
        if m:
            cur = (int(m.group(2), 16), int(m.group(3), 16), m.group(1))
        elif '--> UNREACHABLE' in line and cur:
            ok.add(cur)
            cur = None
    return ok


ap = argparse.ArgumentParser()
ap.add_argument('--ref', default='sc430930')
ap.add_argument('--images', nargs='*')
ap.add_argument('--write', action='store_true')
ap.add_argument('--min', type=int, default=4)
a = ap.parse_args()

shared = load_shared()
refmem = rom.load('build/%s.bin' % a.ref)
refdead = []
for line in open('src/%s/deadcode.txt' % a.ref):
    line = line.split('#')[0].strip()
    if line:
        rng, _, nm = line.partition(' ')
        lo, hi = [int(x, 16) for x in rng.split('-')]
        refdead.append((lo, hi, nm.strip(),
                        bytes(refmem[x] for x in range(lo, hi + 1)),
                        blockfp(refmem, lo, hi)))

for img in (a.images or ORDER):
    mem = rom.load('build/%s.bin' % img)
    syms = load('src/%s/symbols.txt' % img)
    blob = bytes(mem.get(x, 0) for x in range(0x1000, 0x5000))
    cand = {}

    # 1. the reference's blocks, found by content, only where unambiguous
    for lo, hi, nm, want, _reffp in refdead:
        if len(want) < a.min:
            continue
        hits = []
        start = 0
        while True:
            i = blob.find(want, start)
            if i < 0:
                break
            hits.append(0x1000 + i)
            start = i + 1
        if len(hits) == 1:
            cand[hits[0]] = (hits[0] + len(want) - 1, nm)

    # 2. gaps in this image's closure that read as code.  A gap may well be
    # a block the reference has, whose bytes differ only because its calls
    # point somewhere else; match those on the blinded fingerprint so they
    # keep the reference's name instead of being named again here.
    byfp = {}
    for lo, hi, nm, want, reffp in refdead:
        if reffp:
            byfp.setdefault(reffp, nm)
    code, tables, tbl_span, calls, branches, tabtgt, dataref = \
        emit.analyse(mem, 0x1000, 0x4FFF)
    # code is keyed by instruction start, so an operand byte is not in it.
    # Walking byte by byte and testing membership would therefore call the
    # operands of every reachable instruction uncovered, and a gap would
    # begin two bytes before the block really does - which is enough to
    # disassemble it off its instruction boundaries.  Step over each
    # instruction's whole length instead.
    covered = set()
    for p_, (ln, mn, o_, t, b) in code.items():
        covered.update(range(p_, p_ + ln))
    gaps, run = [], None
    for ad in range(0x1000, 0x5000):
        if ad in covered or ad not in mem:
            if run:
                gaps.append(run)
                run = None
            continue
        run = (run[0], ad) if run else (ad, ad)
    if run:
        gaps.append(run)
    for lo, hi in gaps:
        if hi - lo + 1 < a.min or lo in cand:
            continue
        if all(mem.get(x) == 0x00 for x in range(lo, hi + 1)):
            continue
        nm = syms.get(lo, '')
        if nm.startswith('tbl_') or nm.startswith('str_'):
            continue        # a named data table, whatever its bytes decode to
        if is_code(mem, lo, hi):
            fp = blockfp(mem, lo, hi)
            cand[lo] = (hi, byfp.get(fp) or nm or 'dead_%04X' % lo)

    # A block the reference does not have takes its name from SHARED, keyed
    # by content, so one entry names it in every image that holds it.
    for lo, (hi, nm) in list(cand.items()):
        if nm.startswith('dead_') and len(nm) == 9 and nm[5:].isalnum():
            fp = blockfp(mem, lo, hi)
            if fp and fp in shared:
                cand[lo] = (hi, shared[fp])
    spans = sorted((lo, hi, nm) for lo, (hi, nm) in cand.items())
    good = audit(img, spans)
    rows = sorted(good)
    rejected = len(spans) - len(rows)
    total = sum(hi - lo + 1 for lo, hi, _ in rows)
    print('%-10s %2d verified dead, %4d bytes%s'
          % (img, len(rows), total,
             '  (%d candidates rejected as reachable)' % rejected if rejected else ''))
    if a.write and rows:
        with open('src/%s/deadcode.txt' % img, 'w') as f:
            f.write('# Unreachable blocks that are nevertheless valid code,\n'
                    '# written by tools/portdead.py and re-tested on every\n'
                    '# build by tools/checkdead.py.\n'
                    '#\n'
                    '# Candidates come from the reference image\'s census,\n'
                    '# located here by content, and from gaps in this image\'s\n'
                    '# own reachability closure that disassemble as code.\n'
                    '# Every one was then put to tools/audit.py; only the\n'
                    '# blocks it found unreachable are listed.\n')
            for lo, hi, nm in rows:
                f.write('%04X-%04X  %s\n' % (lo, hi, nm))
