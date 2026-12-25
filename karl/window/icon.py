#!/usr/bin/env python3
"""icon.py OUT.ico: the program's icon, 32 x 32 and 16 x 16 dots in the 16 colours of Windows: the white knight of pieces.c on four
squares of a board. Our own work, MIT licence."""
import re
import struct
import sys

SOURCE = open(__file__.replace("icon.py", "pieces.c")).read()
NUMBERS = re.search(r"knight\[\] = \{\s*POLYGON_, 28,([^F]*)FOOT", SOURCE).group(1)
V = [int(x) for x in re.findall(r"\d+", NUMBERS)]
HEAD = list(zip(V[0::2], V[1::2]))
FOOT = [(35, 192), (35, 166), (50, 166), (62, 146), (138, 146), (150, 166), (165, 166), (165, 192)]
# the first 16 colours of Windows, as red, green, blue
COLOURS = [(0, 0, 0), (128, 0, 0), (0, 128, 0), (128, 128, 0), (0, 0, 128), (128, 0, 128), (0, 128, 128), (128, 128, 128),
           (192, 192, 192), (255, 0, 0), (0, 255, 0), (255, 255, 0), (0, 0, 255), (255, 0, 255), (0, 255, 255), (255, 255, 255)]
BLACK, TEAL, SILVER, WHITE = 0, 6, 8, 15


def inside(polygon, x, y):
    odd = False
    for (ax, ay), (bx, by) in zip(polygon, polygon[1:] + polygon[:1]):
        if (ay > y) != (by > y) and x < ax + (y - ay) * (bx - ax) / (by - ay):
            odd = not odd
    return odd


def picture(size):
    def body(x, y):         # is more than half of the dot covered?
        at = [((x + (i + .5) / 4) * 200 / size, (y + (j + .5) / 4) * 200 / size) for i in range(4) for j in range(4)]
        return sum(inside(HEAD, *p) or inside(FOOT, *p) for p in at) > 7
    full = [[0 <= x < size and body(x, y) for x in range(size)] for y in range(size)]
    dots = [[TEAL if (2 * x // size + 2 * y // size) & 1 else SILVER for x in range(size)] for y in range(size)]
    for y in range(size):
        for x in range(size):
            near = [(x + i, y + j) for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))]
            if full[y][x]:
                dots[y][x] = WHITE if all(0 <= a < size and 0 <= b < size and full[b][a] for a, b in near) else BLACK
    e = size * 9 // 20, size * 6 // 20      # the eye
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
