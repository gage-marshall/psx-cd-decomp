#!/usr/bin/env python3
"""Emit byte-exact ASL source for a ROM range, with labels and xrefs.

The output is meant to be edited: rename labels, add comments, split it into
modules. tools/build.py proves every edit still assembles to the same bytes.
"""
import sys, os, argparse, collections, bisect
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, hc05

# names from src/hardware.inc, for direct-page I/O
IO = {0x00:'PORTA',0x01:'PORTB',0x02:'PORTC',0x03:'PORTD',0x04:'PORTE',0x05:'PORTF',
      0x08:'INTMASK',0x09:'INTSTAT',0x0A:'SPCR',0x0B:'SPSR',0x0C:'SPDR',
      0x12:'TCR',0x13:'TSR',0x16:'OCRH',0x17:'OCRL',0x18:'CNTH',0x19:'CNTL',
      0x1C:'TICKCTL',0x1D:'TICKSTAT',0x1E:'TICKHI',0x1F:'TICKLO',0x3E:'SYSCTL'}


def analyse(mem, lo, hi, dead=()):
    seeds = [t for t in rom.vectors(mem).values() if t in mem]
    seeds += list(dead)   # unreachable blocks we still want read as code
    code, tables, covered = hc05.sweep_all(mem, seeds)
    # decode dispatch tables as real jmp instructions
    tbl_code = {}
    tbl_span = set()
    for s, e, n in tables:
        for a in range(s, e + 1, 3):
            tbl_code[a] = (3, 'JMP', '$%04X' % ((mem[a+1] << 8) | mem[a+2]),
                           (mem[a+1] << 8) | mem[a+2], False)
            tbl_span.update(range(a, a + 3))
    allcode = dict(code); allcode.update(tbl_code)

    calls, branches, tabtgt = collections.Counter(), collections.Counter(), set()
    for pc, (n, mn, o, t, b) in allcode.items():
        if t is None:
            continue
        if mn in ('JSR', 'BSR'):
            calls[t] += 1
        else:
            branches[t] += 1
    for s, e, n in tables:
        for a in range(s, e + 1, 3):
            tabtgt.add((mem[a+1] << 8) | mem[a+2])
    # data words referenced by extended addressing
    dataref = collections.Counter()
    for pc, (n, mn, o, t, b) in allcode.items():
        op = mem[pc]
        if op >> 4 in (0xC, 0xD):
            a = (mem[pc+1] << 8) | mem[pc+2]
            if lo <= a <= hi:
                dataref[a] += 1
    return allcode, tables, tbl_span, calls, branches, tabtgt, dataref


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('image')
    ap.add_argument('--from', dest='lo', type=lambda s: int(s, 16), default=0x1000)
    ap.add_argument('--to', dest='hi', type=lambda s: int(s, 16), default=0x4FFF)
    ap.add_argument('-o', dest='out')
    ap.add_argument('--symbols', help='address->name file; overrides generated names')
    ap.add_argument('--ram', help='also write the RAM equate file here')
    ap.add_argument('--notes', help='annotation file: @ADDR block comments, =ADDR line comments')
    ap.add_argument('--dead', help='file of "LO-HI name" ranges: unreachable '
                                   'blocks to disassemble as code anyway')
    a = ap.parse_args()

    mem = rom.load(a.image)
    deadsyms, deadrange = {}, []
    if a.dead:
        for line in open(a.dead):
            line = line.split('#')[0].strip()
            if not line:
                continue
            rng, _, name = line.partition(' ')
            lo_, _, hi_ = rng.partition('-')
            lo_, hi_ = int(lo_, 16), int(hi_, 16)
            deadsyms[lo_] = name.strip()
            deadrange.append((lo_, hi_))
    code, tables, tbl_span, calls, branches, tabtgt, dataref = analyse(
        mem, a.lo, a.hi, dead=sorted(deadsyms))

    # --- annotations -----------------------------------------------------
    block, trail = {}, {}
    _blockaddrs = []
    if a.notes:
        cur = None
        for raw in open(a.notes):
            line = raw.rstrip('\n')
            t = line.strip()
            if t.startswith('#') or (not t and cur is None):
                continue
            if t.startswith('@'):
                cur = int(t[1:].split()[0], 16)
                _blockaddrs.append(cur)
                block[cur] = []
                continue
            if t.startswith('='):
                w = t[1:].split(None, 1)
                trail[int(w[0], 16)] = w[1] if len(w) > 1 else ''
                continue
            if cur is not None:
                block[cur].append(line[1:] if line.startswith(' ') else line)
        for k in block:
            while block[k] and not block[k][-1].strip():
                block[k].pop()

    named = {}
    if a.symbols:
        for line in open(a.symbols):
            line = line.split(';')[0].split('#')[0].strip()
            if not line:
                continue
            addr, name = line.split()[:2]
            named[int(addr, 16)] = name
    # names for the unreachable blocks come from the --dead file
    for ad, nm_ in deadsyms.items():
        named.setdefault(ad, nm_)

    label = {}
    vec = rom.vectors(mem)
    vecname = {0xFFFE: 'reset', 0xFFFC: 'irq_swi', 0xFFF4: 'irq_tick'}
    for va, t in vec.items():
        if a.lo <= t <= a.hi:
            label.setdefault(t, vecname.get(va, 'irq_%04X' % t))
    for t in calls:
        if a.lo <= t <= a.hi:
            label[t] = 'sub_%04X' % t
    for t in tabtgt:
        label.setdefault(t, 'sub_%04X' % t)
    for t in branches:
        if a.lo <= t <= a.hi:
            label.setdefault(t, 'loc_%04X' % t)
    for t in dataref:
        if t not in code:
            label.setdefault(t, 'dat_%04X' % t)
    tbl_start = {s: 'tbl_%04X' % s for s, e, n in tables}
    for s, nm in tbl_start.items():
        label.setdefault(s, nm)
        tbl_start[s] = label[s]
    for addr, nm in named.items():
        if a.lo <= addr <= a.hi:
            label[addr] = nm
            if addr in tbl_start:
                tbl_start[addr] = nm

    # --- give the intra-routine labels names instead of addresses --------
    # A loc_XXXX tells the reader nothing.  Name each one after the routine
    # it sits in plus the role control flow gives it: a target branched to
    # from a higher address is a loop head, a bare rts is a return, a block
    # that reaches send_error is a rejection, anything else is a step.
    owners = sorted(ad for ad, nm in label.items()
                    if a.lo <= ad <= a.hi and not nm.startswith(('loc_', 'dat_', 'tbl_')))
    err_names = ('send_error', 'send_error_04', 'send_error_seek',
                 'send_seek_error_04', 'unlock_clear')
    err_addr = {ad for ad, nm in named.items() if nm in err_names}

    srcs = {}
    for pc in code:
        t = code[pc][3]
        if t is not None:
            srcs.setdefault(t, []).append(pc)

    def own_of(x):
        i = bisect.bisect_right(owners, x) - 1
        return owners[i] if i >= 0 else None

    def role_of(t):
        here = own_of(t)
        back = [s for s in srcs.get(t, ()) if s >= t]   # >= so a self-branch counts
        # a backward branch from inside the same routine is a loop; one from a
        # later routine means this is a tail those routines share
        if any(own_of(s) == here for s in back):
            return 'loop'
        if back:
            return 'tail'
        if t in code and code[t][1] == 'RTS':
            return 'ret'
        # does this block reach an error reply without branching away?
        p, n, hops = t, 0, 0
        while p in code and n < 6:
            ln, mn, _o, tt, _b = code[p]
            if mn in ('JMP', 'JSR', 'BSR') and tt in err_addr:
                return 'reject'
            if mn in ('RTS', 'RTI'):
                break
            if mn in ('JMP', 'BRA') and tt is not None:
                if hops >= 2:
                    break
                hops += 1
                p = tt          # follow the unconditional transfer
                continue
            p += ln
            n += 1
        return 'step'

    locals_ = sorted(ad for ad, nm in label.items() if nm.startswith('loc_'))
    taken = {nm for nm in label.values()}
    groups = {}
    for t in locals_:
        here = own_of(t)
        role = role_of(t)
        # A block can sit physically inside one routine while belonging to
        # another that jumps to it.  Name it after the routine that uses it:
        # naming it for its neighbour is actively misleading.
        users = {own_of(s) for s in srcs.get(t, ()) if own_of(s) is not None}
        if len(users) == 1 and here not in users:
            here = users.pop()
            role = 'tail'
        base = label[here] if here is not None else 'orphan'
        groups.setdefault((base, role), []).append(t)
    for (base, role), addrs in groups.items():
        for n, t in enumerate(addrs, 1):
            nm = '%s_%s' % (base, role) if len(addrs) == 1 else '%s_%s%d' % (base, role, n)
            while nm in taken:
                nm += '_'
            label[t] = nm
            taken.add(nm)

    ramref = {}

    def mem_name(v, width):
        if width == 1:
            if v in IO:
                return IO[v]
            if v < 0x40:
                return named.get(v, '$%02X' % v)
            nm = named.get(v, 'ram_%02X' % v)
            ramref[v] = (nm, 1)
            return nm
        if v in label:
            return label[v]
        if v < 0x0240:
            nm = named.get(v, 'ram_%04X' % v)
            ramref[v] = (nm, 2)
            return nm
        if v in named:
            return named[v]
        return '$%04X' % v

    def operand(pc, n, mn, o):
        op = mem[pc]; hi4 = op >> 4; lo4 = op & 0xF
        if hi4 == 0x0:                               # brset/brclr
            return '%s,%s,%s' % (mn[-1], mem_name(mem[pc+1], 1),
                                 label.get(o_target(pc), '$%04X' % o_target(pc)))
        if hi4 == 0x1:                               # bset/bclr
            return '%s,%s' % (mn[-1], mem_name(mem[pc+1], 1))
        if hi4 == 0x2 or op == 0xAD:                 # relative
            t = o_target(pc)
            return label.get(t, '$%04X' % t)
        if hi4 == 0xA:
            return '#$%02X' % mem[pc+1]
        if hi4 == 0xB:
            return mem_name(mem[pc+1], 1)
        if hi4 in (0xC, 0xD):
            v = (mem[pc+1] << 8) | mem[pc+2]
            return mem_name(v, 2) + (',x' if hi4 == 0xD else '')
        if hi4 == 0x3:
            return mem_name(mem[pc+1], 1)
        if hi4 == 0x6 or hi4 == 0xE:
            return mem_name(mem[pc+1], 1) + ',x'
        if hi4 == 0x7 or hi4 == 0xF:
            return ',x'
        return o

    def o_target(pc):
        op = mem[pc]
        if op >> 4 == 0x0:
            d = (mem[pc+2] ^ 0x80) - 0x80
            return (pc + 3 + d) & 0xFFFF
        d = (mem[pc+1] ^ 0x80) - 0x80
        return (pc + 2 + d) & 0xFFFF

    out = []
    w = out.append
    w('                org     $%04X' % a.lo)
    w('')
    pc = a.lo
    while pc <= a.hi:
        if pc in tbl_start:
            s, e, n = next(t for t in tables if t[0] == pc)
            w('')
            w(';--- dispatch table, %d entries ---------------------------------------' % n)
            w('%s:' % tbl_start[pc])
            for x in range(s, e + 1, 3):
                t = (mem[x+1] << 8) | mem[x+2]
                if x in label and x != s:
                    w('%s:' % label[x])
                w('                jmp     %s' % label.get(t, '$%04X' % t))
            pc = e + 1
            continue
        if pc in code:
            n, mn, o, t, bad = code[pc]
            if pc in block:
                w('')
                w(';' + '=' * 74)
                for ln in block[pc]:
                    w((';  ' + ln).rstrip())
                w(';' + '=' * 74)
            elif pc in label:
                w('')
            if pc in label:
                if pc in calls and pc not in block:
                    w('; %d caller(s)' % calls[pc])
                w('%s:' % label[pc])
            m = mn
            if m[-1].isdigit() and m[:-1] in ('BSET','BCLR','BRSET','BRCLR'):
                m = m[:-1]
            line = '                %-7s %s' % (m.lower(), operand(pc, n, mn, o))
            if pc in trail:
                line = '%-46s ; %s' % (line, trail[pc])
            w(line.rstrip())
            pc += n
            continue
        # data
        run = []
        s = pc
        while pc <= a.hi and pc not in code and pc not in tbl_start:
            run.append(mem[pc]); pc += 1
        i = 0
        while i < len(run):
            addr = s + i
            if addr in block:
                w('')
                w(';' + '=' * 74)
                for ln in block[addr]:
                    w((';  ' + ln).rstrip())
                w(';' + '=' * 74)
            elif addr in label:
                w('')
            if addr in label:
                w('%s:' % label[addr])
            chunk = run[i:i + 8]
            # stop the chunk at the next label
            for k in range(1, len(chunk)):
                if addr + k in label:
                    chunk = chunk[:k]; break
            w('                db      %s' % ','.join('$%02X' % c for c in chunk))
            i += len(chunk)
    if a.ram:
        r = [';---------------------------------------------------------------------------',
             ';  RAM map   (generated by tools/emit.py from symbols.txt + what the code',
             ';  actually references.  Add a name to symbols.txt and it appears here.)',
             ';',
             ';    $0040-$00BF  variables, cleared by clear_ram',
             ';    $00C0-$00FF  hardware stack',
             ';    $0100-$023F  variables, cleared by clear_ram',
             ';---------------------------------------------------------------------------',
             '']
        d8 = sorted(v for v in ramref if ramref[v][1] == 1)
        d16 = sorted(v for v in ramref if ramref[v][1] == 2)
        r.append('; --- direct page: %d bytes referenced ---' % len(d8))
        for v in d8:
            r.append('%-15s equ     $%02X' % (ramref[v][0], v))
        r += ['', '; --- extended: %d bytes referenced ---' % len(d16)]
        for v in d16:
            r.append('%-15s equ     $%04X' % (ramref[v][0], v))
        open(a.ram, 'w').write('\n'.join(r) + '\n')
        print('%s: %d direct-page + %d extended' % (a.ram, len(d8), len(d16)))

    import collections as _c
    dup = [a for a, n in _c.Counter(_blockaddrs).items() if n > 1]
    if dup:
        sys.exit('notes: %s have more than one block'
                 % ', '.join('$%04X' % a for a in sorted(dup)))

    stray = [a for a in trail if a not in code]
    stray += [a for a in block if a not in code and a not in label]
    if stray:
        sys.exit('notes: %s name neither an instruction nor a label - fix them'
                 % ', '.join('$%04X' % a for a in sorted(stray)))

    text = '\n'.join(out) + '\n'
    if a.out:
        open(a.out, 'w').write(text)
        print('%s: %d lines, %d labels, %d dispatch tables'
              % (a.out, len(out), len(label), len(tables)))
    else:
        sys.stdout.write(text)


if __name__ == '__main__':
    main()
