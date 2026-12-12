"""PSX CD controller ROM image model.

Flat .bin layout (matches MAME's canonical dumps):
    file 0x0000-0x3FFF  ->  CPU $1000-$4FFF   16 KiB program ROM
    file 0x4000-0x41FF  ->  CPU $FE00-$FFFF   512 B boot/monitor ROM + vectors
"""
import os

RANGES = ((0x1000, 0x4FFF), (0xFE00, 0xFFFF))
SIZE = 0x4200


def load(path):
    """Load a flat .bin or an .s19 into {addr: byte}."""
    if path.endswith('.s19'):
        from srec import parse
        mem, _, _ = parse(path)
        return mem
    d = open(path, 'rb').read()
    if len(d) != SIZE:
        raise ValueError('%s: expected %d bytes, got %d' % (path, SIZE, len(d)))
    mem, i = {}, 0
    for s, e in RANGES:
        for a in range(s, e + 1):
            mem[a] = d[i]
            i += 1
    return mem


def to_bin(mem):
    out = bytearray()
    for s, e in RANGES:
        out += bytes(mem[a] for a in range(s, e + 1))
    return bytes(out)


def vectors(mem):
    """$FFE0-$FFFF: 8 pointers into the high page, then the 8 CPU vectors."""
    return {a: (mem[a] << 8) | mem[a + 1] for a in range(0xFFE0, 0x10000, 2)}


def part_number(mem):
    """BCD build id stamped just below the vector table."""
    b = [mem[a] for a in range(0xFFDC, 0xFFE0)]
    hx = ''.join('%02X' % x for x in b)
    return hx[:6] if hx.startswith('4246') else hx.lstrip('0')
