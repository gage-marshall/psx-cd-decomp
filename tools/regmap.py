#!/usr/bin/env python3
"""Profile every direct-page I/O register ($00-$3F) access in a ROM."""
import sys, os, collections, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rom, hc05

READ  = {'LDA','LDX','CMP','CPX','AND','ORA','EOR','ADD','ADC','SUB','SBC','BIT'}
WRITE = {'STA','STX','CLR'}
RMW   = {'INC','DEC','COM','NEG','LSR','LSL','ASR','ROL','ROR','TST'}

def profile(mem, code, lo=0x00, hi=0x3F):
    r = collections.defaultdict(lambda: {
        'read':0,'write':0,'rmw':0,'bset':collections.Counter(),'bclr':collections.Counter(),
        'brset':collections.Counter(),'brclr':collections.Counter(),'imm':collections.Counter(),
        'sites':set(),'pages':collections.Counter()})
    order = sorted(code)
    idx = {pc:i for i,pc in enumerate(order)}
    for pc in order:
        n, mn, o, t, bad = code[pc]
        op = mem[pc]
        a = None
        if (op>>4) in (0x1,0x3) or ((op>>4)==0xB and (op&0xF) not in (0xC,0xD)) or (op>>4)==0x0:
            a = mem[pc+1]
        if a is None or not (lo <= a <= hi):
            continue
        e = r[a]
        e['sites'].add(pc)
        e['pages']['hi' if pc >= 0xFE00 else 'lo'] += 1
        base = mn.rstrip('01234567') if mn[-1].isdigit() else mn
        bit  = int(mn[-1]) if mn[-1].isdigit() else None
        if base in ('BSET','BCLR','BRSET','BRCLR'):
            e[base.lower()][bit] += 1
        elif base in READ:
            e['read'] += 1
            # immediate compared/loaded right after?  record STA-preceding immediates below
        elif base in WRITE:
            e['write'] += 1
            if base == 'CLR':
                e['imm'][0x00] += 1
            else:
                i = idx[pc]
                if i and code[order[i-1]][1] in ('LDA','LDX') and code[order[i-1]][2].startswith('#$'):
                    e['imm'][int(code[order[i-1]][2][2:],16)] += 1
        elif base in RMW:
            e['rmw'] += 1
    return r

if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('image')
    a = ap.parse_args()
    mem = rom.load(a.image)
    code, tabs, cov = hc05.sweep_all(mem, [t for t in rom.vectors(mem).values() if t in mem])
    r = profile(mem, code)
    def bits(c):
        return ''.join(str(b) if b in c else '.' for b in range(7,-1,-1))
    print('%-5s %5s %5s %5s  %-8s %-8s %-8s %-8s  %-4s %s' % (
        'reg','rd','wr','rmw','bset76543210','bclr','brset','brclr','page','immediates written'))
    for addr in sorted(r):
        e = r[addr]
        im = ','.join('$%02X' % v for v,_ in e['imm'].most_common(6))
        pg = ('lo' if not e['pages']['hi'] else ('hi' if not e['pages']['lo'] else 'both'))
        print('$%02X   %5d %5d %5d  %-8s %-8s %-8s %-8s  %-4s %s' % (
            addr, e['read'], e['write'], e['rmw'],
            bits(e['bset']), bits(e['bclr']), bits(e['brset']), bits(e['brclr']), pg, im))
