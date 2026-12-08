#!/usr/bin/env python3
"""The end credits picture "In Memoriam Roland" for the MSX2+ demo: SCREEN 12 (YJK), 256 x 212.

    python3 credits_picture.py <portrait.png> <out.yjk> [preview.png]

Also writes <out>-prompt.yjk, the 256 x 10 strip 'PRESS ANY KEY TO RESTART'.
The portrait photograph (its use agreed with the family) is not published; only the derived
YJK bitmap (out.yjk, 54,272 bytes) is. The picture: the portrait on a framed navy plane, the text beside it
("In Memoriam", "Roland", "RIP 2026", J. S. Bach's words "Alsdann vom Tod erwecke mich, dass meine Augen sehen
dich"), typeset in DejaVu (Bitstream Vera licence: free to use and embed) and drawn as part of the bitmap.

The conversion: every 4-pixel group gets the J and K that, with the best Y for each of its pixels, come closest
to the target colours (as the V9958 decodes them: R = Y + J, G = Y + K, B = (5Y - 2J - K) / 4); the error of
each decoded pixel is diffused to the right and to the line below (Floyd-Steinberg weights). Needs Pillow. MIT.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import vdp  # noqa: E402

W, H = 256, 212
PAR = 1.15                  # an MSX pixel (256 across the picture) is about 1.15 times as wide as tall
S = 4                       # the drawing's supersampling
FONTS = '/usr/share/fonts/truetype/dejavu/'


def compose(portrait_path):
    """The picture in square pixels (W * PAR wide), supersampled, then to the MSX grid."""
    cw, ch = round(W * PAR) * S, H * S
    img = Image.new('RGB', (cw, ch), (255, 255, 255))
    d = ImageDraw.Draw(img)
    sx = lambda x: round(x * PAR * S)  # noqa: E731   MSX x -> canvas x
    sy = lambda y: y * S  # noqa: E731

    def rect(x, y, w, h, rgb):
        d.rectangle([sx(x), sy(y), sx(x + w) - 1, sy(y + h) - 1], fill=rgb)

    # the navy plane, framed on two sides (left turquoise, bottom pale yellow)
    rect(12, 12, 132, 188, (12, 30, 70))
    rect(12, 12, 4, 188, (0, 188, 206))
    rect(12, 196, 132, 4, (255, 246, 170))
    # the portrait inside it
    px, py, pw, ph = 24, 22, 112, 166
    p = Image.open(portrait_path).convert('RGB')
    # the photograph's own white margins off
    box = Image.eval(p.convert('L'), lambda v: 255 if v < 240 else 0).getbbox()
    p = p.crop(box)
    sw, sh = p.size
    want = (pw * PAR) / ph                       # the crop's aspect in square pixels
    cw0 = min(sw, round(sh * want))
    ch0 = min(sh, round(cw0 / want))
    x0 = (sw - cw0) // 2
    crop = p.crop((x0, 0, x0 + cw0, ch0)).resize((sx(px + pw) - sx(px), sy(py + ph) - sy(py)), Image.LANCZOS)
    img.paste(crop, (sx(px), sy(py)))
    # a thin cadmium accent strip on the right
    rect(244, 12, 4, 188, (240, 195, 0))
    # the text
    ink = (20, 20, 28)
    serif = ImageFont.truetype(FONTS + 'DejaVuSerif.ttf', 10 * S)
    bold = ImageFont.truetype(FONTS + 'DejaVuSerif-Bold.ttf', 17 * S)
    italic = ImageFont.truetype(FONTS + 'DejaVuSerif-Italic.ttf', 8 * S)
    sans = ImageFont.truetype(FONTS + 'DejaVuSans.ttf', 8 * S)
    small = ImageFont.truetype(FONTS + 'DejaVuSans.ttf', 6 * S)
    tx = sx(154)
    d.text((tx, sy(30)), 'In Memoriam', font=serif, fill=ink)
    d.text((tx, sy(44)), 'Roland', font=bold, fill=ink)
    d.text((tx, sy(68)), 'RIP 2026', font=sans, fill=(90, 90, 100))
    y = 104
    for line in ('Alsdann vom Tod', 'erwecke mich,', 'dass meine Augen', 'sehen dich.'):
        d.text((tx, sy(y)), line, font=italic, fill=ink)
        y += 13
    d.text((tx, sy(y + 6)), 'J. S. Bach, BWV 245', font=small, fill=(90, 90, 100))
    return img.resize((W, H), Image.LANCZOS)


def prompt_strip():
    """'PRESS ANY KEY TO RESTART', a 256 x 10 strip for the bottom of the credits (lines 202-211)."""
    sh = 10
    img = Image.new('RGB', (round(W * PAR) * S, sh * S), (255, 255, 255))
    d = ImageDraw.Draw(img)
    f = ImageFont.truetype(FONTS + 'DejaVuSans.ttf', 7 * S)
    text = 'PRESS ANY KEY TO RESTART'
    tw = d.textlength(text, font=f)
    d.text(((img.width - tw) / 2, 1 * S), text, font=f, fill=(70, 70, 80))
    return img.resize((W, sh), Image.LANCZOS)


def to_yjk(img):
    """The YJK bytes (256 x height) and the decoded picture (rows of RGB)."""
    H = img.height
    px = [[list(img.getpixel((x, y))) for x in range(W)] for y in range(H)]
    tgt = [[[v * 31 / 255 for v in px[y][x]] for x in range(W)] for y in range(H)]   # 5-bit units
    out = bytearray(W * H)
    rows = []
    cl = lambda v: 0 if v < 0 else 31 if v > 31 else v  # noqa: E731

    def best_y(t, j, k):
        # minimise the error of (Y + J, Y + K, (5Y - 2J - K) >> 2) to t; the estimate, then its neighbours
        est = round(((t[0] - j) + (t[1] - k) + (t[2] * 4 + 2 * j + k) / 5) / 3)
        best = None
        for y in (est - 1, est, est + 1):
            if not 0 <= y <= 31:
                continue
            r, g, b = cl(y + j), cl(y + k), cl((5 * y - 2 * j - k) >> 2)
            e = (r - t[0]) ** 2 * 3 + (g - t[1]) ** 2 * 4 + (b - t[2]) ** 2 * 2
            if best is None or e < best[0]:
                best = (e, y, (r, g, b))
        return best

    for y in range(H):
        row = []
        for gx in range(0, W, 4):
            ts = [tgt[y][gx + i] for i in range(4)]
            mean = [sum(t[c] for t in ts) / 4 for c in range(3)]
            y0, j0, k0 = vdp.rgb_to_yjk(*(min(255, max(0, round(v * 255 / 31))) for v in mean))
            choice = None
            for j in range(max(-32, j0 - 2), min(31, j0 + 2) + 1):
                for k in range(max(-32, k0 - 2), min(31, k0 + 2) + 1):
                    res = [best_y(t, j, k) for t in ts]
                    if None in res:
                        continue
                    e = sum(r[0] for r in res)
                    if choice is None or e < choice[0]:
                        choice = (e, j, k, res)
            _, j, k, res = choice
            kk, jj = k & 63, j & 63
            lows = [kk & 7, kk >> 3, jj & 7, jj >> 3]
            for i in range(4):
                yv, rgb = res[i][1], res[i][2]
                out[y * W + gx + i] = (yv << 3) | lows[i]
                row.append(tuple(v * 255 // 31 for v in rgb))
                # Floyd-Steinberg: the error to the right and below
                err = [ts[i][c] - rgb[c] for c in range(3)]
                x = gx + i
                for dx, dy, wgt in ((1, 0, 7 / 16), (-1, 1, 3 / 16), (0, 1, 5 / 16), (1, 1, 1 / 16)):
                    xx, yy = x + dx, y + dy
                    if 0 <= xx < W and yy < H and (dy or xx >= gx + 4):
                        t = tgt[yy][xx]
                        for c in range(3):
                            t[c] += err[c] * wgt
        rows.append(row)
    return out, rows


if __name__ == '__main__':
    img = compose(sys.argv[1])
    data, rows = to_yjk(img)
    open(sys.argv[2], 'wb').write(bytes(data))
    pdata, prow = to_yjk(prompt_strip())
    open(sys.argv[2].replace('.yjk', '-prompt.yjk'), 'wb').write(bytes(pdata))
    if len(sys.argv) > 3:
        vdp.png(sys.argv[3], rows, scale=3)
    print(f'{sys.argv[2]}: {len(data)} bytes')
