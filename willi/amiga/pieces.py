"""pieces.py: the six pieces of CalcSim Chess Amiga 500's drawn board, own drawings (MIT), 24 x 24.

A turned piece is given by its half-widths from the top row down (it is symmetric about the middle of the 24
columns); the knight is a polygon. Three masks come out of a shape: its body, its outline with the inner lines, and
the shade along its right side. Run in this directory (it needs Pillow), it writes pieces.h, which the program includes; with --preview FILE it
draws the pieces on their squares as well."""
import sys
from PIL import Image, ImageDraw
N = 24
def turned(top, widths):
    m = [[0] * N for _ in range(N)]
    for y, w in enumerate(widths, top):
        for x in range(12 - w, 12 + w): m[y][x] = 1
    return m
def poly(points, holes=()):
    k = 16; im = Image.new("L", (N * k, N * k)); d = ImageDraw.Draw(im)
    d.polygon([(x * k, y * k) for x, y in points], fill=255)
    im = im.resize((N, N), Image.BOX); return [[int(im.getpixel((x, y)) > 127) for x in range(N)] for y in range(N)]
def put(m, cells, v=1):
    for x, y in cells: m[y][x] = v
base = [7, 8, 8]
pawn = turned(5, [2, 3, 4, 4, 4, 3, 4, 5, 4, 2, 2, 3, 3, 4, 5] + base)
rook = turned(3, [8, 8, 8, 8, 6, 5, 5, 5, 5, 5, 5, 5, 5, 6, 6, 7, 8] + base[1:] + [])
for y in (3, 4): put(rook, [(x, y) for x in (7, 8, 15, 16)], 0)
bishop = turned(1, [1, 1, 2, 3, 4, 5, 5, 5, 5, 4, 3, 4, 5, 4, 3, 3, 4, 5, 6] + base)
queen = turned(9, [7, 7, 6, 6, 5, 5, 5, 6, 6, 6, 7] + base)
king = turned(6, [4, 7, 8, 8, 8, 8, 7, 7, 6, 5, 6, 6, 6, 7] + base)
# the queen's coronet: five points, each with a bead
for x, y in ((3, 4), (7, 2), (15, 2), (19, 4)):
    put(queen, [(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)])
put(queen, [(11, 1), (12, 1), (11, 2), (12, 2)])
for y in range(3, 9):
    t = y - 3
    for x in range(N):
        for a, b in ((4, 5.5), (7.5, 8.0), (11.5, 11.5), (15.5, 15.0), (19, 17.5)):
            c = a + (b - a) * t / 5
            if abs(x - c) <= 0.6 + t * 0.42 and (y >= 6 or a not in (4, 19)): queen[y][x] = 1
# the king's cross
put(king, [(x, y) for y in range(0, 7) for x in (11, 12)] + [(x, y) for y in (2, 3) for x in range(9, 15)])
knight = poly([(9.2, 1), (11, 3.2), (14.5, 4.2), (17.6, 7), (19.3, 11), (19.6, 15), (19.4, 19.1), (20, 21), (20, 23), (4, 23), (4, 21), (6, 19), (7.4, 16.4), (10.4, 13.6), (11.6, 11.4),
               (9.4, 11.8), (7.6, 13.4), (6, 14.2), (4, 13), (3.6, 11), (5.8, 7.8), (7.4, 4.6)])
SHAPES = {"pawn": pawn, "knight": knight, "bishop": bishop, "rook": rook, "queen": queen, "king": king}
row = lambda y, w: [(x, y) for x in range(12 - w, 12 + w)]
INNER = {  # the lines inside the outline: a collar, the foot, the mitre's slit, the horse's eye, mouth and mane
    "pawn": row(19, 4), "rook": row(7, 5) + row(17, 5), "queen": row(10, 5) + row(16, 5) + row(19, 6), "king": row(15, 4) + row(19, 6) + [(x, y) for y in range(7, 13) for x in (11, 12)],
    "bishop": row(19, 5) + row(13, 3) + [(13, 5), (13, 6), (12, 7), (12, 8), (11, 9)], "knight": [(8, 7), (9, 7), (5, 12), (6, 11)] + [(x, 20) for x in range(6, 18)] + [(14, 7), (15, 8), (16, 10), (16, 11), (16, 13), (16, 14)] }
def outline(m):
    g = lambda x, y: 0 <= x < N and 0 <= y < N and m[y][x]
    return [[int(m[y][x] and not (g(x - 1, y) and g(x + 1, y) and g(x, y - 1) and g(x, y + 1))) for x in range(N)] for y in range(N)]
def shade(m, o):
    s = [[0] * N for _ in range(N)]
    for y in range(N):
        inside = [x for x in range(12, N) if m[y][x] and not o[y][x]]
        run = [x for x in inside if x >= max(inside) - (1 if len(inside) > 3 else 0)] if inside else []
        for x in run: s[y][x] = 1
    return s
MASKS = {}
for n, m in SHAPES.items():
    o = outline(m); s = shade(m, o); put(o, INNER[n]); MASKS[n] = (m, o, s)
PAL = [(0x22, 0x33, 0x33), (0xff, 0xff, 0xee), (0xdd, 0xcc, 0xaa), (0x88, 0x99, 0x77), (0x11, 0x11, 0x11), (0xee, 0xcc, 0x55), (0x44, 0x44, 0x44), (0xbb, 0xbb, 0xaa)]
def piece(px, x0, y0, name, white):
    b, o, s = MASKS[name]
    for y in range(N):
        for x in range(N):
            if b[y][x]: px[x0 + x, y0 + y] = PAL[1 if white else 6]
            if s[y][x]: px[x0 + x, y0 + y] = PAL[7 if white else 4]
            if o[y][x]: px[x0 + x, y0 + y] = PAL[7 if not white and (x, y) in INNER[name] else 4]
def preview(path):
    im = Image.new("RGB", (6 * 28, 4 * 28)); px = im.load(); names = ["king", "queen", "rook", "bishop", "knight", "pawn"]
    for r in range(4):
        for f in range(6):
            for y in range(28):
                for x in range(28): px[28 * f + x, 28 * r + y] = PAL[3 if (r + f) & 1 else 2]
            piece(px, 28 * f + 2, 28 * r + 2, names[f], r < 2)
    im.resize((6 * 28 * 5, 4 * 28 * 5), Image.NEAREST).save(path)
if __name__ == "__main__":
    if sys.argv[1:2] == ["--preview"]: preview(sys.argv[2])
    with open("pieces.h", "w") as f:
        f.write("/* pieces.h -- the six pieces, 24 x 24; written by pieces.py. Own drawings, MIT. */\n")
        f.write("static const unsigned long piece_masks[6][4][24] = {  /* body, shade, edge, inner lines */\n")
        for n in ("pawn", "knight", "bishop", "rook", "queen", "king"):
            b, o, sh = MASKS[n]; inner = [[int(o[y][x] and (x, y) in INNER[n]) for x in range(N)] for y in range(N)]
            edge = [[int(o[y][x] and not inner[y][x]) for x in range(N)] for y in range(N)]
            f.write("  {  /* %s */\n" % n + ",\n".join("    { " + ", ".join("0x%08x" % (int("".join(map(str, r)), 2) << 8) for r in m) + " }" for m in (b, sh, edge, inner)) + "\n  },\n")
        f.write("};\n")
