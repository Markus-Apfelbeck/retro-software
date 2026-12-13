"""perft.py: an independent perft in pure Python (0x88 board), written apart from the 6510 engine, to check the
expected leaf counts of tests/positions/perft.txt without an emulator.

usage: perft.py FEN DEPTH        prints the number of leaf nodes
       perft.py check FILE       checks every "name|fen|depth|expected" line; exit status 1 on any difference"""
import sys
N, K = (-16, 16, -1, 1), ()
DIRS = {'n': (-33, -31, -18, -14, 14, 18, 31, 33), 'b': (-17, -15, 15, 17), 'r': (-16, -1, 1, 16),
        'q': (-17, -16, -15, -1, 1, 15, 16, 17), 'k': (-17, -16, -15, -1, 1, 15, 16, 17)}
def parse(fen):
    f = fen.split(); b = {}
    for r, row in enumerate(f[0].split('/')):
        c = 0
        for ch in row:
            if ch.isdigit(): c += int(ch)
            else: b[(7 - r) * 16 + c] = ch; c += 1
    ep = -1 if f[3] == '-' else (int(f[3][1]) - 1) * 16 + ord(f[3][0]) - 97
    return b, f[1] == 'w', f[2], ep
def white(p): return p.isupper()
def attacked(b, sq, by_white):
    for d in DIRS['n']:
        p = b.get(sq + d)
        if p and white(p) == by_white and p.lower() == 'n' and not (sq + d) & 0x88: return True
    for d in DIRS['k']:
        p = b.get(sq + d)
        if p and white(p) == by_white and p.lower() == 'k': return True
    for d in (-17, -15) if by_white else (15, 17):
        p = b.get(sq + d)
        if p and white(p) == by_white and p.lower() == 'p': return True
    for ds, kinds in ((DIRS['b'], 'bq'), (DIRS['r'], 'rq')):
        for d in ds:
            t = sq + d
            while not t & 0x88:
                p = b.get(t)
                if p:
                    if white(p) == by_white and p.lower() in kinds: return True
                    break
                t += d
    return False
def moves(pos):
    b, w, cr, ep = pos; out = []
    for sq, p in list(b.items()):
        if white(p) != w: continue
        k = p.lower()
        if k == 'p':
            fw = 16 if w else -16; start = 1 if w else 6; last = 7 if w else 0
            t = sq + fw
            if not t & 0x88 and t not in b:
                out += [(sq, t, q) for q in ('qrbn' if t >> 4 == last else '-')]
                if sq >> 4 == start and t + fw not in b: out.append((sq, t + fw, '-'))
            for d in (fw - 1, fw + 1):
                t = sq + d
                if t & 0x88: continue
                if (t in b and white(b[t]) != w): out += [(sq, t, q) for q in ('qrbn' if t >> 4 == last else '-')]
                elif t == ep: out.append((sq, t, 'e'))
        else:
            for d in DIRS[k]:
                t = sq + d
                while not t & 0x88:
                    if t in b:
                        if white(b[t]) != w: out.append((sq, t, '-'))
                        break
                    out.append((sq, t, '-'))
                    if k in 'nk': break
                    t += d
            if k == 'k':
                r = 0 if w else 0x70
                if sq == r + 4 and not attacked(b, sq, not w):
                    if ('K' if w else 'k') in cr and r + 5 not in b and r + 6 not in b and not attacked(b, r + 5, not w):
                        out.append((sq, r + 6, 'c'))
                    if ('Q' if w else 'q') in cr and all(r + i not in b for i in (1, 2, 3)) and not attacked(b, r + 3, not w):
                        out.append((sq, r + 2, 'c'))
    return out
def play(pos, m):
    b, w, cr, ep = pos; b = dict(b); f, t, x = m; p = b.pop(f); nep = -1
    if x == 'e': b.pop(t + (-16 if w else 16))
    if x == 'c':
        r = t & 0x70
        if t & 7 == 6: b[r + 5] = b.pop(r + 7)
        else: b[r + 3] = b.pop(r)
    if p.lower() == 'p' and abs(t - f) == 32: nep = (f + t) // 2
    b[t] = (x.upper() if w else x) if x in 'qrbn' else p
    for sq, c in ((4, 'KQ'), (0, 'Q'), (7, 'K'), (0x74, 'kq'), (0x70, 'q'), (0x77, 'k')):
        if f == sq or t == sq: cr = ''.join(ch for ch in cr if ch not in c)
    return b, not w, cr, nep
def perft(pos, d):
    if d == 0: return 1
    n = 0
    for m in moves(pos):
        q = play(pos, m)
        ksq = next(s for s, p in q[0].items() if p == ('K' if pos[1] else 'k'))
        if attacked(q[0], ksq, q[1]): continue
        n += perft(q, d - 1)
    return n
def check(path):
    bad = 0
    for line in open(path):
        if not line.strip() or line.startswith('#'):
            continue
        name, fen, depth, want = line.rstrip('\n').split('|')
        got = perft(parse(fen), int(depth))
        bad += got != int(want)
        print(f"{'ok  ' if got == int(want) else 'DIFF'} {name:34} d{depth} {got:>9} (expected {want})")
    return 1 if bad else 0
if __name__ == '__main__':
    if sys.argv[1] == 'check':
        sys.exit(check(sys.argv[2]))
    print(perft(parse(sys.argv[1]), int(sys.argv[2])))
