#!/usr/bin/env python3
"""The flat pieces of CalcSim Chess NeXT's 2D board, from the same models as the diorama
(tools/render_sprites.py): an orthographic view from the front, 10 degrees above the board,
every piece scaled alike so the king fills the square's height. Diagram style: a dark outline
round every piece, and shading in few bands.

Sets, each piece-2d-<c><K>-<size>[-grey].tiff, premultiplied alpha:
  colour   soft shading in three bands, a dark outline
  grey     for the 2-bit MegaPixel, drawn in its four levels exactly (no dithering needed):
           White = white with a light grey shadow band and a black outline; Black = black with
           a dark grey band, a black outline, and white lines on its inner edges (the crown, the
           collar, the mane), as printed diagrams draw black pieces
  s12      the colour set on the NeXTstation Color's 4-bit grid (render_sprites.quant12)
Sizes: 52 (the board's square) and 20 (the captured-material strip).

Run: python3 tools/render_flat.py OUT        (needs numpy)
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import render_sprites as R                  # noqa: E402

ELEV = math.radians(10.0)
TOP = 1.36                                  # model height mapped to the square (the bold king's top)
SS = 4


def view_rays(px):
    """Orthographic rays for a px x px image: the square's width is 1.0 at the piece's centre."""
    fwd = np.array([0.0, math.cos(ELEV), -math.sin(ELEV)])
    up = np.array([0.0, math.sin(ELEV), math.cos(ELEV)])
    right = np.array([1.0, 0.0, 0.0])
    n = px * SS
    s = (np.arange(n) + 0.5) / n                    # 0..1 across and down
    X, Y = np.meshgrid(s, s)
    span = TOP * 1.04
    # a point on the image plane through the piece's axis; the base sits near the bottom
    centre_h = span / 2 - 0.05
    pts = (right[None, None, :] * ((X - 0.5) * span)[..., None]
           + up[None, None, :] * ((0.5 - Y) * span + centre_h)[..., None])
    o = pts - fwd * 4.0
    d = np.broadcast_to(fwd, o.shape).copy()
    return o, d


def dilate(mask, r):
    out = mask.copy()
    h, w = mask.shape
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy > r * r + r:
                continue
            sh = np.zeros_like(mask)
            sh[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = \
                mask[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
            out |= sh
    return out


def render(colour, kind, px, grey):
    o, d = view_rays(px)
    facing = -1.0                                   # every knight looks left, as in diagrams
    f = lambda q: R.sd_piece(q, kind, facing, bold=True)
    hit, t = R.trace(f, o, d, tmax=8.0)
    n = np.zeros(o.shape)
    if hit.any():
        p = o[hit] + t[hit][..., None] * d[hit]
        n[hit] = R.normal(f, p)
    light = np.array([-0.5, -0.6, 0.62])
    light /= np.linalg.norm(light)
    lam = np.clip(n @ light, 0, 1) * hit
    # outline: grown coverage minus coverage, at the supersampled resolution
    width = max(1, int(round(SS * px / 40)))       # about 1.3 px at 52, 1 px at 20
    grown = dilate(hit, width)
    outline = grown & ~hit
    if grey:
        # inner edges: where the normal turns sharply between neighbours (crease lines)
        dn = np.zeros(hit.shape)
        dn[:, 1:] = np.maximum(dn[:, 1:], np.linalg.norm(n[:, 1:] - n[:, :-1], axis=-1))
        dn[1:, :] = np.maximum(dn[1:, :], np.linalg.norm(n[1:, :] - n[:-1, :], axis=-1))
        crease = dilate((dn > 0.55) & hit & ~dilate(~hit, width * 2), max(1, width // 2))
        if colour == "w":
            v = np.where(lam > 0.25, 1.0, 2 / 3)
            v = np.where(crease, 0.0, v)
        else:
            v = np.where(lam > 0.78, 1 / 3, 0.0)      # only the brightest faces: black stays black
            v = np.where(crease, 1.0, v)
        v = np.where(outline, 0.0, np.where(hit, v, 0.0))
        rgb = np.stack([v] * 3, axis=-1)
    else:
        base = np.array([0.96, 0.92, 0.82]) if colour == "w" else np.array([0.20, 0.17, 0.15])
        band = np.where(lam > 0.6, 1.0, np.where(lam > 0.25, 0.85, 0.68))
        rgb = base * band[..., None] * hit[..., None]
        if colour == "b":
            rgb = rgb + 0.22 * (lam > 0.75)[..., None] * hit[..., None]
        rgb = np.where(outline[..., None], np.array([0.08, 0.07, 0.06]), rgb)
    alpha = grown.astype(float)
    pre = np.concatenate([rgb * alpha[..., None], alpha[..., None]], axis=-1)
    pre = pre.reshape(px, SS, px, SS, 4).mean(axis=(1, 3))
    if grey:
        # the 2-bit set must hold the four levels exactly: snap colour, keep alpha binary
        a = (pre[..., 3] > 0.5).astype(float)
        g = np.where(a > 0, pre[..., 0] / np.maximum(pre[..., 3], 1e-6), 0)
        g = np.round(g * 3) / 3
        return np.stack([g * a, a], axis=-1)
    return pre


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for size in (52, 20):
        for colour in "wb":
            for kind in "PNBRQK":
                base = os.path.join(out, "piece-2d-%s%s-%d" % (colour, kind, size))
                colour_img = render(colour, kind, size, False)
                R.write_tiff(base + ".tiff", colour_img)
                R.write_tiff(base + "-s12.tiff", R.quant12(colour_img, dither=False))
                R.write_tiff(base + "-grey.tiff", render(colour, kind, size, True))
                print(base, flush=True)


if __name__ == "__main__":
    main()
