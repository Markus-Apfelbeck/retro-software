"""regis.py: dchess's board for the VT340 as ReGIS byte streams, the reference that ../regis.c is compared with.

The VT340 draws ReGIS with its own firmware; this module only writes the commands (VT330/VT340
Graphics Programming EK-VT3XX-GP-002, May 1988: chapters 3 Write control, 4 Position, 6 Curve/Fill,
7 Text, 8 Load, 2 Screen control). Nothing here is copied from another chess program; the piece
shapes are drawn below for this project.

Geometry. ReGIS addresses the VT340's 800 x 480 bitmap. Its pixels are not square: 800 x 480 on a
4:3 tube makes a pixel 1.25 times as tall as it is wide, so a square that looks square is 60 pixels
wide and 48 tall. The board is 8 x 60 = 480 by 8 x 48 = 384 pixels at (16, 48); the move list
uses the panel to its right.

Pieces. Each piece is a 24 x 20 pattern, cut into 3 x 2 ReGIS characters of 8 x 10 and loaded once
into alphabet 1 (GP ch. 8: three loadable alphabets of 96 characters). Text is drawn at unit cell
U[16,20] (each pattern pixel 2 x 2 screen pixels; GP p. 141: the width a multiple of 8, the height
of 5), so a piece is 48 x 40 pixels, centred in its square. A piece is two layers in overlay
writing (W(V), foreground only, GP p. 57): its body in the side's colour, then its outline and
inner lines in the contrasting colour. 6 kinds x 2 layers x 6 characters = 72 characters.

usage: python3 -I regis.py load|full FEN|move FEN UCI|movelist N > out.bin
"""
import sys

ESC = "\x1b"
REGIS_IN = ESC + "P0p"       # DCS 0 p: enter ReGIS (GP ch. 1)
REGIS_OUT = ESC + "\\"       # ST

SQ_W, SQ_H = 60, 48
BOARD_X, BOARD_Y = 16, 48
PIECE_W, PIECE_H = 48, 40

# Colour map (GP ch. 2, HLS: hue 0 blue, 120 red, 240 green). Entry 7 stays the text colour.
MAP = {
    0: "H0L8S0",      # background
    1: "H180L72S45",  # light square (a warm beige)
    2: "H150L38S50",  # dark square (brown)
    3: "H0L96S0",     # white pieces
    4: "H0L12S0",     # black pieces
    5: "H240L45S60",  # last-move marker (green)
    6: "H0L55S0",     # coordinates, frame
    7: "H0L82S0",     # text
}
LIGHT, DARK, WHITE_P, BLACK_P, MARK, FRAME, TEXT = 1, 2, 3, 4, 5, 6, 7

# 24 x 20 silhouettes: '#' body, 'o' an inner line drawn in the outline colour. The outline layer
# is every pixel next to the body (8 neighbours) plus the 'o' pixels.
ART = {
    "k": [
        "...........##...........",
        "..........####..........",
        "...........##...........",
        ".........######.........",
        "...###....####....###...",
        "..#####...####...#####..",
        ".#######.######.#######.",
        ".######################.",
        ".#####o####oo####o#####.",
        "..#####o##oooo##o#####..",
        "...#####o######o#####...",
        "....################....",
        ".....##############.....",
        ".....oooooooooooooo.....",
        ".....##############.....",
        "....################....",
        "...##################...",
        "...##################...",
        "........................",
        "........................",
    ],
    "q": [
        ".##........##........##.",
        ".##...##...##...##...##.",
        "..#...##...##...##...#..",
        "..##..##..####..##..##..",
        "..##..###.####.###..##..",
        "..###.############.###..",
        "...################.#...",
        "...##################...",
        "...##################...",
        "....################....",
        "....################....",
        ".....oooooooooooooo.....",
        ".....##############.....",
        "......############......",
        ".....##############.....",
        "....################....",
        "...##################...",
        "...##################...",
        "........................",
        "........................",
    ],
    "r": [
        "........................",
        "....###..####..###......",
        "....###..####..###......",
        "....##############......",
        "....##############......",
        ".....############.......",
        ".....oooooooooooo.......",
        "......##########........",
        "......##########........",
        "......##########........",
        "......##########........",
        "......##########........",
        "......##########........",
        ".....oooooooooooo.......",
        ".....############.......",
        "....##############......",
        "...################.....",
        "...################.....",
        "........................",
        "........................",
    ],
    "b": [
        "...........##...........",
        "..........####..........",
        "...........##...........",
        "..........####..........",
        ".........######.........",
        "........###o####........",
        ".......###o######.......",
        ".......##o#######.......",
        ".......##########.......",
        "........########........",
        ".........######.........",
        "........oooooooo........",
        ".........######.........",
        "........########........",
        ".......##########.......",
        "....################....",
        "...######......######...",
        "...#####........#####...",
        "........................",
        "........................",
    ],
    "n": [
        "..........#..#..........",
        ".........######.........",
        "........#########.......",
        ".......###o#######......",
        "......#############.....",
        ".....###############....",
        "....#######.########....",
        "...######....########...",
        "...#####.....########...",
        "....###.....#########...",
        "...........#########....",
        "..........##########....",
        ".........##########.....",
        "........###########.....",
        ".......############.....",
        "......oooooooooooooo....",
        "......##############....",
        ".....################...",
        ".....################...",
        "........................",
    ],
    "p": [
        "........................",
        "........................",
        "........................",
        "..........####..........",
        ".........######.........",
        "........########........",
        "........########........",
        ".........######.........",
        "..........####..........",
        ".........######.........",
        "..........####..........",
        "..........####..........",
        ".........######.........",
        "........########........",
        ".......##########.......",
        "......############......",
        ".....##############.....",
        ".....##############.....",
        "........................",
        "........................",
    ],
}

KINDS = "kqrbnp"


def layers(kind):
    art = ART[kind]
    assert len(art) == 20 and all(len(r) == 24 for r in art), kind
    body = [[c in "#o" for c in r] for r in art]
    fill = [[c == "#" for c in r] for r in art]
    line = [[False] * 24 for _ in range(20)]
    for y in range(20):
        for x in range(24):
            if art[y][x] == "o":
                line[y][x] = True
            elif not body[y][x]:
                line[y][x] = any(0 <= y + dy < 20 and 0 <= x + dx < 24 and body[y + dy][x + dx] for dy in (-1, 0, 1) for dx in (-1, 0, 1))
    return fill, line


def call_letters():
    """The call letters of alphabet 1: kind k (0-5), layer l (0 body, 1 line), cell c (0-5) ->
    one printable character; 72 of the 94 from '!' on, skipping the quotes ReGIS uses."""
    pool = [chr(c) for c in range(0x21, 0x7f) if chr(c) not in "'\""]
    return {(k, l, c): pool[(k * 2 + l) * 6 + c] for k in range(6) for l in range(2) for c in range(6)}


LETTERS = call_letters()


def load():
    """Alphabet 1 named CHESS, 72 cells (GP ch. 8: L"c"hexpairs, one pair per row, top first,
    the leftmost pixel the high bit)."""
    out = [REGIS_IN, 'L(A1"CHESS")']
    for k, kind in enumerate(KINDS):
        for l, grid in enumerate(layers(kind)):
            for c in range(6):
                cx, cy = c % 3, c // 3
                rows = []
                for y in range(10):
                    v = 0
                    for x in range(8):
                        if grid[cy * 10 + y][cx * 8 + x]:
                            v |= 0x80 >> x
                    rows.append("%02X" % v)
                out.append('"%s"%s' % (LETTERS[(k, l, c)], "".join(rows)))
    out.append(REGIS_OUT)
    return "".join(out)


def sq_xy(sq):
    """Square 0..63 (a1 = 0, h8 = 63) -> its upper-left pixel, white at the bottom."""
    f, r = sq % 8, sq // 8
    return BOARD_X + f * SQ_W, BOARD_Y + (7 - r) * SQ_H


def square(sq, mark=False):
    x, y = sq_xy(sq)
    colour = MARK if mark else (LIGHT if (sq % 8 + sq // 8) % 2 else DARK)
    return "W(I%d)P[%d,%d]F(V[+%d][,+%d][-%d][,-%d])" % (colour, x, y, SQ_W - 1, SQ_H - 1, SQ_W - 1, SQ_H - 1)


TEXT_SETUP = "T(A1,U[16,20],S[16,20])T[16,0]"


def piece(sq, p):
    """Piece p ('K'..'P' white, 'k'..'p' black) on square sq: the body, then the line layer."""
    k = KINDS.index(p.lower())
    white = p.isupper()
    x, y = sq_xy(sq)
    x += (SQ_W - PIECE_W) // 2
    y += (SQ_H - PIECE_H) // 2
    s = []
    for l, colour in ((0, WHITE_P if white else BLACK_P), (1, BLACK_P if white else WHITE_P)):
        top = "".join(LETTERS[(k, l, c)] for c in range(3))
        bot = "".join(LETTERS[(k, l, c)] for c in range(3, 6))
        s.append('W(I%d)P[%d,%d]T"%s"P[%d,%d]T"%s"' % (colour, x, y, top, x, y + 20, bot))
    return "".join(s)


def parse_fen(fen):
    board = [None] * 64
    rows = fen.split()[0].split("/")
    for i, row in enumerate(rows):
        r, f = 7 - i, 0
        for ch in row:
            if ch.isdigit():
                f += int(ch)
            else:
                board[r * 8 + f] = ch
                f += 1
    return board


def colour_map():
    return "S(M" + "".join("%d(A%s)" % (n, v) for n, v in MAP.items()) + ")"


def full(fen):
    b = parse_fen(fen)
    out = [REGIS_IN, colour_map(), "S(I0)S(E)"]
    # the board: one light fill, then the 32 dark squares
    out.append("W(I%d)P[%d,%d]F(V[+%d][,+%d][-%d][,-%d])" % (LIGHT, BOARD_X, BOARD_Y, 8 * SQ_W - 1, 8 * SQ_H - 1, 8 * SQ_W - 1, 8 * SQ_H - 1))
    for sq in range(64):
        if (sq % 8 + sq // 8) % 2 == 0:
            out.append(square(sq))
    # coordinates in the built-in alphabet, size 1
    out.append("W(I%d)T(A0,S1)" % FRAME)
    for f in range(8):
        out.append('P[%d,%d]T"%s"' % (BOARD_X + f * SQ_W + 26, BOARD_Y + 8 * SQ_H + 4, "abcdefgh"[f]))
    for r in range(8):
        out.append('P[%d,%d]T"%d"' % (BOARD_X + 8 * SQ_W + 6, BOARD_Y + (7 - r) * SQ_H + 14, r + 1))
    out.append(TEXT_SETUP)
    for sq in range(64):
        if b[sq]:
            out.append(piece(sq, b[sq]))
    out.append(REGIS_OUT)
    return "".join(out)


def sq_of(name):
    return (ord(name[0]) - 97) + 8 * (int(name[1]) - 1)


def move(fen, uci):
    """The update for a move on the board of `fen` (before the move): the squares it changes
    redrawn (from, to; the rook's two for castling; the taken pawn's for en passant), the moving
    piece on its new square, the from/to squares marked."""
    b = parse_fen(fen)
    fr, to = sq_of(uci[:2]), sq_of(uci[2:4])
    p = b[fr]
    changes = {fr: None, to: (uci[4].upper() if p.isupper() else uci[4]) if len(uci) > 4 else p}
    if p in "Kk" and abs(fr - to) == 2:
        rf, rt = (fr + 3, fr + 1) if to > fr else (fr - 4, fr - 1)
        changes[rf], changes[rt] = None, b[rf]
    if p in "Pp" and fr % 8 != to % 8 and b[to] is None:
        changes[to - 8 if p == "P" else to + 8] = None
    out = [REGIS_IN, TEXT_SETUP]
    for sq, q in changes.items():
        out.append(square(sq, mark=sq in (fr, to)))
        if q:
            out.append(piece(sq, q))
    out.append(REGIS_OUT)
    return "".join(out)


def movelist(n):
    """The panel's move list: n full moves in two columns, built-in alphabet at size 1."""
    out = [REGIS_IN, "W(I%d)T(A0,S1)" % TEXT]
    sample = ["e4", "e5", "Nf3", "Nc6", "Bb5", "a6", "Ba4", "Nf6", "O-O", "Be7", "Re1", "b5", "Bb3", "d6", "c3", "O-O", "h3", "Nb8", "d4", "Nbd7"]
    for i in range(n):
        w, bl = sample[(2 * i) % len(sample)], sample[(2 * i + 1) % len(sample)]
        out.append('P[%d,%d]T"%2d. %-6s %-6s"' % (560, 48 + 20 * i, i + 1, w, bl))
    out.append(REGIS_OUT)
    return "".join(out)


if __name__ == "__main__":
    cmd = sys.argv[1]
    s = {"load": lambda: load(), "full": lambda: full(sys.argv[2]), "move": lambda: move(sys.argv[2], sys.argv[3]), "movelist": lambda: movelist(int(sys.argv[2]))}[cmd]()
    sys.stdout.write(s)
