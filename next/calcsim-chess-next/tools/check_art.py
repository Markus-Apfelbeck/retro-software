#!/usr/bin/env python3
"""Check the app's art the way the app uses it: read the TIFFs back (an independent reader,
Pillow, so a fault in our TIFF writer shows), take the placement from geometry.h's tables, and
composite a position for White's and Black's view. Writes OUT/check-white.png, check-black.png.
With S12=1 it uses the station's 12-bit variant (OUT/check-*-s12.png).
With GREY=1 in the environment it uses the grey set and Floyd-Steinberg dithers the result to
four levels, as the 2-bit MegaPixel shows it (OUT/check-white-2bit.png, check-black-2bit.png).

  python3 tools/check_art.py ART OUT [FEN]        (needs numpy and Pillow)
"""
import os
import re
import sys

import numpy as np
from PIL import Image

def load(art, name):
    im = Image.open("%s/%s" % (art, name))
    a = np.asarray(im).astype(float) / 255
    a = a if a.ndim == 3 else a[..., None]
    if a.shape[-1] in (1, 2):           # grey (+ alpha): as RGB (+ alpha), for one code path
        a = np.concatenate([a[..., :1]] * 3 + ([a[..., 1:2]] if a.shape[-1] == 2 else []), axis=-1)
    return a


def dither4(img):
    """Floyd-Steinberg error diffusion of the luminance to the levels 0, 1/3, 2/3, 1."""
    a = img[..., 0].copy()
    h, w = a.shape
    for y in range(h):
        for x in range(w):
            o = a[y, x]
            n = round(min(max(o, 0), 1) * 3) / 3
            e = o - n
            a[y, x] = n
            if x + 1 < w:
                a[y, x + 1] += e * 7 / 16
            if y + 1 < h:
                if x > 0:
                    a[y + 1, x - 1] += e * 3 / 16
                a[y + 1, x] += e * 5 / 16
                if x + 1 < w:
                    a[y + 1, x + 1] += e / 16
    return np.stack([a] * 3, axis=-1)



def main():
    art, out = sys.argv[1], sys.argv[2]
    GREY = os.environ.get("GREY") == "1"
    S12 = os.environ.get("S12") == "1"          # the NeXTstation Color variant
    SUFFIX = "-grey" if GREY else "-s12" if S12 else ""
    fen = sys.argv[3] if len(sys.argv) > 3 else "r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/3P1N2/PPP2PPP/RNBQK2R w KQkq - 0 1"
    text = open(art + "/geometry.h").read()


    def table(name):
        found = re.search(r"%s\[[^=]*=\s*\{(.*?)\};" % name, text, re.S).group(1)
        return np.array([float(v) for v in re.findall(r"-?\d+\.\d+", found)])


    H = int(re.search(r"DIORAMA_H (\d+)", text).group(1))
    anchor = table("diorama_anchor").reshape(2, 6, 8, 2)
    rows = fen.split()[0].split("/")
    board = {}
    for i, row in enumerate(rows):
        f = 0
        for ch in row:
            if ch.isdigit():
                f += int(ch)
            else:
                board[(f, 7 - i)] = ch
                f += 1


    for view, name in ((0, "white"), (1, "black")):
        centres = table("diorama_%s_centres" % name).reshape(64, 2)
        img = load(art, "board-%s%s.tiff" % (name, SUFFIX))[..., :3].copy()
        for vrank in range(7, -1, -1):
            for f in range(8):
                rank = 7 - vrank if view else vrank
                ch = board.get((f, rank))
                if not ch:
                    continue
                c, k = (0 if ch.isupper() else 1), "PNBRQK".index(ch.upper())
                spr = load(art, "piece-%s%s-r%d%s.tiff" % ("wb"[c], ch.upper(), vrank, SUFFIX))
                cx, cy = centres[rank * 8 + f]
                ax, ay = anchor[c, k, vrank]
                x0, y0 = int(round(cx - ax)), int(round(cy - ay))
                h, w = spr.shape[:2]
                region = img[y0:y0 + h, x0:x0 + w]
                # the sprites carry associated (premultiplied) alpha: over = src + (1 - a) dst
                region[:] = spr[..., :3] + (1 - spr[..., 3:4]) * region
        if GREY:
            img = dither4(img)
        Image.fromarray((np.clip(img, 0, 1) * 255).astype("uint8")).save(
            "%s/check-%s%s.png" % (out, name, "-2bit" if GREY else "-s12" if S12 else ""))
    print("ok", H)


if __name__ == "__main__":
    main()
