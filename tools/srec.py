import sys, collections

def parse(path):
    mem = {}
    hdr = []
    counts = collections.Counter()
    for ln, line in enumerate(open(path), 1):
        line = line.strip()
        if not line: continue
        assert line[0] == 'S', (path, ln, line[:10])
        t = line[1]
        counts[t] += 1
        b = bytes.fromhex(line[2:])
        cnt = b[0]
        assert cnt == len(b) - 1, (path, ln, 'len')
        chk = (~sum(b[:-1])) & 0xFF
        assert chk == b[-1], (path, ln, 'chk')
        if t == '0':
            hdr.append(bytes(b[3:-1]))
        elif t == '1':
            addr = int.from_bytes(b[1:3], 'big')
            data = b[3:-1]
            for i, v in enumerate(data):
                a = addr + i
                if a in mem: print('OVERLAP', path, hex(a))
                mem[a] = v
        elif t in '59':
            pass
        else:
            print('unhandled type', t, path)
    return mem, hdr, counts

def ranges(mem):
    ks = sorted(mem)
    out = []
    s = p = ks[0]
    for k in ks[1:]:
        if k == p + 1:
            p = k
        else:
            out.append((s, p)); s = p = k
    out.append((s, p))
    return out

if __name__ == '__main__':
    for path in sys.argv[1:]:
        mem, hdr, c = parse(path)
        print(path.split('/')[-1], 'bytes=%d' % len(mem), 'hdr=%r' % [h.decode('latin1') for h in hdr], dict(c))
        for s, e in ranges(mem):
            print('   %04X-%04X  (%d)' % (s, e, e - s + 1))
