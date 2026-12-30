"""bounds.py NET: how far the sums of the 48K's network could go by its weights alone. For each sum its start and the 32 largest (or most negative) weights,
as if any 32 rows could meet; then with the men that chess allows: a king a side, at most eight pawns or promoted men beside the first set, but still several men on one square.
If a bound lies inside -128 to 127, the sum is sure to stay in its byte. Our own code, MIT licence."""
import sys
from xaver48 import Net
net = Net(sys.argv[1]); inside = [0, 0]
def side(row, first, sign):
    """the most that knights, bishops, rooks, queens and pawns of one side can add; first: 0 mine, 6 theirs"""
    best = lambda man, squares: sorted((sign * row[64 * (first + man) + q] for q in squares), reverse=True)
    N, B, R, Q = (best(m, range(64)) for m in (1, 2, 3, 4)); P = [x for x in best(0, range(8, 56)) if x > 0]; top = -10 ** 9
    for n in range(11):
        for b in range(11):
            for r in range(11):
                for q in range(10):
                    promoted = max(0, n - 2) + max(0, b - 2) + max(0, r - 2) + max(0, q - 1)
                    if promoted <= 8: top = max(top, sum(N[:n]) + sum(B[:b]) + sum(R[:r]) + sum(Q[:q]) + sum(P[:8 - promoted]))
    return top
for k in range(net.n):
    row = [net.w[16 * r + k] for r in range(768)]; start = net.start[k] - 128; s = sorted(row)
    loose = start + sum(x for x in s[:32] if x < 0), start + sum(x for x in s[-32:] if x > 0)
    chess = [start + g * (side(row, 0, g) + side(row, 6, g) + max(g * row[5 * 64 + q] for q in range(64) if q % 8 < 4) + max(g * row[11 * 64 + q] for q in range(64))) for g in (-1, 1)]
    for i, (a, b) in enumerate((loose, chess)): inside[i] += a >= -128 and b <= 127
    print(f"sum {k + 1:2}: any 32 rows {loose[0]:5} to {loose[1]:4}, the men of chess {chess[0]:5} to {chess[1]:4}")
print(f"sure to stay in the byte: {inside[0]} and {inside[1]} of {net.n}")
