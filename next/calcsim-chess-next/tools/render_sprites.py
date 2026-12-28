#!/usr/bin/env python3
"""Renders the pictures of CalcSim Chess NeXT's 3D view: the board on its table and the piece sprites.

Our own models and our own renderer, no third-party art. The pieces are Staunton-like
surfaces of revolution given by profiles (radius against height, in board-square units);
the knight is a horse-head silhouette, extruded and rounded, on a turned base. Rendering is
sphere tracing of signed distance functions with numpy, 3x3 supersampling, one key light with
a soft shadow term, a fill light and a Blinn highlight; ivory boxwood for White, ebony for
Black.

The view is a fixed camera behind White's first rank, 50 degrees above the board.
Pieces are rendered once per rank (eight sizes and viewing angles), at the d/e file
boundary: the camera's horizontal angle across a rank is small (within about 12 degrees
at the edges), which a sprite per rank does not show. The board is rendered once per side
(White's view, and Black's: the camera turned 180 degrees about the board's centre).

Outputs, into OUT:
  board-white.tiff, board-black.tiff     the table and board, RGB (24-bit) and grey
  board-white-grey.tiff, ...
  board-white-s12.tiff, ...              the colour art on the NeXTstation Color's 4-bit grid,
  piece-<c><k>-r<rank>-s12.tiff          error-diffused (quant12)
  piece-<c><k>-r<rank>.tiff              RGBA sprites (premultiplied alpha, as NeXT's
  piece-<c><k>-r<rank>-grey.tiff         NSBitmapImageRep expects), and 8-bit grey + alpha
  geometry.h                             screen quad of every square and each sprite's anchor,
                                         for the app's drawing and picking

TIFF is written by our own minimal writer (uncompressed, big-endian, ExtraSamples = 1:
associated alpha), the format the OpenStep 4.2 AppKit reads without conversion.

Run: python3 tools/render_sprites.py OUT        (needs numpy)
"""
import math
import os
import struct
import sys

import numpy as np

# ---- camera ----------------------------------------------------------------------------

W, H = 560, 460                 # the view's size in pixels (the app's board view)
SS = 3                          # supersampling per axis
FOV = math.radians(34.0)        # vertical field of view
ELEV = math.radians(50.0)       # camera elevation above the board plane
DIST = 15.25                    # camera distance from the aim point, in squares
LOOK_AT = np.array([4.0, 4.1, 0.0])    # board coordinates: x = file (0..8), y = rank (0..8), z up
# (fitted by search: the board with its border fills the width, a king on the far rank fits)


def camera(side):
    """Camera position and orthonormal basis for White's (side 0) or Black's (1) view."""
    c = np.array([4.0, 4.0, 0.0])
    target = LOOK_AT if side == 0 else 2 * c - LOOK_AT
    back = np.array([0.0, -1.0, 0.0]) if side == 0 else np.array([0.0, 1.0, 0.0])
    pos = target + DIST * (math.cos(ELEV) * back + math.sin(ELEV) * np.array([0, 0, 1.0]))
    fwd = target - pos
    fwd /= np.linalg.norm(fwd)
    right = np.cross(fwd, [0, 0, 1.0])
    right /= np.linalg.norm(right)
    up = np.cross(right, fwd)
    return pos, fwd, right, up


def project(side, p):
    """Board point -> pixel (x right, y down)."""
    pos, fwd, right, up = camera(side)
    d = np.asarray(p, float) - pos
    z = d @ fwd
    f = (H / 2) / math.tan(FOV / 2)
    return W / 2 + f * (d @ right) / z, H / 2 - f * (d @ up) / z


def rays(side, x0, y0, w, h):
    """Ray origins and unit directions for the pixel block [x0, x0+w) x [y0, y0+h), supersampled."""
    pos, fwd, right, up = camera(side)
    f = (H / 2) / math.tan(FOV / 2)
    xs = x0 + (np.arange(w * SS) + 0.5) / SS
    ys = y0 + (np.arange(h * SS) + 0.5) / SS
    X, Y = np.meshgrid(xs, ys)
    d = (fwd[None, None, :] * f + right[None, None, :] * (X - W / 2)[..., None]
         - up[None, None, :] * (Y - H / 2)[..., None])
    d /= np.linalg.norm(d, axis=-1, keepdims=True)
    return np.broadcast_to(pos, d.shape).copy(), d


# ---- models (unit: one square; a piece stands on z = 0 at its square's centre) -----------

def profile(points):
    """A turned profile: (height, radius) knots, interpolated linearly."""
    z = np.array([p[0] for p in points]) * 0.01
    r = np.array([p[1] for p in points]) * 0.01
    return z, r


PROFILES = {
    # heights and radii in hundredths of a square
    "P": profile([(0, 30), (5, 30), (7, 26), (10, 24), (13, 17), (16, 14), (34, 9), (37, 14), (40, 9),
                  (42, 12), (46, 15), (52, 15), (57, 12), (60, 7), (61, 0)]),
    "R": profile([(0, 34), (6, 34), (8, 30), (11, 28), (15, 21), (45, 17), (48, 21), (52, 23), (66, 23),
                  (66.1, 16), (61, 16), (61, 0)]),
    "B": profile([(0, 32), (6, 32), (8, 28), (11, 26), (15, 18), (45, 11), (48, 17), (51, 11), (55, 14),
                  (62, 17), (70, 15), (76, 10), (80, 5), (82, 6), (85, 4), (86, 0)]),
    "Q": profile([(0, 35), (6, 35), (8, 31), (11, 29), (16, 21), (55, 12), (58, 19), (61, 13), (66, 15),
                  (78, 22), (81, 22), (83, 15), (86, 12), (89, 7), (92, 5), (94, 0)]),
    "K": profile([(0, 36), (6, 36), (8, 32), (11, 30), (16, 22), (57, 13), (60, 20), (63, 14), (68, 16),
                  (80, 21), (83, 21), (85, 14), (90, 10), (93, 3), (94, 0)]),
    "N": profile([(0, 32), (6, 32), (8, 28), (11, 26), (15, 20), (20, 19), (22, 0)]),
}

# The knight's head: a silhouette in the (u, z) plane (u towards its nose), extruded across.
# The head is seen in profile: White's knights look to the left of the screen, Black's to the
# right, in both views (as in a printed diagram), so one set of sprites serves both cameras.
HORSE = np.array([(-0.18, 0.18), (0.16, 0.18), (0.12, 0.30), (0.18, 0.42), (0.29, 0.53), (0.33, 0.60),
                  (0.31, 0.66), (0.23, 0.69), (0.12, 0.66), (0.07, 0.72), (0.06, 0.82), (0.08, 0.91),
                  (0.01, 0.88), (-0.03, 0.94), (-0.07, 0.86), (-0.14, 0.79), (-0.20, 0.67), (-0.23, 0.52),
                  (-0.24, 0.36)])


def sd_polygon(q, poly):
    """Signed distance from 2D points q (..., 2) to a closed polygon (exact, by edges)."""
    d = np.full(q.shape[:-1], np.inf)
    s = np.ones(q.shape[:-1])
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        e = b - a
        if not e.any():
            continue                    # a repeated knot: no edge
        w = q - a
        t = np.clip((w @ e) / (e @ e), 0, 1)
        dd = w - t[..., None] * e
        d = np.minimum(d, np.einsum("...i,...i->...", dd, dd))
        c1 = q[..., 1] >= a[1]
        c2 = q[..., 1] < b[1]
        c3 = e[0] * w[..., 1] > e[1] * w[..., 0]
        flip = (c1 & c2 & c3) | (~c1 & ~c2 & ~c3)
        s = np.where(flip, -s, s)
    return s * np.sqrt(d)


def sd_revolution(p, prof):
    """Signed distance to a turned piece: exact, as the distance in the meridian plane from
    (radius, height) to the profile's polygon (profile and axis)."""
    z, r = prof
    poly = np.array([(0.0, 0.0)] + list(zip(r, z)) + [(0.0, z[-1])])
    q = np.stack([np.hypot(p[..., 0], p[..., 1]), p[..., 2]], axis=-1)
    return sd_polygon(q, poly)


def sd_knight(p, facing):
    base = sd_revolution(p, PROFILES["N"])
    u = p[..., 0] * facing
    q = np.stack([u, p[..., 2]], axis=-1)
    d2 = sd_polygon(q, HORSE)
    half = 0.11 - 0.035 * np.clip((p[..., 2] - 0.50) / 0.4, 0, 1)     # narrower towards the ears
    dx = np.abs(p[..., 1]) - half
    head = np.minimum(np.maximum(d2, dx), 0.0) + np.hypot(np.maximum(d2, 0), np.maximum(dx, 0)) - 0.02
    return np.minimum(base, head)


def sd_box(p, half):
    q = np.abs(p) - half
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(axis=-1), 0)


PIECE_SCALE = 1.12              # the profiles are drawn small; this sets the set's size on the board


def sd_piece(p, kind, facing, bold=False):
    """The piece's distance field. bold: the grey set's variant for the 2-bit MegaPixel, where
    a sprite at the far rank is about 40 pixels high and dithered to four levels, so the types
    must differ in silhouette alone: the rook taller with deep crenels, the queen's coronet
    taller and sharper, the bishop's slit wider, the king's cross larger."""
    p = p / PIECE_SCALE
    stretch = 1.0
    if bold and kind == "R":
        stretch = 1.12                  # taller than the pawn by more than its head
        p = p * np.array([1.0, 1.0, 1.0 / stretch])
    if kind == "N":
        d = sd_knight(p, facing)
    else:
        d = sd_revolution(p, PROFILES[kind])
    if kind == "B":
        # the mitre's slit: a thin slab, tilted 35 degrees, cut into the head
        c, s = math.cos(math.radians(35)), math.sin(math.radians(35))
        n = np.array([c, 0.0, s])
        slab = np.abs((p - np.array([0.0, 0.0, 0.70])) @ n) - (0.028 if bold else 0.012)
        d = np.maximum(d, -np.maximum(slab, 0.62 - p[..., 2]))
    elif kind == "R" and bold:
        # four crenels: two slabs crossing on the axis, cut 0.11 deep from the rim's top (0.66)
        top = 0.66
        slot_x = sd_box(p - np.array([0, 0, top]), np.array([0.40, 0.055, 0.11]))
        slot_y = sd_box(p - np.array([0, 0, top]), np.array([0.055, 0.40, 0.11]))
        d = np.maximum(d, -np.minimum(slot_x, slot_y))
    elif kind == "Q":
        # the coronet: eight points around the crown, and a ball on top
        ang = np.arctan2(p[..., 1], p[..., 0])
        if bold:
            notch = np.abs(np.cos(4 * ang)) ** 3 * 0.15
            crown = np.maximum(d, p[..., 2] - (0.80 + notch))
            d = np.where(p[..., 2] > 0.78, crown, d)
            d = np.minimum(d * 0.7, np.linalg.norm(p - np.array([0, 0, 0.93]), axis=-1) - 0.065)
        else:
            notch = (0.5 + 0.5 * np.cos(8 * ang)) * 0.06
            crown = np.maximum(d, p[..., 2] - (0.83 + notch))
            d = np.where(p[..., 2] > 0.78, crown, d)
            d = np.minimum(d, np.linalg.norm(p - np.array([0, 0, 0.90]), axis=-1) - 0.045)
    elif kind == "K":
        # the cross: an upright and a bar
        if bold:
            d = np.minimum(d, sd_box(p - np.array([0, 0, 1.06]), np.array([0.038, 0.038, 0.14])))
            d = np.minimum(d, sd_box(p - np.array([0, 0, 1.10]), np.array([0.11, 0.038, 0.038])))
        else:
            d = np.minimum(d, sd_box(p - np.array([0, 0, 1.02]), np.array([0.026, 0.026, 0.10])))
            d = np.minimum(d, sd_box(p - np.array([0, 0, 1.05]), np.array([0.075, 0.026, 0.026])))
    return d * PIECE_SCALE / stretch


def normal(f, p):
    e = 0.002
    n = np.stack([f(p + np.array([e, 0, 0])) - f(p - np.array([e, 0, 0])),
                  f(p + np.array([0, e, 0])) - f(p - np.array([0, e, 0])),
                  f(p + np.array([0, 0, e])) - f(p - np.array([0, 0, e]))], axis=-1)
    return n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)


def trace(f, o, d, tmax, steps=160):
    """Sphere tracing; returns the hit mask and the distance along each ray."""
    shape = o.shape[:-1]
    o2, d2 = o.reshape(-1, 3), d.reshape(-1, 3)
    t = np.zeros(len(o2))
    hit = np.zeros(len(o2), bool)
    alive = np.ones(len(o2), bool)
    for _ in range(steps):
        idx = np.flatnonzero(alive)
        if not len(idx):
            break
        dist = f(o2[idx] + t[idx][:, None] * d2[idx])
        h = dist < 0.0008
        hit[idx[h]] = True
        t[idx] += np.where(h, 0, dist)
        alive[idx[h | (t[idx] > tmax)]] = False
    return hit.reshape(shape), t.reshape(shape)


LIGHT = np.array([-0.45, -0.55, 0.70])
LIGHT /= np.linalg.norm(LIGHT)


def shade_piece(colour, n, v, ao, bold=False):
    # ivory on the 12-bit grid's (14, 13, 11)/15, so that its lit faces fall on levels
    base = np.array([14, 13, 11]) / 15.0 if colour == "w" else np.array([0.13, 0.10, 0.09])
    spec_k = 0.35 if colour == "w" else 0.55
    lam = np.clip(n @ LIGHT, 0, 1)
    fill = np.clip(n @ np.array([0.6, -0.2, 0.3]) / np.linalg.norm([0.6, -0.2, 0.3]), 0, 1)
    hv = LIGHT - v
    hv /= np.linalg.norm(hv, axis=-1, keepdims=True)
    spec = np.clip(np.einsum("...i,...i->...", n, hv), 0, 1) ** 40
    c = base * (0.22 + 0.70 * lam[..., None] + 0.18 * fill[..., None]) * ao[..., None] + spec_k * spec[..., None]
    if bold and colour == "b":
        # a light from straight above on the grey set's dark pieces: the upward faces (the
        # pawn's head, the crenels' floors, the coronet) dither to grey, not to black
        c = c + 0.42 * np.clip(n[..., 2], 0, 1)[..., None] ** 3
    return np.clip(c, 0, 1)


# ---- board ------------------------------------------------------------------------------

def wood(x, y, base, grain, scale):
    """A procedural wood: rings along y, distorted by a few sines (no noise library needed)."""
    u = y * scale + 0.12 * np.sin(x * 1.3 + 0.5 * np.sin(y * 0.7)) + 0.04 * np.sin(x * 5.1)
    g = 0.5 + 0.5 * np.sin(u * 2 * math.pi)
    g = g ** 4
    return base[None, :] * (1 - grain * g[..., None])


def render_board(side, for_grey=False):
    o, d = rays(side, 0, 0, W, H)
    t = -o[..., 2] / np.minimum(d[..., 2], -1e-6)
    p = o + t[..., None] * d
    x, y = p[..., 0], p[..., 1]
    # the table: a dark green cloth with a faint weave, so the eye stays on the board (and in
    # grey it sits a clear step below the border: 0.12 against about 0.33)
    weave = 0.03 * np.sin(x * 37.0) * np.sin(y * 41.0) + 0.02 * np.sin((x + y) * 11.0)
    table = np.array([0.10, 0.17, 0.12])[None, :] * (1 + weave[..., None])
    border = wood(x, y, np.array([0.46, 0.30, 0.18]), 0.15, 6.0)
    light = wood(x + 13, y * 0.7, np.array([0.86, 0.74, 0.55]), 0.18, 4.0)
    dark = wood(x * 0.7 + 5, y, np.array([0.55, 0.35, 0.20]), 0.25, 4.5)
    on_board = (x >= 0) & (x < 8) & (y >= 0) & (y < 8)
    on_border = (x >= -0.45) & (x < 8.45) & (y >= -0.45) & (y < 8.45)
    sq_dark = ((np.floor(x) + np.floor(y)) % 2) == 0          # a1 is dark
    if for_grey:
        # the 2-bit MegaPixel dithers between black, 1/3, 2/3 and white: flat tones, one per
        # surface and well apart (table 0.06, border 0.28, dark squares 0.50, light 0.86), with
        # only a trace of grain, read better there than the colour image's luminance
        g = 0.04 * (wood(x, y, np.array([1.0, 1.0, 1.0]), 1.0, 4.0)[..., 0] - 0.5)
        tone = np.where(on_board, np.where(sq_dark, 0.50, 0.86), np.where(on_border, 0.28, 0.06)) + g
        img = np.broadcast_to(tone[..., None], tone.shape + (3,))
        return np.clip(img.reshape(H, SS, W, SS, 3).mean(axis=(1, 3)), 0, 1)
    col = np.where(on_board[..., None], np.where(sq_dark[..., None], dark, light),
                   np.where(on_border[..., None], border, table))
    # the key light falls off a little towards the back; a faint vignette
    lam = 0.80 + 0.20 * np.clip(1 - (y - 4) / 14, 0, 1)
    col = col * lam[..., None]
    img = col.reshape(H, SS, W, SS, 3).mean(axis=(1, 3))
    return np.clip(img, 0, 1)


# ---- sprites ----------------------------------------------------------------------------

def square_centre(side, file, rank):
    return np.array([file + 0.5, rank + 0.5, 0.0])


def render_sprite(side, colour, kind, rank, bold=False):
    """The piece on (file 3.5 + 0.5 = the d/e boundary, rank) seen from the side's camera,
    as an RGBA sprite with its anchor (the base centre) at a known pixel."""
    centre = np.array([4.0, rank + 0.5, 0.0]) if side == 0 else np.array([4.0, 7.5 - rank, 0.0])
    top = centre + np.array([0, 0, 1.0])
    ax, ay = project(side, centre)
    tx, ty = project(side, top)
    scale = ay - ty                                    # pixels per square of height at this rank
    across = project(side, centre + np.array([0.5, 0, 0]))[0] - project(side, centre - np.array([0.5, 0, 0]))[0]
    w, h = int(across * 0.95) + 6, int(scale * 1.20 + across * 0.45) + 6   # the bold king is 1.34 squares high
    x0, y0 = ax - w / 2, ay - h + across * 0.30        # room below the anchor for the base and shadow
    o, d = rays(side, x0, y0, w, h)
    facing = -1.0 if colour == "w" else 1.0           # screen left (White), right (Black)
    f = lambda q: sd_piece(q - centre, kind, facing, bold)
    pos, fwd, _, _ = camera(side)
    hit, t = trace(f, o, d, tmax=DIST + 4)
    rgb = np.zeros(o.shape[:-1] + (3,))
    alpha = hit.astype(float)
    if hit.any():
        p = o[hit] + t[hit][..., None] * d[hit]
        n = normal(f, p)
        # ambient occlusion by a few probes along the normal
        ao = np.ones(len(p))
        for k in range(1, 5):
            dist = f(p + n * 0.02 * k)
            ao -= np.clip(0.02 * k - dist, 0, None) * (2.5 / k)
        ao = np.clip(ao, 0.45, 1)
        rgb[hit] = shade_piece(colour, n, d[hit], ao, bold)
    # contact shadow on the board under the piece: a soft dark ellipse, part of the sprite
    tb = -o[..., 2] / np.minimum(d[..., 2], -1e-6)
    pb = o + tb[..., None] * d - centre
    off = np.array([0.10, 0.08])                      # away from the light
    rr = np.hypot(pb[..., 0] - off[0], pb[..., 1] - off[1])
    shadow = np.clip(1 - rr / 0.42, 0, 1) ** 1.5 * 0.55 * (~hit)
    alpha = np.maximum(alpha, shadow)
    rgb = np.where(hit[..., None], rgb, 0.0)
    # premultiplied colour, supersampled down
    pre = np.concatenate([rgb * hit[..., None], alpha[..., None]], axis=-1)
    pre = pre.reshape(h, SS, w, SS, 4).mean(axis=(1, 3))
    cover = hit.astype(float).reshape(h, SS, w, SS).mean(axis=(1, 3))   # the piece alone, no shadow
    return pre, (ax - x0, ay - y0), cover


def grey_sprite(pre, cover, colour):
    """The sprite for the 2-bit MegaPixel: luminance, and for Black's pieces a one-pixel light
    rim. Dithered to four levels, an ebony piece is black on the table's near-black where it
    stands out above the board's far edge (the back ranks), and the rim keeps its outline.
    Layers, bottom up: shadow (grey 0, alpha sa), rim (grey v, alpha rim), piece (premultiplied
    gp, alpha cover). The rendered sprite is piece over shadow, g = gp, a = cover + (1 - cover) sa;
    with the rim between: g' = g + (1 - cover) rim v, a' = cover + (1 - cover)(rim + (1 - rim) sa)."""
    g = grey(pre)
    if colour != "b":
        return g
    pad = np.pad(cover, 1)
    grown = np.max([pad[1 + dy:pad.shape[0] - 1 + dy, 1 + dx:pad.shape[1] - 1 + dx]
                    for dy in (-1, 0, 1) for dx in (-1, 0, 1)], axis=0)
    rim = np.clip(grown - cover, 0, 1)
    v = 0.85                            # dithers to mostly 2/3 and white: a solid line
    out = g.copy()
    sa = np.where(cover < 1, (g[..., 1] - cover) / np.maximum(1 - cover, 1e-6), 0).clip(0, 1)
    out[..., 0] = g[..., 0] + (1 - cover) * rim * v
    out[..., 1] = cover + (1 - cover) * (rim + (1 - rim) * sa)
    return out


# ---- output -----------------------------------------------------------------------------

def write_tiff(path, img):
    """Minimal baseline TIFF, big-endian, uncompressed, one strip. img: float [0, 1], shape
    (h, w, c) with c = 1 (grey), 2 (grey + associated alpha), 3 (RGB) or 4 (RGBA, associated)."""
    h, w, c = img.shape
    data = np.round(np.clip(img, 0, 1) * 255).astype(np.uint8).tobytes()
    photometric = 1 if c <= 2 else 2
    entries = [(256, 3, 1, w), (257, 3, 1, h), (258, 3, c, None), (259, 3, 1, 1), (262, 3, 1, photometric),
               (273, 4, 1, None), (277, 3, 1, c), (278, 3, 1, h), (279, 4, 1, len(data)), (284, 3, 1, 1)]
    if c in (2, 4):
        entries.append((338, 3, 1, 1))                # ExtraSamples: associated alpha
    entries.sort()
    ifd_off = 8
    ifd_size = 2 + 12 * len(entries) + 4
    bps_off = ifd_off + ifd_size
    data_off = bps_off + 2 * c
    out = bytearray(b"MM\x00\x2a" + struct.pack(">I", ifd_off))
    out += struct.pack(">H", len(entries))
    for tag, typ, count, value in entries:
        if tag == 258:
            if c == 1:
                out += struct.pack(">HHIHH", tag, typ, 1, 8, 0)
            elif c == 2:
                out += struct.pack(">HHIHH", tag, typ, 2, 8, 8)
            else:
                out += struct.pack(">HHII", tag, typ, count, bps_off)
            continue
        if tag == 273:
            value = data_off
        if typ == 3:
            out += struct.pack(">HHIHH", tag, typ, count, value, 0)
        else:
            out += struct.pack(">HHII", tag, typ, count, value)
    out += struct.pack(">I", 0)
    out += struct.pack(">" + "H" * c, *([8] * c))
    out += data
    with open(path, "wb") as fh:
        fh.write(out)


def quant12(img, dither=True):
    """The NeXTstation Color variant: every colour channel on the 4-bit grid (k/15), where the
    display shows it unchanged. The display's own rounding of 8-bit values moves each channel
    by up to 1/30, and differently per channel, which turns ivory green or pink; here the
    rounding error is diffused (Floyd and Steinberg, 1976) so that areas keep their hue on
    average. Premultiplied sprites are quantised as colour (alpha divided out) and alpha
    separately, then multiplied again; interior pixels (alpha 1) end exactly on the grid.
    dither=False rounds to the nearest level (for flat art, where a pattern would be noise)."""
    h, w, c = img.shape
    has_alpha = c == 4
    a = img[..., 3] if has_alpha else np.ones((h, w))
    col = img[..., :3] / np.maximum(a, 1e-6)[..., None] if has_alpha else img[..., :3].copy()
    col = np.clip(col, 0, 1) * 15
    if dither:
        for y in range(h):
            row = col[y]
            for x in range(w):
                old = row[x].copy()
                new = np.round(np.clip(old, 0, 15))
                row[x] = new
                e = old - new
                if x + 1 < w:
                    row[x + 1] += e * 7 / 16
                if y + 1 < h:
                    if x > 0:
                        col[y + 1, x - 1] += e * 3 / 16
                    col[y + 1, x] += e * 5 / 16
                    if x + 1 < w:
                        col[y + 1, x + 1] += e / 16
    col = np.round(np.clip(col, 0, 15)) / 15
    if not has_alpha:
        return col
    aq = np.round(a * 15) / 15
    return np.concatenate([col * aq[..., None], aq[..., None]], axis=-1)


def grey(img):
    """Luminance (Rec. 601), keeping an alpha channel if there is one."""
    y = img[..., 0] * 0.299 + img[..., 1] * 0.587 + img[..., 2] * 0.114
    return np.stack([y, img[..., 3]], axis=-1) if img.shape[-1] == 4 else y[..., None]


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    geo = ["/* geometry.h -- generated by tools/render_sprites.py: the diorama view's screen geometry.",
           " * y grows downwards from the view's top-left (the app flips it for the AppKit). */",
           "#define DIORAMA_W %d" % W, "#define DIORAMA_H %d" % H]
    for side, name in ((0, "white"), (1, "black")):
        img = render_board(side)
        write_tiff(os.path.join(out, "board-%s.tiff" % name), img)
        write_tiff(os.path.join(out, "board-%s-s12.tiff" % name), quant12(img))
        write_tiff(os.path.join(out, "board-%s-grey.tiff" % name), grey(render_board(side, for_grey=True)))
        # square corners (the app's picking) and centres (the sprite anchors), by square a1..h8
        corners, centres = [], []
        for rank in range(8):
            for file in range(8):
                f, r = (file, rank) if side == 0 else (file, rank)
                q = [project(side, (f + dx, r + dy, 0)) for dx, dy in ((0, 0), (1, 0), (1, 1), (0, 1))]
                corners.append(", ".join("%.1f, %.1f" % xy for xy in q))
                cx, cy = project(side, (f + 0.5, r + 0.5, 0))
                centres.append("%.1f, %.1f" % (cx, cy))
        geo.append("static const float diorama_%s_corners[64][8] = {\n    { %s }\n};"
                   % (name, " },\n    { ".join(corners)))
        geo.append("static const float diorama_%s_centres[64][2] = {\n    { %s }\n};"
                   % (name, " },\n    { ".join(centres)))
    anchors = []
    for colour in "wb":
        for kind in "PNBRQK":
            for rank in range(8):                    # rank as seen from the viewer: 0 = nearest
                spr, (ax, ay), cover = render_sprite(0, colour, kind, rank)
                base = "piece-%s%s-r%d" % (colour, kind, rank)
                write_tiff(os.path.join(out, base + ".tiff"), spr)
                write_tiff(os.path.join(out, base + "-s12.tiff"), quant12(spr))
                # the grey set has its own, bolder models; same frame and anchor (the sprite's
                # box depends only on the rank), so one anchor table serves both sets
                gspr, (gx, gy), gcover = render_sprite(0, colour, kind, rank, bold=True)
                assert gspr.shape == spr.shape and (gx, gy) == (ax, ay)
                write_tiff(os.path.join(out, base + "-grey.tiff"), grey_sprite(gspr, gcover, colour))
                anchors.append("{ %.1f, %.1f }" % (ax, ay))
                print(base, spr.shape, flush=True)
    geo.append("/* sprite anchor (base centre) inside each sprite, [colour w,b][kind P,N,B,R,Q,K][rank from the viewer] */")
    geo.append("static const float diorama_anchor[2][6][8][2] = {\n    %s\n};" % ",\n    ".join(
        "{ " + ", ".join("{ " + ", ".join(anchors[(c * 6 + k) * 8:(c * 6 + k) * 8 + 8]) + " }" for k in range(6)) + " }"
        for c in range(2)))
    with open(os.path.join(out, "geometry.h"), "w") as fh:
        fh.write("\n".join(geo) + "\n")


if __name__ == "__main__":
    main()
