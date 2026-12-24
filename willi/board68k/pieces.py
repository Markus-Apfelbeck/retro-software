"""pieces.py: the six pieces of the drawn board of 640 x 480, own drawings (MIT), 48 x 48.

A turned piece is given by its half-widths at some heights, joined by a smooth curve (it is symmetric about the
middle); the knight is an outline of its own. Each shape is drawn sixteen times as large and brought down to its
48 x 48 pixels, which gives six masks: the rim (pixels of the edge that the shape covers in part), the body, a light
along its left side, a shade along its right side, the edge, and the lines inside.

Run in this directory (it needs Pillow), it writes pieces.h, which the program includes; with --preview FILE it draws
the pieces on their squares as well. Our own code, MIT licence."""
import re
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter

N, K = 48, 16
AXIS = 24.0
EDGE = 1.5                                      # the edge's width in pixels


def curve(points):
    """Half-widths at every 1/K pixel from (height, half-width) points: monotone cubics between them; a height given
    twice is a step."""
    out = {}
    runs, run = [], [points[0]]
    for a, b in zip(points, points[1:]):
        if a[0] == b[0]:
            runs.append(run)
            run = []
        run.append(b)
    for run in runs + [run]:
        h = [b[0] - a[0] for a, b in zip(run, run[1:])]
        d = [(b[1] - a[1]) / (b[0] - a[0]) for a, b in zip(run, run[1:])]
        m = [d[0]] + [0 if d[i] * d[i + 1] <= 0 else 2 / (1 / d[i] + 1 / d[i + 1]) for i in range(len(d) - 1)] + [d[-1]]
        for i in range(len(d)):
            for k in range(int(run[i][0] * K), int(run[i + 1][0] * K) + 1):
                t = (k / K - run[i][0]) / h[i]
                out[k] = ((1 + 2 * t) * (1 - t) ** 2 * run[i][1] + t * (1 - t) ** 2 * h[i] * m[i]
                          + t * t * (3 - 2 * t) * run[i + 1][1] + t * t * (t - 1) * h[i] * m[i + 1])
    return out


class Shape:
    def __init__(self):
        self.big = Image.new("L", (N * K, N * K))
        self.lines = Image.new("L", (N * K, N * K))
        self.d, self.l = ImageDraw.Draw(self.big), ImageDraw.Draw(self.lines)

    def turned(self, points):
        for y, w in curve(points).items():
            self.d.line([(AXIS - w) * K, y, (AXIS + w) * K, y], fill=255)
        return self

    def disc(self, x, y, r):
        self.d.ellipse([(x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K], fill=255)
        return self

    def poly(self, points, fill=255):
        self.d.polygon([(x * K, y * K) for x, y in points], fill=fill)
        return self

    def across(self, y, w, width=1.1):
        self.l.line([(AXIS - w) * K, y * K, (AXIS + w) * K, y * K], fill=255, width=int(width * K))
        return self

    def line(self, *points, width=1.3):
        self.l.line([(x * K, y * K) for x, y in points], fill=255, width=int(width * K), joint="curve")
        return self

    def dot(self, x, y, r):
        self.l.ellipse([(x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K], fill=255)
        return self


def smooth(points, steps=12):
    """A closed outline through the points (Catmull-Rom); a point given twice is a corner."""
    n, out = len(points), []
    for i in range(n):
        p0, p1, p2, p3 = (points[(i + k) % n] for k in (-1, 0, 1, 2))
        for s in range(steps):
            t = s / steps
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                                    + (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(p0, p1, p2, p3)))
    return out


FOOT = [(38.5, 11), (40.5, 13.4), (40.5, 14.8), (44.6, 15.4)]


def shapes():
    pawn = Shape().turned([(19, 6.6), (21, 6.8), (21, 3.6), (28, 4.8), (35, 7.6)] + [(38, 10)] + FOOT).disc(24, 13.4, 6.6)
    pawn.across(38.6, 9.8).across(21.4, 4.6, 0.8)

    rook = Shape().turned([(5.5, 13.2), (13.4, 13.2), (16.6, 9.4), (17, 9.2), (31, 10), (35, 12)] + FOOT)
    for x in (17.2, 30.8):
        rook.poly([(x - 2.3, 4), (x + 2.3, 4), (x + 2.3, 9.4), (x - 2.3, 9.4)], 0)
    rook.across(14, 11.4).across(34.8, 10.6).across(17.6, 8.2, 0.8)

    bishop = Shape().turned([(5.4, 1.4), (9, 4.2), (14, 7.8), (18.4, 8.4), (22.6, 5.6), (24.4, 4.6), (24.4, 7.6),
                             (26.6, 7.6), (26.6, 4.4), (32, 5.6), (36, 8.6)] + FOOT).disc(24, 4.4, 2.5)
    bishop.line((26.2, 9.4), (22.6, 16.6), width=1.5).across(24.6, 4.4, 0.9).across(26.7, 4.4, 0.9).across(38, 10)

    queen = Shape().poly([(6.6, 10.4), (13.4, 20.6), (14.6, 7.8), (20.6, 19.4), (24, 6), (27.4, 19.4), (33.4, 7.8),
                          (34.6, 20.6), (41.4, 10.4), (35.8, 29), (12.2, 29)])
    queen.turned([(27, 11.9), (31, 10.4), (33.6, 10.2), (36.6, 12)] + FOOT)
    for x, y in ((6.4, 9.4), (14.6, 6.8), (24, 4.8), (33.4, 6.8), (41.6, 9.4)):
        queen.disc(x, y, 2.5)
    queen.line((13, 28.2), (18, 26.8), (24, 26.3), (30, 26.8), (35, 28.2), width=1.1).across(32, 9.4).across(37, 10.8)

    king = Shape().poly([(22.4, 1.6), (25.6, 1.6), (25.6, 13), (22.4, 13)]).poly([(18.6, 4.6), (29.4, 4.6), (29.4, 7.8), (18.6, 7.8)])
    king.poly(smooth([(24, 13.4), (24, 13.4), (28.6, 10.6), (35, 11), (39.4, 15), (39.6, 20.4), (36.4, 26), (35, 30), (35, 30),
                      (13, 30), (13, 30), (11.6, 26), (8.4, 20.4), (8.6, 15), (13, 11), (19.4, 10.6)]))
    king.turned([(29, 11.2), (32, 10.4), (34, 10.4), (37, 12)] + FOOT)
    king.line((24, 14), (24, 27.4)).line((13.6, 28.6), (18, 27.4), (24, 27), (30, 27.4), (34.4, 28.6), width=1.1)
    king.line((24, 26.6), (18.4, 25), (13.4, 20.6), (12.6, 17), (15, 14.8), (19.4, 14.8), (22.6, 17.4), (24, 20), width=1)
    king.line((24, 26.6), (29.6, 25), (34.6, 20.6), (35.4, 17), (33, 14.8), (28.6, 14.8), (25.4, 17.4), (24, 20), width=1)
    king.across(32.4, 9.6).across(37.2, 10.8)

    knight = Shape().poly(smooth([(17.6, 3.4), (17.6, 3.4), (22, 8), (28, 10), (34, 14.6), (37.6, 22), (38.2, 30), (37.6, 39), (37.6, 39),
                                  (12.4, 39), (12.4, 39), (13.4, 34.4), (17.6, 29.6), (22, 25.4), (23.4, 21.4), (23.4, 21.4),
                                  (19, 22.4), (15.6, 25.6), (12.6, 27.8), (8.8, 27.4), (6.8, 24), (7.8, 20.4), (11.8, 14.6), (14.4, 9.4)]))
    knight.turned([(38, 13), (39.4, 13.4)] + FOOT[1:])
    knight.dot(16.6, 14, 1.25).dot(9.9, 23.6, 0.8).line((10.6, 26), (13.4, 24.4), width=1)
    knight.line((23.6, 12), (29, 15.4), (32.6, 21.4), (33.8, 28), (33.6, 36), width=1.1).across(38.8, 11.6)
    return {"pawn": pawn, "knight": knight, "bishop": bishop, "rook": rook, "queen": queen, "king": king}


def small(big):
    """The share of each of the 48 x 48 pixels that is covered, 0 to 255."""
    im = big.resize((N, N), Image.BOX)
    return [[im.getpixel((x, y)) for x in range(N)] for y in range(N)]


def masks(shape):
    inner = shape.big
    for _ in range(3):                          # the shape without its edge
        inner = inner.filter(ImageFilter.MinFilter(2 * round(EDGE * K / 3) + 1))
    over, inside = small(shape.big), small(inner)
    lines = small(ImageChops.multiply(shape.lines, inner))
    full = [[int(v >= 176) for v in r] for r in over]
    rim = [[int(64 <= v < 176) for v in r] for r in over]
    edge = [[int(full[y][x] and inside[y][x] < 128) for x in range(N)] for y in range(N)]
    line = [[int(full[y][x] and not edge[y][x] and lines[y][x] >= 120) for x in range(N)] for y in range(N)]
    shine, shade = ([[0] * N for _ in range(N)] for _ in range(2))
    for y in range(N):
        row = [x for x in range(N) if full[y][x] and not edge[y][x]]
        if len(row) < 5:
            continue
        w = max(1, round(len(row) * 0.16))
        for x in row:
            shine[y][x] = int(row[0] + 1 <= x < row[0] + 1 + w)
            shade[y][x] = int(x > row[-1] - round(len(row) * 0.24))
    return [rim, full, shine, shade, edge, line]


ORDER = ("pawn", "knight", "bishop", "rook", "queen", "king")


def preview(path, made):
    text = open("view.h").read()
    text = text[text.index("VIEW_COLOURS"):]
    colours = [tuple(map(int, t)) for t in re.findall(r"\{ (\d+), (\d+), (\d+) \}", text[:text.index("int screen_open")])]
    white, black = (None, 8, 1, 7, 4, 4), (None, 6, 9, 4, 4, 7)      # view.c, draw_piece()
    im = Image.new("RGB", (6 * 54, 4 * 54))
    for r in range(4):
        for f, name in enumerate(ORDER):
            dark = (r + f) & 1
            im.paste(colours[3 if dark else 2], (54 * f, 54 * r, 54 * f + 54, 54 * r + 54))
            for i, m in enumerate(made[name]):
                ink = (11 if dark else 10) if i == 0 else (white if r < 2 else black)[i]
                for y in range(N):
                    for x in range(N):
                        if m[y][x]:
                            im.putpixel((54 * f + 3 + x, 54 * r + 3 + y), colours[ink])
    im.resize((im.width * 3, im.height * 3), Image.NEAREST).save(path)


def main():
    made = {name: masks(s) for name, s in shapes().items()}
    if sys.argv[1:2] == ["--preview"]:
        preview(sys.argv[2], made)
    with open("pieces.h", "w") as f:
        f.write("/* pieces.h -- the six pieces, 48 x 48; written by pieces.py. Own drawings, MIT. */\n")
        f.write("static const unsigned short piece_masks[6][6][48][3] = {  /* rim, body, light, shade, edge, lines */\n")
        for name in ORDER:
            f.write("  {  /* %s */\n" % name)
            for m in made[name]:
                rows = ["{ " + ", ".join("0x%04x" % int("".join(map(str, r[i:i + 16])), 2) for i in (0, 16, 32)) + " }" for r in m]
                f.write("    { " + ",\n      ".join(", ".join(rows[i:i + 4]) for i in range(0, N, 4)) + " },\n")
            f.write("  },\n")
        f.write("};\n")


if __name__ == "__main__":
    main()
