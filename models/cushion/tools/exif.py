import struct, sys
for path in sys.argv[1:]:
    b = open(path, 'rb').read()
    i = min(x for x in (b.find(b'MM\0*'), b.find(b'II*\0')) if x >= 0)
    t = b[i:]
    E = '<' if t[:2] == b'II' else '>'
    def ifd(off, out):
        n = struct.unpack_from(E + 'H', t, off)[0]
        for k in range(n):
            tag, typ, cnt, val = struct.unpack_from(E + 'HHI4s', t, off + 2 + 12 * k)
            sz = {1: 1, 2: 1, 3: 2, 4: 4, 5: 8, 7: 1, 9: 4, 10: 8}.get(typ, 1) * cnt
            data = val if sz <= 4 else t[struct.unpack(E + 'I', val)[0]:][:sz]
            if typ == 3: v = struct.unpack_from(E + 'H', data)[0]
            elif typ == 4: v = struct.unpack_from(E + 'I', data)[0]
            elif typ in (5, 10): a, c = struct.unpack_from(E + ('II' if typ == 5 else 'ii'), data); v = a / c if c else 0
            elif typ == 2: v = data.rstrip(b'\0').decode(errors='replace')
            else: v = data[:16]
            out[tag] = v
            if tag == 0x8769: ifd(v, out)
        return out
    o = ifd(struct.unpack_from(E + 'I', t, 4)[0], {})
    names = {0x920A: 'FocalLength', 0xA405: 'Focal35', 0xA434: 'Lens', 0x829D: 'FNumber', 0xA002: 'W', 0xA003: 'H', 0x0112: 'Orient', 0x9206: 'SubjDist'}
    print(path, {names[k]: o[k] for k in names if k in o})
