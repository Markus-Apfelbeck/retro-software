"""xaver48.py: the network of CalcSim Chess ZX Spectrum 48K 2027 RC1, worked out from its published file alone.
Our own code. Form (xaver/engine/tools/net48.py, xaver/engine/src/xnet48.asm in the public repository): 16 sums a view, 768 rows of 16 signed bytes;
the board is turned left to right when the view's own king stands on the files e to h; one table of 49 products; value = (White's view - Black's) x 30/16."""
import sys, chess
class Net:
    def __init__(s, path):
        b = open(path, "rb").read(); s.n = n = b[0]; assert len(b) == 4 + n * (1 + 768 + 512)
        s.start = list(b[4:4 + n]); s.w = [x - 256 if x > 127 else x for x in b[4 + n:4 + 769 * n]]
        s.t = [b[4 + 769 * n + 256 * k:][:256] for k in range(2 * n)]
        prod = next(t for t in s.t if t[0] == 0); s.prod = list(prod[128:177]); s.sign = [1 if s.t[k][0] == 0 else -1 for k in range(n)]
    def row(s, piece, sq, view, turned):
        """the row of 16 weights of a man, seen from view (True: White)"""
        q = sq if view else sq ^ 56
        if turned: q ^= 7
        man = piece.piece_type - 1 + (0 if piece.color == view else 6)
        return s.w[(64 * man + q) * s.n:][:s.n]
    def turned(s, board, view): return chess.square_file(board.king(view)) > 3
    def sums(s, board, view):
        t = s.turned(board, view); v = [x - 128 for x in s.start]
        for sq, p in board.piece_map().items(): v = [a + b for a, b in zip(v, s.row(p, sq, view, t))]
        return v
    def view(s, sums): return sum(g * s.prod[min(max(x, 0), 48)] for x, g in zip(sums, s.sign))
    def value(s, board): return s.view(s.sums(board, True)) - s.view(s.sums(board, False))
def centipawns(units, scale=30): return units * scale // 16
if __name__ == "__main__":
    net = Net(sys.argv[1])
    for l in sys.stdin:
        b = chess.Board(l.strip()); print(net.value(b), centipawns(net.value(b)))
