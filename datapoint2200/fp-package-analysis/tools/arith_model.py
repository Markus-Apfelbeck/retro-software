"""arith_model.py: bit-exact models of the package's ADD, SUB, MUL and DIV (stored mode), fitted to and
checked against the original running on chip-i8008: 60,000 of 60,000 random cases identical, including powers of two.
Usage: arith_model.py ORACLE-OUTPUT (lines "OP x y | result-hex ..." as the dpfp-harness oracle writes them)."""
import math, sys
def enc(x):
    if x == 0: return (-128, 0)
    e = math.frexp(abs(x))[1]; m = round(x / 2.0**e * (1 << 31))
    if m == -(1 << 30): m = -(1 << 31); e -= 1
    return (e, m)
def norm(e, m):
    if m == 0: return (-128, 0)
    while not ((m >= 1 << 30) or (m < -(1 << 30))):   # bits 31,30 equal -> shift left
        m <<= 1; e -= 1
    return (e, m)
def round24(e, m, negconst=-1):
    """R24 as the original does it: drop the guard byte (floor), add +1 / -1 unit when it was >= 80h;
    an overflow shifts right one place (exponent + 1) and rounds AGAIN."""
    while True:
        if m == 0: return (-128, 0)
        g = m & 0xff; m &= ~0xff
        if g >= 0x80: m += (1 << 8) if m >= 0 else (negconst << 8)
        if -(1 << 31) <= m < (1 << 31): return norm(e, m)
        m >>= 1; e += 1
def add(a, b):
    (ea, ma), (eb, mb) = a, b
    if ma == 0: return b
    if mb == 0: return a
    if ea < eb: (ea, ma), (eb, mb) = (eb, mb), (ea, ma)
    d = ea - eb
    if d >= 26: return round24(*norm(ea, ma))
    mb = mb >> d if d < 32 else (0 if mb >= 0 else -1)
    s = ma + mb; e = ea
    if s >= 1 << 31 or s < -(1 << 31): s >>= 1; e += 1
    return round24(*norm(e, s))
def negn(e, m):
    """NEGX: two's complement negate, then normalise (an overflow of -(-1.0) becomes +0.5 with exponent + 1)."""
    m = -m
    if m >= 1 << 31: return (e + 1, m >> 1)
    return norm(e, m)
def mul(a, b):
    """MUL as the original does it: make the multiplier positive (negating both, with NEGX's
    normalisation), then shift-and-add over the multiplier's bytes from the lowest, LSB first;
    while byte k is processed only the top k+1 bytes of the multiplicand are added; halve
    (floor) after every bit; the doubled sum is the product. Then normalise and R24."""
    (ea, ma), (eb, mb) = a, b
    if ma == 0 or mb == 0: return (-128, 0)
    if mb < 0:
        ea, ma = negn(ea, ma); eb, mb = negn(eb, mb)
    A, B = ma, mb & 0xffffffff
    acc = 0
    for byte in range(4):
        bb = (B >> (8 * byte)) & 0xff
        part = (A >> (8 * (3 - byte))) << (8 * (3 - byte))
        for bit in range(8):
            if (bb >> bit) & 1: acc += part
            acc >>= 1
    return round24(*norm(ea + eb, acc * 2))
def hx(t):
    e, m = t; return '%02x%08x' % (e & 0xff, m & 0xffffffff)
def s32(x):
    x &= 0xffffffff
    return x - (1 << 32) if x & (1 << 31) else x
def div(a, b):
    """Restoring division as the original does it (pinned from the code and the oracle)."""
    (ea, ma), (eb, mb) = a, b
    if mb == 0: return None
    if ma == 0: return (-128, 0)
    # dividend: arithmetic shift right by one over the three high mantissa bytes (bit 8 is lost), low byte kept
    hi = (ma >> 8) & 0xffffff
    hi = (hi >> 1) | (hi & 0x800000)
    R = s32((hi << 8) | (ma & 0xff))
    D = -mb if (ma < 0) == (mb < 0) else mb
    sgn = ma < 0
    q = 0
    for i in range(32):
        w = 4 - i // 8                                  # active width in bytes shrinks 4, 3, 2, 1
        mask = (0xffffffff << (8 * (4 - w))) & 0xffffffff
        R = s32(R & mask); Dw = s32(D & mask)
        T = s32(R + Dw)
        if (T < 0) == sgn:
            q = (q << 1) | 1; R = s32(T << 1)
        else:
            q <<= 1; R = s32(R << 1)
    Q = s32(q)
    e = ea - eb + 1
    if (ma < 0) != (mb < 0): Q = s32(-Q)
    return round24(*norm(e, Q))

if __name__ == '__main__':
    import collections
    bad = collections.Counter(); tot = collections.Counter(); ex = {}
    for line in open(sys.argv[1]):
        l, r, st = [x.strip() for x in line.split('|')]
        op, x, y = l.split(); got = r.split()[0]
        a, b = enc(float(x)), enc(float(y))
        if op == 'ADD': w = add(a, b)
        elif op == 'SUB': w = add(a, negn(*b)) if b[1] else a
        elif op == 'DIV': w = div(a, b)
        elif op == 'MUL': w = mul(a, b)
        else: continue
        tot[op] += 1
        if hx(w) != got: bad[op] += 1; ex.setdefault(op, (l, got, hx(w)))
    print(dict(tot), dict(bad)); print(ex)
