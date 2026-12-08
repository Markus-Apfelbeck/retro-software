"""Mock-ups (stills, not the demo) of the framed planes (project direction of 23 Nov 2026): each plane edged on
two sides by thin contrasting strips, white gaps, colours beyond the 16 by line dither (two colours on
alternate lines: a third colour at a distance, a fine horizontal stroke close up), and a fine line texture
in the large fields. Our own compositions in the demo's language (the three voices' panels, the stacked
fields, the slam's whole-screen plane, vertical and double-height stripes); inspiration only.

Every still obeys the multicolour bitmap: 160 x 200 double-wide pixels, per 4 x 8 cell at most three colours
over the background (white); the script checks it. Rendered with the Pepto palette, the display window in a
white border, at 2x.
    python3 tools/framed_mock.py <outdir>
"""
import os
import sys
from PIL import Image

PEPTO = [0x000000, 0xFFFFFF, 0x68372B, 0x70A4B2, 0x6F3D86, 0x588D43, 0x352879, 0xB8C76F,
         0x6F4F25, 0x433900, 0x9A6759, 0x444444, 0x6C6C6C, 0x9AD284, 0x6C5EB5, 0x959595]
BLACK, WHITE, RED, CYAN, PURPLE, GREEN, BLUE, YELLOW, ORANGE, BROWN, LRED, DGREY, GREY, LGREEN, LBLUE, LGREY = range(16)
W, H = 160, 200


class Canvas:
    def __init__(self):
        self.p = [[WHITE] * W for _ in range(H)]

    def rect(self, x0, y0, x1, y1, fill):
        """fill: a colour, or (a, b) for a line dither (a on even lines, b on odd), or (a, b, 'tex') for a
        texture: a with every fourth line b (a fine stroke)."""
        for y in range(max(0, y0), min(H, y1)):
            for x in range(max(0, x0), min(W, x1)):
                if isinstance(fill, int):
                    c = fill
                elif len(fill) == 2:
                    c = fill[y & 1]
                else:
                    c = fill[1] if y % 4 == 3 else fill[0]
                self.p[y][x] = c

    def framed(self, x0, y0, x1, y1, fill, strips, t=2, tv=4):
        """A plane with strips on two sides: strips = {'l': colour, 'b': colour} etc. (t pixels wide, double
        wide; tv lines high)."""
        self.rect(x0, y0, x1, y1, fill)
        for side, c in strips.items():
            if side == 'l': self.rect(x0, y0, x0 + t, y1, c)
            if side == 'r': self.rect(x1 - t, y0, x1, y1, c)
            if side == 't': self.rect(x0, y0, x1, y0 + tv, c)
            if side == 'b': self.rect(x0, y1 - tv, x1, y1, c)

    def check(self):
        bad = 0
        for cy in range(25):
            for cx in range(40):
                cols = {self.p[cy * 8 + j][cx * 4 + i] for j in range(8) for i in range(4)} - {WHITE}
                if len(cols) > 3:
                    bad += 1
        return bad

    def save(self, path):
        im = Image.new('RGB', (384, 272), (255, 255, 255))
        for y in range(H):
            for x in range(W):
                c = PEPTO[self.p[y][x]]
                rgb = ((c >> 16) & 255, (c >> 8) & 255, c & 255)
                im.putpixel((32 + 2 * x, 36 + y), rgb)
                im.putpixel((33 + 2 * x, 36 + y), rgb)
        im.resize((768, 544), Image.NEAREST).save(path)


def still_panels():
    """The opening's language: stacked fields behind, the three voices' panels in front, each plane edged
    on two sides; the fields mixed and textured."""
    c = Canvas()
    c.framed(0, 0, 160, 70, (BLUE, BLACK, 'tex'), {'b': YELLOW})                 # deep blue, stroked
    c.framed(0, 74, 160, 130, (YELLOW, ORANGE, 'tex'), {'t': LRED, 'b': BLUE})   # warm yellow
    c.framed(0, 134, 160, 200, (LRED, WHITE), {'t': CYAN})                       # pink: light red / white
    # the panels (bass, inner, lead): heights are the voices' pitches
    c.framed(12, 40, 52, 200, (CYAN, LBLUE), {'l': GREEN, 't': LGREEN})          # turquoise
    c.framed(60, 90, 100, 200, (RED, BLACK, 'tex'), {'r': ORANGE, 't': PURPLE})
    c.framed(108, 24, 148, 200, (GREEN, LGREEN), {'l': LRED, 't': WHITE})
    return c


def still_slam():
    """An acclamation: the whole screen one plane in a mixed colour, edged by strips at two screen edges,
    a second plane breaking in."""
    c = Canvas()
    c.framed(0, 0, 160, 200, (LRED, WHITE), {'l': RED, 'b': YELLOW}, t=4, tv=8)  # pink
    c.framed(92, 0, 160, 96, (LBLUE, CYAN), {'l': BLUE, 'b': GREEN}, t=2, tv=4)   # turquoise
    return c


def still_stripes():
    """The new forms in the same grid: long vertical stripes and double-height bands, each edged on two
    sides; the white gaps between them."""
    c = Canvas()
    cols = [(YELLOW, ORANGE, 'tex'), (BLUE, BLACK, 'tex'), (LRED, WHITE), (CYAN, LBLUE), (GREEN, LGREEN),
            (RED, BLACK, 'tex'), (PURPLE, LBLUE)]
    edges = [LRED, YELLOW, CYAN, PURPLE, RED, LGREEN, ORANGE]
    x = 0
    for i in range(7):                       # vertical stripes, 20 or 24 pixels (5 or 6 cells)
        w = 24 if i % 2 else 20
        c.framed(x, 0, x + w - 2, 104, cols[i], {'l' if i % 2 else 'r': edges[i], 'b': edges[(i + 3) % 7]})
        x += w
    c.framed(0, 108, 160, 152, (BLUE, BLACK, 'tex'), {'t': YELLOW, 'r': LRED}, t=4)   # a double-height band
    c.framed(0, 156, 96, 200, (YELLOW, ORANGE, 'tex'), {'t': RED, 'l': BLUE})
    c.framed(100, 156, 160, 200, (LRED, WHITE), {'t': GREEN, 'r': CYAN})
    return c


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for name, fn in [('1-panels', still_panels), ('2-slam', still_slam), ('3-stripes', still_stripes)]:
        c = fn()
        c.save(os.path.join(out, f'framed-{name}.png'))
        print(name, 'cells over three colours:', c.check())


if __name__ == '__main__':
    main()
