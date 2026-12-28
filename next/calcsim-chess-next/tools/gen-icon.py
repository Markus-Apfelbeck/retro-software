"""Draws the application icon of CalcSim Chess NeXT and writes it as a NeXT icon TIFF:

  python3 -I next/calcsim-chess-next/tools/gen-icon.py next/calcsim-chess-next/app/Chess040.tiff

The icon: a corner of the 2D tournament board (4 x 4 squares in the app's own board colours) with
the app's own white knight (app/art/piece-2d-wN-52.tiff, rendered by tools/render_flat.py) in
front. 48 x 48 pixels, drawn at 4x and reduced with a box filter.

The file is written as HP41CV.app's icon is (next/hp41cv/tools/gen-icon.py): 8-bit RGB with
premultiplied alpha (ExtraSamples = 1, NeXT's convention for icons with alpha), uncompressed,
big-endian, what NSBitmapImageRep of OPENSTEP 4.2 reads. The app's Makefile links it into the
executable's __ICON segment, where the Workspace and the Dock look for an application's icon.
Pillow reads the knight sprite and does the drawing (host tool only).
"""
import os
import struct
import sys

from PIL import Image, ImageDraw

W = H = 48
S = 4
LIGHT, DARK = (236, 217, 185, 255), (174, 137, 104, 255)
HERE = os.path.dirname(os.path.abspath(__file__))


def draw():
    img = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    x0, y0, n, sq = 2 * S, 6 * S, 4, 10 * S
    for r in range(n):
        for f in range(n):
            c = LIGHT if (r + f) % 2 == 0 else DARK
            d.rectangle([x0 + f * sq, y0 + r * sq, x0 + (f + 1) * sq - 1, y0 + (r + 1) * sq - 1], fill=c)
    d.rectangle([x0, y0, x0 + n * sq - 1, y0 + n * sq - 1], outline=(40, 40, 40, 255), width=S)
    knight = Image.open(os.path.join(HERE, "..", "app", "art", "piece-2d-wN-52.tiff")).convert("RGBA")
    k = knight.resize((40 * S, 40 * S), Image.LANCZOS)
    img.alpha_composite(k, (6 * S, 0))
    return img


def reduce(img):
    px = img.load()
    out = []
    for y in range(H):
        for x in range(W):
            acc = [0, 0, 0, 0]
            for dy in range(S):
                for dx in range(S):
                    r, g, b, a = px[x * S + dx, y * S + dy]
                    acc[0] += r * a; acc[1] += g * a; acc[2] += b * a; acc[3] += a
            m = S * S
            out.append(tuple(round(c / m / 255) for c in acc[:3]) + (round(acc[3] / m),))
    return out


def tiff(pixels):
    data = b"".join(bytes(p) for p in pixels)
    entries = []
    bps_off = 8 + len(data)
    ifd_off = bps_off + 8
    ifd_off += ifd_off & 1

    def e(tag, typ, cnt, val):
        entries.append((tag, typ, cnt, val))

    e(256, 3, 1, W)            # ImageWidth
    e(257, 3, 1, H)            # ImageLength
    e(258, 3, 4, bps_off)      # BitsPerSample 8,8,8,8 (at bps_off)
    e(259, 3, 1, 1)            # no compression
    e(262, 3, 1, 2)            # RGB
    e(273, 4, 1, 8)            # StripOffsets
    e(277, 3, 1, 4)            # SamplesPerPixel
    e(278, 3, 1, H)            # RowsPerStrip
    e(279, 4, 1, len(data))    # StripByteCounts
    e(284, 3, 1, 1)            # PlanarConfiguration: contiguous
    e(338, 3, 1, 1)            # ExtraSamples: associated (premultiplied) alpha
    head = b"MM\x00\x2a" + struct.pack(">I", ifd_off)
    body = data + struct.pack(">HHHH", 8, 8, 8, 8)
    body += b"\x00" * (ifd_off - 8 - len(body))
    ifd = struct.pack(">H", len(entries))
    for tag, typ, cnt, val in entries:
        if typ == 3 and cnt == 1:
            ifd += struct.pack(">HHIHH", tag, typ, cnt, val, 0)
        else:
            ifd += struct.pack(">HHII", tag, typ, cnt, val)
    ifd += struct.pack(">I", 0)
    return head + body + ifd


if __name__ == "__main__":
    open(sys.argv[1], "wb").write(tiff(reduce(draw())))
