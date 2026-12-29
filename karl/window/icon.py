#!/usr/bin/env python3
"""icon.py OUT.ico: the program's icon, 32 x 32 and 16 x 16 dots in the 16 colours of Windows: the white knight of shapes.def on four
squares of a board. Our own work, MIT licence."""
import re
import struct
import sys

SOURCE = open(__file__.replace("icon.py", "shapes.def")).read()
# the outline of the knight in 1/10000 of the square, drawn 1.17 times as large as on the board, so that it fills the icon
BODY = re.search(r"knight_lines\[\] = \{\s*BODY, \d+,([\d,\s]*)", SOURCE).group(1)
V = [(int(x) / 10000 - .5) * 1.17 + .5 for x in re.findall(r"\d+", BODY)]
KNIGHT = list(zip(V[0::2], V[1::2]))
# the first 16 colours of Windows, as red, green, blue; in place of its teal the green of the board's last move, for which a screen of 16
# colours takes the nearest it has
COLOURS = [(0, 0, 0), (128, 0, 0), (0, 128, 0), (128, 128, 0), (0, 0, 128), (128, 0, 128), (110, 127, 58), (128, 128, 128),
           (192, 192, 192), (255, 0, 0), (0, 255, 0), (255, 255, 0), (0, 0, 255), (255, 0, 255), (0, 255, 255), (255, 255, 255)]
BLACK, GREEN, SILVER, WHITE = 0, 6, 8, 15


def inside(polygon, x, y):
    odd = False
    for (ax, ay), (bx, by) in zip(polygon, polygon[1:] + polygon[:1]):
        if (ay > y) != (by > y) and x < ax + (y - ay) * (bx - ax) / (by - ay):
            odd = not odd
    return odd


def picture(size):
    def body(x, y):         # is more than half of the dot covered?
        at = [((x + (i + .5) / 4) / size, (y + (j + .5) / 4) / size) for i in range(4) for j in range(4)]
        return sum(inside(KNIGHT, *p) for p in at) > 7
    full = [[0 <= x < size and body(x, y) for x in range(size)] for y in range(size)]
    dots = [[GREEN if (2 * x // size + 2 * y // size) & 1 else SILVER for x in range(size)] for y in range(size)]
    for y in range(size):
        for x in range(size):
            near = [(x + i, y + j) for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))]
            if full[y][x]:
                dots[y][x] = WHITE if all(0 <= a < size and 0 <= b < size and full[b][a] for a, b in near) else BLACK
    e = size * 7 // 20, size * 13 // 40      # the eye
    dots[e[1]][e[0]] = BLACK
    return dots


def image(size):
    dots = picture(size)
    head = struct.pack("<IiiHHIIiiII", 40, size, 2 * size, 1, 4, 0, 0, 0, 0, 0, 0)
    head += b"".join(struct.pack("BBBB", b, g, r, 0) for r, g, b in COLOURS)
    rows = b"".join(bytes(row[x] << 4 | row[x + 1] for x in range(0, size, 2)) for row in reversed(dots))
    return head + rows + bytes((size + 31) // 32 * 4 * size)        # no dot is transparent


parts, at = [(s, image(s)) for s in (32, 16)], 6 + 2 * 16
with open(sys.argv[1], "wb") as out:
    out.write(struct.pack("<HHH", 0, 1, len(parts)))
    for size, data in parts:
        out.write(struct.pack("<BBBBHHII", size, size, 16, 0, 1, 4, len(data), at))
        at += len(data)
    for _, data in parts:
        out.write(data)
