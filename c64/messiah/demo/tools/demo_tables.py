#!/usr/bin/env python3
"""Tables for the Messiah demo's visuals (demo.asm): the character set (partial fills, stripes, lines,
dither), the glyph table per dissolution level, the voices' pitch-to-height tables, a sine table, the
sections of the storyboard (by beat), the colour ramps and the screen row addresses. MIT.

    python3 tools/demo_tables.py <out demo_tables.asm>
"""
import math
import sys

# ---------------------------------------------------------------- the storyboard, by bar
# mode 0: planes (dissolution level D 0-3), mode 1: "Wonderful" (planes re-formed, raster light,
# acclamation slams); back: backdrop set (0 dark, 1 the ritornello's stacked fields, 2 the warm C major)
SECTIONS = [  # (bar, beat, mode, D, back, open, sprites)
    # mode 0: planes, 1: "Wonderful" (raster light, slams), 2: the summit (fractal subdivision, slams)
    # open: top and bottom borders open; sprites 0 none, 1 the meander, 2 the lens, 3 the scroller
    (1, 1, 0, 0, 1, 0, 1),     # ritornello: solid planes, stacked fields behind, the violins' line
    (7, 1, 0, 0, 0, 0, 1),     # soprano alone, p
    (12, 1, 0, 1, 0, 0, 1),    # tenor; the "born" melisma: the edges begin to wave
    (18, 1, 0, 1, 0, 0, 1),    # alto, bass with its melisma
    (26, 1, 0, 2, 0, 1, 1),    # "and the government": lines; the borders open
    (32, 3, 1, 0, 0, 1, 0),    # Wonderful I
    (38, 1, 0, 1, 0, 1, 2),    # the theme in G again, p: the lens
    (48, 3, 1, 0, 0, 1, 2),    # Wonderful II, the lens turning over the light
    (54, 1, 0, 2, 2, 1, 3),    # the theme in C, the alto's melisma: warm fields, lines; the scroller
    (67, 3, 1, 0, 0, 1, 0),    # Wonderful III
    (73, 3, 0, 3, 0, 1, 1),    # the last entries: the most dissolved, one vector line
    (84, 1, 1, 0, 0, 1, 0),    # Wonderful IV, the summit: the slams and the light, as in every Wonderful
    (92, 1, 0, 0, 1, 0, 1),    # the last ritornello: the planes come back, calm, the frame closes; at the final
                               # chord they close in on a light-yellow field (project decision 23 Nov 2026)
]

# backdrop sets: the colour above the first split, then (raster line, colour) splits; lines avoid the bad
# lines (line & 7 == 3 with YSCROLL 3): every split is on a line with (line & 7) == 7
BACKS = [
    (0, []),
    (7, [(103, 14), (167, 0)]),          # yellow over light blue over black: stacked fields
    (8, [(119, 4), (191, 0)]),           # orange over purple over black: the warm C major
]

# the voices' panels: columns and colours (C64 colour numbers); overlaps take a clashing third colour
PANELS = [(2, 14, 6), (12, 26, 8), (24, 37, 2)]   # (first col, last col, colour): lead blue, inner orange, bass red
OVERLAP_COLOURS = {(0, 1): 4, (1, 2): 7}          # blue/orange -> purple, orange/red -> yellow
PITCH_RANGES = [(50, 88), (43, 79), (36, 64)]     # MIDI range per SID voice
HEIGHTS = [(48, 190), (32, 160), (16, 128)]       # pixel heights for that range (25 rows = 200 px)

# the light: the spectrum by luminance (ping-pong), the slam colours of the acclamations
SPECTRUM = [0, 6, 9, 2, 11, 4, 8, 12, 14, 5, 10, 3, 15, 7, 13, 1]
SLAMS = [2, 14, 7, 4, 5, 10, 3, 8]
# the raster light, calm (project decision 23 Nov 2026: fewer, broader bands, one colour family a moment):
# per acclamation (its slam colour) a family of four, ping-pong (six steps); 12 bands of 16 lines
FAMILIES = {2: [9, 2, 8, 10], 14: [6, 14, 3, 15], 7: [8, 7, 13, 15], 4: [6, 4, 14, 10], 5: [11, 5, 13, 7],
            10: [2, 10, 8, 15], 3: [6, 14, 3, 13], 8: [9, 8, 10, 7]}
RAMP = [c for slam in SLAMS for c in (lambda f: f + f[-2:0:-1])(FAMILIES[slam])]
NRAMP = 6
# the final chord: the planes close in on a light-yellow field (8 steps); per step five rectangles
# (column, row, width, height, colour; width 0: none), white gaps between them
def converge():
    out = []
    for step in range(9):
        m = 2 * step
        rects = [(16, 9, 8, 7, 7)]                                    # the light-yellow field
        if step < 8:
            r0, r1 = min(m, 9), max(24 - m, 15)
            w = max(0, 15 - m)
            rects += [(m, r0, w, r1 - r0 + 1, 6), (25, r0, w, r1 - r0 + 1, 2)]     # blue left, red right
            h = max(0, 8 - m)
            rects += [(16, m, 8, h, 14), (16, 17, 8, h, 8)]                       # light blue above, orange below
        rects += [(0, 0, 0, 0, 0)] * (5 - len(rects))
        out += [v for r in rects for v in (r if r[2] and r[3] else (0, 0, 0, 0, 0))]
    return out
# the fractal's fields: saturated colours side by side, clashing on purpose (the seams are white)
FRACTAL_PALETTE = [2, 6, 7, 4, 5, 8, 14, 10, 3, 9, 13, 11]
FADE = {c: [0, 11, 12, 15, 1] for c in range(16)}  # decay through grey to black after a slam (unused per colour)


SCROLL_TEXT = ('    for unto us a child is born ... unto us a son is given ... and the government shall be upon '
               'his shoulder ... and his name shall be called wonderful, counsellor, the mighty god, the '
               'everlasting father, the prince of peace.    g. f. handel, messiah, 1741 - after the edition '
               'by nicolas sceaux, cc by-sa 4.0 - inspired by the light art of the zero era - calcsim 2026    ')


def glyphs():
    """64 glyphs of 8 bytes. 0 empty; 1-8 bottom-filled n rows; 9-17 stripes filled n rows (17 full);
    18-25 a two-pixel line at height n; 26-33 dither filled n rows (33 full)."""
    g = [[0] * 8 for _ in range(64)]
    for n in range(1, 9):
        g[n] = [0xff if r >= 8 - n else 0 for r in range(8)]
        g[9 + n - 1 + 1] = [(0xff if r % 2 == 1 else 0) if r >= 8 - n else 0 for r in range(8)]
        g[17 + n] = [0xff if r in (8 - n, min(7, 9 - n)) else 0 for r in range(8)]   # a two-pixel line
        g[25 + n] = [(0xaa if r % 2 else 0x55) if r >= 8 - n else 0 for r in range(8)]
    g[35] = [0x18, 0x3c, 0x7e, 0xff, 0xff, 0x7e, 0x3c, 0x18]   # a spark (unused by the panels)
    g[36] = [0xc0] * 8                                          # a two-pixel vertical line (the vector)
    # the fractal's fields: a full cell with a two-pixel seam of the background colour at its right
    # edge (37), its bottom (38) or both (39)
    g[37] = [0xfc] * 8
    g[38] = [0xff] * 6 + [0, 0]
    g[39] = [0xfc] * 6 + [0, 0]
    return g


def fractal_levels():
    """Levels 0-5 of the summit's fractal: the screen split alternately by vertical and horizontal
    seams, 1, 2, 4, 8, 16, 32 fields (level 5: 8 columns x 4 rows). Per level a screen of glyphs and a
    field id per cell (the bits of the column and row indexes interleaved in the order of the splits,
    so each level's fields are halves of the level before)."""
    screens, ids = [], []
    for lv in range(6):
        cb = (lv + 1) // 2          # vertical splits so far: 1, 3, 5 -> 1, 2, 3 bits
        rb = lv // 2                # horizontal splits: 2, 4 -> 1, 2 bits
        nc, nr = 1 << cb, 1 << rb
        xs = [round(40 * k / nc) for k in range(nc + 1)]
        ys = [round(25 * k / nr) for k in range(nr + 1)]
        scr, idv = [], []
        for y in range(25):
            r = max(k for k in range(nr) if ys[k] <= y)
            for x in range(40):
                c = max(k for k in range(nc) if xs[k] <= x)
                right = x == xs[c + 1] - 1 and c < nc - 1
                bottom = y == ys[r + 1] - 1 and r < nr - 1
                scr.append(39 if right and bottom else 37 if right else 38 if bottom else 8)
                fid = 0
                for step in range(lv):      # the split order: v, h, v, h, v
                    if step % 2 == 0:
                        bit = (c >> (cb - 1 - step // 2)) & 1
                    else:
                        bit = (r >> (rb - 1 - step // 2)) & 1
                    fid = (fid << 1) | bit
                idv.append(fid)
        screens.append(scr)
        ids.append(idv)
    return screens, ids


def glyph_table():
    """glyph for (D, overlap, n) at index (D * 2 + overlap) * 9 + n, n = 0 (empty) .. 8 (interior)."""
    t = []
    for d in range(4):
        for ov in range(2):
            for n in range(9):
                if n == 0:
                    t.append(0)
                # (an overlap is the clashing third colour, solid like a panel: the checkerboard dither
                # there read restless, project decision 23 Nov 2026)
                elif d <= 1:
                    t.append(n)
                elif d == 2:
                    t.append(9 + n)
                else:  # d == 3: only the edge as a line; the interior empty
                    t.append(0 if n == 8 else 17 + n)
    return t


def bytes_line(label, data, per=16):
    out = [label]
    for k in range(0, len(data), per):
        out.append('        !byte ' + ','.join(f'${b & 0xff:02x}' for b in data[k:k + per]))
    return '\n'.join(out)


def main():
    out = sys.argv[1]
    a = ['; Tables for the Messiah demo, generated by tools/demo_tables.py; do not edit by hand.']
    a.append('        * = $3800')
    a.append(bytes_line('charset', [b for g in glyphs() for b in g]))
    a.append('        * = $3a00')
    sprite = [0] * 64
    for r in range(3):           # a short dash of light, 12 x 3 pixels
        sprite[r * 3] = 0xff
        sprite[r * 3 + 1] = 0xf0
    a.append(bytes_line('spriteDash', sprite))
    dot = [0] * 64                # a round light, 8 x 8 pixels (the lens)
    for r, bits in enumerate([0x3c, 0x7e, 0xff, 0xff, 0xff, 0xff, 0x7e, 0x3c]):
        dot[r * 3] = bits
    a.append(bytes_line('spriteDot', dot))
    a.append('LETTERS = $3a80             ; 8 sprite blocks ($ea-$f1) for the scroller, filled at run time')
    a.append('        * = $5000')
    a.append(bytes_line('glyphTab', glyph_table()))
    # the column map: owner panels per column (0-2, $ff none) and the overlap flag
    colA, colB = [0xff] * 40, [0xff] * 40
    colour = [0] * 40
    for p, (c0, c1, col) in enumerate(PANELS):
        for c in range(c0, c1 + 1):
            if colA[c] == 0xff:
                colA[c] = p
                colour[c] = col
            else:
                colB[c] = p
                colour[c] = OVERLAP_COLOURS[(colA[c], p)]
    a += [bytes_line('colA', colA), bytes_line('colB', colB)]   # (the colours per movement: its header)
    a.append(bytes_line('lensX', [round(72 * math.cos(2 * math.pi * i / 256)) & 0xff for i in range(256)]))
    a.append(bytes_line('lensY', [round(56 * math.sin(2 * math.pi * i / 256)) & 0xff for i in range(256)]))
    sinv = [round(127 + 127 * math.sin(2 * math.pi * i / 64)) for i in range(64)]
    mul = [0, 1, 2, 1]                 # the wave's amplitude per dissolution level (D 3: the calm line)
    a.append(bytes_line('waveTab', [(mul[d] * ((v >> 4) - 8)) & 0xff for d in range(4) for v in sinv]))
    a.append(bytes_line('sinTab', [round(127 + 127 * math.sin(2 * math.pi * i / 64)) for i in range(64)]))
    a.append(bytes_line('rowLo', [(0x400 + 40 * r) & 0xff for r in range(25)]))
    a.append(bytes_line('rowHi', [(0x400 + 40 * r) >> 8 for r in range(25)]))
    # (the sections and the pitch heights are per movement: its header at $6000, tools/pieces.py)
    # the later movements' ending: the planes vanish one by one (three column ranges, all rows)
    a.append(bytes_line('vanC0', [0, 12, 24]))
    a.append(bytes_line('vanW', [12, 12, 16]))
    a.append(bytes_line('backTop', [b[0] for b in BACKS]))
    a.append(bytes_line('backN', [len(b[1]) for b in BACKS]))
    a.append(bytes_line('backLine', [x for b in BACKS for x in ([l for l, _ in b[1]] + [0] * (4 - len(b[1])))]))
    a.append(bytes_line('backCol', [x for b in BACKS for x in ([c for _, c in b[1]] + [0] * (4 - len(b[1])))]))
    a.append(f'NRAMP = {NRAMP}')
    a.append(bytes_line('ramp', RAMP))
    a.append('NCONV = 9')
    conv = converge()
    a.append(bytes_line('convTab', conv[:25]))           # step 0: the whole composition, drawn once
    # steps 1-8: only the cells the planes leave become empty (no clearing and redrawing: that took 1.5
    # frames and flashed), as row runs (column, row, width)
    def cells(step):
        out = set()
        for k in range(5):
            c, r, w, h, col = conv[step * 25 + k * 5: step * 25 + k * 5 + 5]
            out |= {(c + i, r + j) for i in range(w) for j in range(h)}
        return out
    runs, idx = [], [0]
    for step in range(1, 9):
        gone = sorted(cells(step - 1) - cells(step), key=lambda t: (t[1], t[0]))
        k = 0
        while k < len(gone):
            c, r = gone[k]
            w = 1
            while k + w < len(gone) and gone[k + w] == (c + w, r):
                w += 1
            runs.append((c, r, w))
            k += w
        idx.append(len(runs))
    # three tables, one entry a run (a run's index times four overflowed an 8-bit register beyond run 63)
    a.append(bytes_line('clrCol', [x[0] for x in runs]))
    a.append(bytes_line('clrRow', [x[1] for x in runs]))
    a.append(bytes_line('clrW', [x[2] for x in runs]))
    a.append(bytes_line('clrIdx', idx))
    assert len(runs) < 256
    a.append(f'NSLAM = {len(SLAMS)}')
    a.append(bytes_line('slams', SLAMS))
    text = SCROLL_TEXT.upper()
    codes = []
    for ch in text:
        if 'A' <= ch <= 'Z':
            codes.append(ord(ch) - 64)
        elif ch in ' .,-!0123456789':
            codes.append(ord(ch))
    codes.append(0xff)
    a.append(bytes_line('scrollText', codes))
    open(out, 'w').write('\n'.join(a) + '\n')


if __name__ == '__main__':
    main()
