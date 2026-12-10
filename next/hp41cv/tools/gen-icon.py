"""Draws HP41CV.app's application icon (our own drawing of an HP-41CV: the brown-black body, the
LCD, the gold shift key and the key rows) and writes it as a NeXT icon TIFF:

  python3 -I next/hp41cv/tools/gen-icon.py next/hp41cv/HP41CV.tiff

48 x 48 pixels, 8-bit RGB with premultiplied alpha (ExtraSamples = 1, NeXT's convention for
icons with alpha), uncompressed, big-endian: what NXBitmapImageRep / NSBitmapImageRep of
OPENSTEP 4.2 read. Drawn at 4x and reduced (box filter) so the edges are smooth.
The Makefile links it into the executable's __ICON segment (the way the Workspace and the Dock
find an application's icon on OPENSTEP 4.2, as NeXT's app.make does).
"""
import struct
import sys

S = 4  # supersampling
W = H = 48


def canvas():
    return [[(0, 0, 0, 0) for _ in range(W * S)] for _ in range(H * S)]


def rect(img, x0, y0, x1, y1, rgba, r=0):
    """Fills [x0,x1) x [y0,y1) in icon pixels (floats allowed), rounded corners of radius r."""
    X0, Y0, X1, Y1, R = int(x0 * S), int(y0 * S), int(x1 * S), int(y1 * S), r * S
    for y in range(max(Y0, 0), min(Y1, H * S)):
        for x in range(max(X0, 0), min(X1, W * S)):
            if R:
                cx = X0 + R if x < X0 + R else X1 - R - 1 if x >= X1 - R else x
                cy = Y0 + R if y < Y0 + R else Y1 - R - 1 if y >= Y1 - R else y
                if (x - cx) ** 2 + (y - cy) ** 2 > R * R:
                    continue
            img[y][x] = over(rgba, img[y][x])


def over(a, b):
    """a over b, straight (unpremultiplied) colours."""
    aa, ba = a[3] / 255, b[3] / 255
    oa = aa + ba * (1 - aa)
    if oa == 0:
        return (0, 0, 0, 0)
    return tuple(round((a[i] * aa + b[i] * ba * (1 - aa)) / oa) for i in range(3)) + (round(oa * 255),)


def draw():
    img = canvas()
    # the drop shadow, down and to the right as on NeXT's icons
    rect(img, 12, 5, 39, 47, (0, 0, 0, 90), r=3)
    # the body: the 41's dark brown-black case with a lighter rim
    rect(img, 10, 3, 37, 45, (60, 52, 46, 255), r=3)
    rect(img, 11, 4, 36, 44, (34, 30, 28, 255), r=2)
    # the display window and its grey-green LCD with a line of segments
    rect(img, 12.5, 5.5, 34.5, 12.5, (20, 18, 17, 255))
    rect(img, 13.5, 6.5, 33.5, 11.5, (158, 166, 150, 255))
    for i in range(7):
        rect(img, 14.5 + i * 2.6, 7.75, 16.25 + i * 2.6, 10.25, (40, 44, 40, 255))
    # the brushed top plate under the display
    rect(img, 11, 13.5, 36, 14.5, (120, 104, 72, 255))
    # the key field: rows of five keys (top four rows), ENTER, then rows of four
    key = (22, 20, 19, 255)
    top = (132, 124, 116, 255)
    gold = (226, 160, 40, 255)
    blue = (70, 120, 190, 255)

    def k(x0, y0, x1, y1, face=top):
        rect(img, x0, y0, x1, y1, key)
        rect(img, x0 + 0.5, y0 + 0.25, x1 - 0.5, y0 + 1.25, face)

    y = 16
    for row in range(3):
        for c in range(5):
            x = 12.5 + c * 4.6
            k(x, y, x + 3.6, y + 3, gold if (row == 2 and c == 0) else top)
        y += 4
    # ENTER (two keys wide), then three keys
    k(12.5, y, 20.7, y + 3)
    for c in range(2, 5):
        x = 12.5 + c * 4.6
        k(x, y, x + 3.6, y + 3)
    y += 4
    for row in range(4):
        for c in range(4):
            x = 12.5 + c * 5.8
            k(x, y, x + 4.6, y + 3, blue if (row == 0 and c == 0) else top)
        y += 4
    return img


def reduce(img):
    out = []
    for y in range(H):
        for x in range(W):
            acc = [0, 0, 0, 0]
            for dy in range(S):
                for dx in range(S):
                    r, g, b, a = img[y * S + dy][x * S + dx]
                    acc[0] += r * a; acc[1] += g * a; acc[2] += b * a; acc[3] += a
            n = S * S
            a = acc[3] / n
            # premultiplied: colour * alpha / 255
            out.append(tuple(round(c / n / 255) for c in acc[:3]) + (round(a),))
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
