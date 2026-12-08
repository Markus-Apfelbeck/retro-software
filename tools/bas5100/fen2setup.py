"""FEN -> the 5100 chess program's set-up input lines (command 6): 8 ranks of 2 characters per square, then
side, castling rights (WK WQ BK BQ as 1/0) and the en passant square as file-rank digits (or 0)."""
import sys
def setup(fen):
    f = fen.split()
    out = []
    for rank in f[0].split('/'):
        s = ''
        for ch in rank:
            if ch.isdigit():
                s += '--' * int(ch)
            else:
                s += ('W' if ch.isupper() else 'B') + ch.upper()
        out.append("'" + s + "'")
    side = '1' if f[1] == 'w' else '-1'
    cr = f[2]
    rights = ','.join('1' if c in cr else '0' for c in 'KQkq')
    ep = '0' if f[3] == '-' else str('abcdefgh'.index(f[3][0]) + 1) + f[3][1]
    out.append(f"{side},{rights},{ep}")
    return out
if __name__ == '__main__':
    print("\n".join(setup(sys.argv[1])))
