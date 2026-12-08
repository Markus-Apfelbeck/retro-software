"""The end credits' portrait ("In Memoriam Roland", project decision 23 Nov 2026): a photograph converted to a C64
hires bitmap in the grey ramp (black, dark grey, grey, light grey, white). Each 8 x 8 cell chooses the two
greys that render it best (error diffusion inside the pair); the photograph is scaled to the PAL pixel
aspect. The photograph (used with the family's agreement) is not published: only the bitmap this writes.

    python3 tools/portrait.py <photo> <out.asm> [preview.png] [--ordered] [--cells WxH]
"""
import sys
from PIL import Image, ImageOps, ImageEnhance

PEPTO = [0x000000, 0xFFFFFF, 0x68372B, 0x70A4B2, 0x6F3D86, 0x588D43, 0x352879, 0xB8C76F,
         0x6F4F25, 0x433900, 0x9A6759, 0x444444, 0x6C6C6C, 0x9AD284, 0x6C5EB5, 0x959595]
RAMP = [0, 11, 12, 15, 1]                      # black, dark grey, grey, light grey, white
LUMA = {c: (PEPTO[c] >> 16) & 255 for c in RAMP}   # the greys: R = G = B
ASPECT = 0.9365                                # a PAL hires pixel's width / height
BAYER4 = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def load(path, cw, ch):
    im = Image.open(path).convert('RGBA')
    bg = Image.new('RGBA', im.size, (255, 255, 255, 255))
    im = Image.alpha_composite(bg, im).convert('L')
    im = im.crop(ImageOps.invert(im).getbbox())          # the photograph without its white margin
    w, h = cw * 8, ch * 8
    # cover the cell area at the PAL aspect (crop the photograph's longer side, centred, a little high)
    phys_w = w * ASPECT
    sx, sy = im.size
    scale = max(phys_w / sx, h / sy)
    nw, nh = int(round(sx * scale / ASPECT)), int(round(sy * scale))
    im = im.resize((nw, nh), Image.LANCZOS)
    x0, y0 = (nw - w) // 2, max(0, int((nh - h) * 0.3))
    im = im.crop((x0, y0, x0 + w, y0 + h))
    im = ImageEnhance.Contrast(im).enhance(1.2)
    from PIL import ImageFilter
    im = im.filter(ImageFilter.UnsharpMask(radius=1.2, percent=60, threshold=2))
    im = im.point(lambda v: 255 if v > 226 else v)        # the light background clean white
    return im


def convert(im, cw, ch, ordered=False):
    """Per cell the pair of greys that brackets its tones (the 10th and 90th percentile, slightly smoothed);
    then one error diffusion over the whole picture, each pixel the nearer grey of its own cell's pair, so
    the tone runs on across the cells' edges (no blocks)."""
    W, H = cw * 8, ch * 8
    px = [[float(im.getpixel((x, y))) for x in range(W)] for y in range(H)]
    # the pair of each cell (project decision 23 Nov 2026: no cell edges on smooth skin): where the cell's
    # tones lie within one step of the ramp, the two neighbouring greys round its median. Neighbouring
    # cells then share a grey at every step's border, so a gradient runs across the cells' edges without a
    # seam. Only a cell of strong contrast (the glasses, the teeth, an outline) takes the wider pair its
    # tones need; there the picture has an edge anyway.
    steps = list(zip(RAMP, RAMP[1:]))
    pair = {}
    for cy in range(ch):
        for cx in range(cw):
            v = sorted(px[cy * 8 + j][cx * 8 + i] for j in range(8) for i in range(8))
            lo, med, hi = v[6], v[32], v[57]
            step = next((st for st in steps if LUMA[st[0]] <= med <= LUMA[st[1]]), steps[-1] if med > 128 else steps[0])
            if lo >= LUMA[step[0]] - 18 and hi <= LUMA[step[1]] + 18:
                pair[(cx, cy)] = step
            else:
                dark = max([c for c in RAMP if LUMA[c] <= lo + 12] or [0], key=lambda c: LUMA[c])
                light = min([c for c in RAMP if LUMA[c] >= hi - 12] or [1], key=lambda c: LUMA[c])
                pair[(cx, cy)] = (dark, light) if dark != light else step
    out = [[0] * W for _ in range(H)]
    buf = [row[:] for row in px]
    for y in range(H):
        for x in range(W):
            dark, light = pair[(x // 8, y // 8)]
            v = buf[y][x]
            if ordered:
                t = LUMA[dark] + (LUMA[light] - LUMA[dark]) * (BAYER4[y & 3][x & 3] + 0.5) / 16
                c = light if v >= t else dark
            else:
                c = light if abs(v - LUMA[light]) < abs(v - LUMA[dark]) else dark
                e = max(-60.0, min(60.0, v - LUMA[c]))
                if x + 1 < W: buf[y][x + 1] += e * 7 / 16
                if y + 1 < H:
                    if x > 0: buf[y + 1][x - 1] += e * 3 / 16
                    buf[y + 1][x] += e * 5 / 16
                    if x + 1 < W: buf[y + 1][x + 1] += e * 1 / 16
            out[y][x] = c
    return out


def emit(out, cw, ch, path):
    """Per cell: 8 bitmap bytes (1 = the lighter grey) and a screen byte (lighter << 4 | darker)."""
    bitmap, screen = [], []
    for cy in range(ch):
        for cx in range(cw):
            cols = {out[cy * 8 + j][cx * 8 + i] for j in range(8) for i in range(8)}
            cols = sorted(cols, key=lambda c: LUMA[c])
            dark, light = cols[0], cols[-1]
            for j in range(8):
                b = 0
                for i in range(8):
                    b = (b << 1) | (1 if out[cy * 8 + j][cx * 8 + i] == light and light != dark else 0)
                bitmap.append(b)
            screen.append((light << 4) | dark)
    a = ['; generated by tools/portrait.py: the end credits\' portrait (hires, the grey ramp)',
         f'PORTW = {cw}', f'PORTH = {ch}', 'portBitmap']
    for i in range(0, len(bitmap), 32):
        a.append('        !byte ' + ','.join(f'${v:02x}' for v in bitmap[i:i + 32]))
    a.append('portScreen')
    for i in range(0, len(screen), cw):
        a.append('        !byte ' + ','.join(f'${v:02x}' for v in screen[i:i + cw]))
    open(path, 'w').write('\n'.join(a) + '\n')


def preview(out, path):
    h, w = len(out), len(out[0])
    im = Image.new('RGB', (w, h))
    for y in range(h):
        for x in range(w):
            v = PEPTO[out[y][x]]
            im.putpixel((x, y), ((v >> 16) & 255, (v >> 8) & 255, v & 255))
    # shown at the PAL aspect, 3x
    im.resize((int(w * 3 * ASPECT), h * 3), Image.NEAREST).save(path)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    ordered = '--ordered' in sys.argv
    cw, ch = 18, 22
    for a in sys.argv:
        if a.startswith('--cells='):
            cw, ch = map(int, a[8:].split('x'))
    im = load(args[0], cw, ch)
    out = convert(im, cw, ch, ordered)
    emit(out, cw, ch, args[1])
    if len(args) > 2:
        preview(out, args[2])
    print(f'portrait: {cw} x {ch} cells ({cw * 8} x {ch * 8} pixels), {"ordered" if ordered else "error diffusion"}')


if __name__ == '__main__':
    main()
