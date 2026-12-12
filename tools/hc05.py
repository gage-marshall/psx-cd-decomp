"""Minimal Motorola 68HC05 disassembler."""

# op table: hi-nibble groups
BITBR = ['BRSET0','BRCLR0','BRSET1','BRCLR1','BRSET2','BRCLR2','BRSET3','BRCLR3',
         'BRSET4','BRCLR4','BRSET5','BRCLR5','BRSET6','BRCLR6','BRSET7','BRCLR7']
BITOP = ['BSET0','BCLR0','BSET1','BCLR1','BSET2','BCLR2','BSET3','BCLR3',
         'BSET4','BCLR4','BSET5','BCLR5','BSET6','BCLR6','BSET7','BCLR7']
BRA   = ['BRA','BRN','BHI','BLS','BCC','BCS','BNE','BEQ',
         'BHCC','BHCS','BPL','BMI','BMC','BMS','BIL','BIH']
RMW   = ['NEG',None,None,'COM','LSR',None,'ROR','ASR','LSL','ROL','DEC',None,'INC','TST',None,'CLR']
MEM   = ['SUB','CMP','SBC','CPX','AND','BIT','LDA','STA','EOR','ADC','ORA','ADD','JMP','JSR','LDX','STX']
CTRL  = {0x80:'RTI',0x81:'RTS',0x83:'SWI',0x8E:'STOP',0x8F:'WAIT'}
INH   = {0x97:'TAX',0x98:'CLC',0x99:'SEC',0x9A:'CLI',0x9B:'SEI',0x9C:'RSP',0x9D:'NOP',0x9F:'TXA'}

def decode(mem, pc):
    """-> (length, mnemonic, operand_str, target_addr_or_None, illegal)"""
    op = mem.get(pc)
    if op is None:
        return 1, '???', '', None, True
    hi, lo = op >> 4, op & 0xF
    b1 = mem.get(pc + 1)
    b2 = mem.get(pc + 2)

    def ill(n=1):
        return n, '.byte', '$%02X' % op, None, True

    if hi == 0x0:
        if b1 is None or b2 is None: return ill()
        tgt = (pc + 3 + ((b2 ^ 0x80) - 0x80)) & 0xFFFF
        return 3, BITBR[lo], '$%02X,$%04X' % (b1, tgt), tgt, False
    if hi == 0x1:
        if b1 is None: return ill()
        return 2, BITOP[lo], '$%02X' % b1, None, False
    if hi == 0x2:
        if b1 is None: return ill()
        tgt = (pc + 2 + ((b1 ^ 0x80) - 0x80)) & 0xFFFF
        return 2, BRA[lo], '$%04X' % tgt, tgt, False
    if hi == 0x3:
        if RMW[lo] is None or b1 is None: return ill()
        return 2, RMW[lo], '$%02X' % b1, None, False
    if hi in (0x4, 0x5):
        if op == 0x42: return 1, 'MUL', '', None, False
        if RMW[lo] is None: return ill()
        return 1, RMW[lo] + ('A' if hi == 4 else 'X'), '', None, False
    if hi == 0x6:
        if RMW[lo] is None or b1 is None: return ill()
        return 2, RMW[lo], '$%02X,X' % b1, None, False
    if hi == 0x7:
        if RMW[lo] is None: return ill()
        return 1, RMW[lo], ',X', None, False
    if hi == 0x8:
        if op in CTRL: return 1, CTRL[op], '', None, False
        return ill()
    if hi == 0x9:
        if op in INH: return 1, INH[op], '', None, False
        return ill()
    if hi == 0xA:
        if op == 0xAD:
            if b1 is None: return ill()
            tgt = (pc + 2 + ((b1 ^ 0x80) - 0x80)) & 0xFFFF
            return 2, 'BSR', '$%04X' % tgt, tgt, False
        if lo in (0x7, 0xC, 0xF) or b1 is None: return ill()
        return 2, MEM[lo], '#$%02X' % b1, None, False
    if hi == 0xB:
        if b1 is None: return ill()
        return 2, MEM[lo], '$%02X' % b1, (b1 if lo in (0xC, 0xD) else None), False
    if hi == 0xC:
        if b1 is None or b2 is None: return ill()
        a = (b1 << 8) | b2
        return 3, MEM[lo], '$%04X' % a, (a if lo in (0xC, 0xD) else None), False
    if hi == 0xD:
        if b1 is None or b2 is None: return ill()
        return 3, MEM[lo], '$%04X,X' % ((b1 << 8) | b2), None, False
    if hi == 0xE:
        if b1 is None: return ill()
        return 2, MEM[lo], '$%02X,X' % b1, None, False
    # hi == 0xF
    return 1, MEM[lo], ',X', None, False

TERM = {'RTS', 'RTI', 'JMP', 'BRA', 'SWI', 'STOP'}

def sweep(mem, entries, limit_lo=None, limit_hi=None):
    """Recursive-descent code discovery. Returns dict pc -> decoded tuple."""
    code = {}
    seen = set()
    work = list(entries)
    while work:
        pc = work.pop()
        while True:
            if pc in seen or pc not in mem: break
            if limit_lo is not None and not (limit_lo <= pc <= limit_hi): break
            n, mn, opnd, tgt, bad = decode(mem, pc)
            seen.add(pc)
            code[pc] = (n, mn, opnd, tgt, bad)
            if bad: break
            if tgt is not None and (mn.startswith('BR') or mn in ('BSR','JSR','JMP') or mn in BRA):
                work.append(tgt)
            if mn in TERM: break
            pc += n
    return code


def jmp_tables(mem, covered, lo=0x1000, hi=0x4FFF, min_run=3):
    """Find runs of consecutive `JMP ext` ($CC) in uncovered space: the
    firmware's command-dispatch tables. Returns (entries, table_ranges)."""
    entries, tables = set(), []
    a = lo
    while a <= hi - 2:
        if a in covered or mem.get(a) != 0xCC:
            a += 1
            continue
        run, b = [], a
        while b <= hi - 2 and b not in covered and mem.get(b) == 0xCC:
            t = (mem[b + 1] << 8) | mem[b + 2]
            if not (lo <= t <= hi):
                break
            run.append(t)
            b += 3
        if len(run) >= min_run:
            entries.update(run)
            tables.append((a, b - 1, len(run)))
            a = b
        else:
            a += 1
    return entries, tables


def sweep_all(mem, seed, lo=0x1000, hi=0x4FFF):
    """Sweep, then follow any JMP tables found in the gaps, until stable."""
    entries = set(seed)
    tables = []
    while True:
        code = sweep(mem, sorted(entries))
        covered = set()
        for pc, c in code.items():
            for i in range(c[0]):
                covered.add(pc + i)
        new, tabs = jmp_tables(mem, covered, lo, hi)
        for s, e, n in tabs:
            covered.update(range(s, e + 1))
        if not (new - entries):
            return code, tables + tabs, covered
        entries |= new
        tables += tabs
