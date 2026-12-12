#!/usr/bin/env python3
"""Match sc430930's named routines against the other images, structurally.

These are absolutely-linked images, so a routine's address moves between
revisions and raw byte comparison is useless.  What does survive is the
instruction stream with absolute operands blinded: the opcodes, the
immediates, and (within a generation) the direct-page addresses.

Two fingerprints per routine:
  strict  mnemonic + immediates + direct-page operands, extended operands
          and branch targets blinded.  Survives relinking, not a RAM move.
  loose   mnemonics and addressing modes only.  Survives both, so it still
          matches when the RAM map has shifted under it.

A routine is taken to end at the next entry point, which is how the rest of
the pipeline bounds them too.
"""
import sys, os, argparse, bisect, collections, hashlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, hc05  # noqa


def routines(mem):
    """Entry -> (lo, hi) for every routine the sweep can reach."""
    code, tables, covered = hc05.sweep_all(
        mem, [t for t in rom.vectors(mem).values() if t in mem])
    tabspan = set()
    for s, e, n in tables:
        tabspan.update(range(s, e + 1))
    calls, tabtgt = set(), set()
    for pc, (n, mn, o, t, b) in code.items():
        if t is not None and mn in ('JSR', 'BSR'):
            calls.add(t)
    for s, e, n in tables:
        for a in range(s, e + 1, 3):
            if mem[a] == 0xCC:
                tabtgt.add((mem[a+1] << 8) | mem[a+2])
    # vector targets are routines too, even though nothing calls them
    vecs = {t for t in rom.vectors(mem).values() if 0x1000 <= t <= 0x4FFF}
    ents = sorted(e for e in (calls | tabtgt | vecs | {0x1000})
                  if 0x1000 <= e <= 0x4FFF and e in code)
    out = {}
    for i, e in enumerate(ents):
        hi = ents[i+1] - 1 if i + 1 < len(ents) else 0x4FFF
        out[e] = (e, hi)
    return out, code, tabspan


def fingerprints(mem, code, lo, hi):
    strict, loose, n = [], [], 0
    p = lo
    while p <= hi:
        if p not in code:
            p += 1
            continue
        ln, mn, o, t, bad = code[p]
        op = mem[p]
        n += 1
        loose.append('%s/%d' % (mn, ln))
        if ln == 1:
            strict.append(mn)
        elif ln == 2 and op >> 4 in (0xA,):          # immediate
            strict.append('%s#%02X' % (mn, mem[p+1]))
        elif ln == 2 and op >> 4 in (0xB, 0x3, 0x6, 0x7):   # direct / rmw
            strict.append('%s d%02X' % (mn, mem[p+1]))
        elif ln == 3:
            v = (mem[p+1] << 8) | mem[p+2]
            # blind only operands that name ROM: those move when the image is
            # relinked.  A RAM address is part of what the routine *does*, so
            # keeping it is what tells two near-identical variants apart.
            strict.append('%s @' % mn if v >= 0x1000 else '%s %04X' % (mn, v))
        elif t is not None:
            strict.append('%s @' % mn)
        else:
            strict.append('%s x' % mn)
        p += ln
    h = lambda s: hashlib.sha1('|'.join(s).encode()).hexdigest()[:12]
    return h(strict), h(loose), n, strict, loose


def profile(path):
    mem = rom.load(path)
    rts, code, tabspan = routines(mem)
    out = {}
    for e, (lo, hi) in rts.items():
        s, l, n, _, _ = fingerprints(mem, code, lo, hi)
        if n:
            out[e] = (s, l, n)
    return mem, out, code


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--ref', default='build/sc430930.bin')
    ap.add_argument('--symbols', default='src/sc430930/symbols.txt')
    ap.add_argument('--images', nargs='*')
    ap.add_argument('--dead', help='deadcode.txt: also test these for life elsewhere')
    ap.add_argument('--unmatched', action='store_true', help='list what did not match')
    ap.add_argument('--names', default='src/shared_names.txt',
                    help='fingerprint -> name table for routines the reference '
                         'does not have; one name serves every image that '
                         'carries the same code')
    ap.add_argument('--port', metavar='IMAGE',
                    help='write a symbols.txt for this image to stdout')
    a = ap.parse_args()

    syms = {}
    for line in open(a.symbols):
        line = line.split(';')[0].split('#')[0].strip()
        if line:
            w = line.split()
            if len(w) >= 2:
                syms[int(w[0], 16)] = w[1]

    refmem, ref, refcode = profile(a.ref)
    global refcode_g
    named = {e: syms[e] for e in ref if e in syms}
    if not a.port:
        print('reference %s: %d routines reached, %d of them named'
              % (os.path.basename(a.ref), len(ref), len(named)))
        print()

    bys = collections.defaultdict(list)
    byl = collections.defaultdict(list)
    for e, (s, l, n) in ref.items():
        bys[s].append(e)
        byl[l].append(e)

    if a.port:
        mem, other, code = profile(a.port)
        # Resolve each target routine to a reference name.  A fingerprint that
        # several reference routines share (near-identical pairs like the two
        # position builders) is ambiguous on structure alone, so fall back to
        # order: both lists are sorted by address, so the nth of a tied group
        # here is the nth of that group there.
        refsorted = sorted(ref)
        tgtsorted = sorted(other)
        rank = {e: i for i, e in enumerate(refsorted)}
        shared = {}
        if a.names and os.path.exists(a.names):
            for line in open(a.names):
                line = line.split('#')[0].strip()
                if line:
                    w = line.split()
                    if len(w) >= 2:
                        shared[w[0]] = w[1]
        out, amb, miss, sh = [], 0, 0, 0
        used = collections.Counter()
        for e in tgtsorted:
            sfp, lfp, n = other[e]
            cand = bys.get(sfp) or byl.get(lfp) or []
            cand = [c for c in cand if c in named]
            if not cand:
                # not in the reference at all - try the tree-wide table
                nm = shared.get(sfp) or shared.get(lfp)
                if nm:
                    out.append((e, nm, ''))
                    sh += 1
                else:
                    miss += 1
                continue
            if len(cand) == 1:
                out.append((e, named[cand[0]], ''))
            else:
                k = used[sfp or lfp]
                used[sfp or lfp] += 1
                pick = sorted(cand, key=lambda c: rank[c])[min(k, len(cand)-1)]
                out.append((e, named[pick], '  ; ambiguous: %d routines share this '
                                            'shape, taken in address order'
                                            % len(cand)))
                amb += 1
        print('# symbols for %s, ported from %s by tools/match.py'
              % (os.path.basename(a.port), os.path.basename(a.ref)))
        print('# %d of %d reachable routines named; %d unmatched; %d resolved by '
              'position' % (len(out), len(other), miss, amb), file=sys.stderr)
        print('# %d of %d routines named.  %d had no counterpart in the reference '
              'and need' % (len(out), len(other), miss))
        print('# naming by hand; %d were ambiguous on structure and were resolved '
              'by address order.' % amb)
        if sh:
            print('# %d came from src/shared_names.txt - code this image has and '
                  'the reference does not.' % sh)
        # RAM names carry over by address, not by structure: these images share
        # a variable layout even when the code around it has been relinked.
        # Where they do not, the names are wrong and the comments will show it,
        # so this is only safe for an image that matched closely.
        # Data labels - tables, strings - are not routine entries, so they
        # have no fingerprint of their own.  Locate each one through an
        # instruction that references it: find that instruction in the
        # reference as (routine, offset), step to the same offset in the
        # matched routine here, and read the operand it carries.  That
        # survives relinking, because the reference moves with the data.
        routine_of = {}
        for e, nm, note in out:
            routine_of[nm] = e
        refrts = sorted(ref)
        datasyms = {}
        placed = unplaced = 0
        for ad, nm in sorted(syms.items()):
            if ad < 0x1000 or ad in named:
                continue
            # Map through EVERY reference, not just the first: a single
            # site can land on the wrong byte when the routine holding it was
            # itself relinked, and that failure is silent.  Requiring the
            # sites to agree turns it into a miss instead.
            votes = collections.Counter()
            sites = []
            for pc, (ln, mn, o, t, b) in sorted(refcode.items()):
                if ln == 3 and ((refmem[pc+1] << 8) | refmem[pc+2]) == ad:
                    sites.append((pc, 'ext'))
                elif t == ad:
                    sites.append((pc, 'rel'))
            for pc, kind in sites:
                i = bisect.bisect_right(refrts, pc) - 1
                rnm = named.get(refrts[i])
                if rnm is None or rnm not in routine_of:
                    continue
                tgt = routine_of[rnm] + (pc - refrts[i])
                if tgt + 2 > 0x4FFF:
                    continue
                # The offset only means anything if the two routines are
                # the same shape.  Require the instruction we land on to be
                # the same mnemonic and length as the one we mapped from -
                # a rewritten routine fails this and contributes no vote,
                # instead of voting for whatever its bytes happen to say.
                refi = refcode.get(pc)
                tgti = hc05.decode(mem, tgt)
                if refi is None or tgti[1] != refi[1] or tgti[0] != refi[0]:
                    continue
                if kind == 'ext':
                    v = (mem[tgt+1] << 8) | mem[tgt+2]
                    if 0x1000 <= v <= 0x4FFF:
                        votes[v] += 1
                else:
                    tt = tgti[3]
                    if tt is not None and 0x1000 <= tt <= 0x4FFF:
                        votes[tt] += 1
            if not votes or (len(votes) > 1 and
                             votes.most_common(1)[0][1] == votes.most_common(2)[1][1]):
                unplaced += 1
                continue
            datasyms[votes.most_common(1)[0][0]] = nm
            placed += 1
        if datasyms:
            print()
            print('# --- data labels, located through a referencing instruction '
                  '(%d placed, %d not) ---' % (placed, unplaced))
            for ad, nm in sorted(datasyms.items()):
                print('%04X  %s' % (ad, nm))

        ramsyms = sorted((ad, nm) for ad, nm in syms.items() if ad < 0x1000)
        if ramsyms:
            print()
            print('# --- RAM, copied by address from the reference (%d names) ---'
                  % len(ramsyms))
            for ad, nm in ramsyms:
                print('%04X  %s' % (ad, nm))
        # A name claimed twice means two routines matched the same reference
        # routine, and at most one of them is really it.  Numbering them
        # nm__2, nm__3 would assert they are the same code, which is exactly
        # what is in doubt - so the first keeps the name and the rest are
        # left for naming by hand.
        seen, clashes = set(), []
        for e, nm, note in out:
            if nm in seen:
                clashes.append((e, nm))
                continue
            seen.add(nm)
            print('%04X  %-22s%s' % (e, nm, note))
        if clashes:
            print()
            print('# --- %d routine(s) matched a reference name already used here, '
                  'and are left unnamed: ---' % len(clashes))
            for e, nm in clashes:
                print('# $%04X also looked like %s' % (e, nm))
        return

    print('%-10s %5s  %-15s %-15s %-20s %s'
          % ('image', 'rtns', 'strict match', 'loose match', 'names transferable',
             'unmatched rtns / instrs'))
    rows = []
    for img in a.images:
        mem, other, code = profile(img)
        ms = sum(1 for (s, l, n) in other.values() if s in bys)
        ml = sum(1 for (s, l, n) in other.values() if l in byl)
        # a name transfers when exactly one ref routine has that fingerprint
        xfer = 0
        for e, (s, l, n) in other.items():
            cand = bys.get(s) or byl.get(l) or []
            if len(cand) == 1 and cand[0] in named:
                xfer += 1
        # what is left: routines with no fingerprint in the reference at all
        un = [(e, n) for e, (s, l, n) in other.items()
              if s not in bys and l not in byl]
        rows.append((os.path.basename(img)[:-4], len(other), ms, ml, xfer,
                     len(un), sum(n for _, n in un)))
        print('%-10s %5d  %4d (%3.0f%%)      %4d (%3.0f%%)      %4d (%3.0f%%)   %3d / %4d'
              % (rows[-1][0], len(other), ms, 100*ms/len(other),
                 ml, 100*ml/len(other), xfer, 100*xfer/len(other),
                 len(un), sum(n for _, n in un)))
        if a.unmatched:
            for e, n in sorted(un, key=lambda x: -x[1])[:8]:
                print('%18s $%04X  %d instructions' % ('', e, n))
    return rows


if __name__ == '__main__':
    main()
