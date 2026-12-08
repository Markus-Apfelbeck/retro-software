#!/usr/bin/env python3
"""The scenes of the MSX2+ Messiah demo, as a timeline of compositions, compiled to the scene command stream.

A composition is a list of planes (x, y, w, h, colour) painted in order on white (SCREEN 12, YJK). x and w
are multiples of 4 (one YJK group). The compiler keeps the screen as a grid of 4-pixel groups and, at each
keyframe, repaints only the groups that change, merged into rectangles: a white rectangle is one HMMV fill,
a coloured one a plane command (one line by the CPU, then copied down).

The visual language (project decisions, after the C64 demo): flat colour planes with white gaps, each plane
framed on two sides by thin contrasting strips; calm, few broad bands; double-height bands within a beat on
the melismas; the planes slam together on every "Wonderful"; at the end the large planes converge in the
middle on a bright yellow. Inspired by the light art of the ZERO era (no artist named). MIT.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import driver  # noqa: E402
import vdp  # noqa: E402

WHITE = 'white'
COLOURS = {
    'white': (255, 255, 255), 'ultramarine': (25, 45, 200), 'navy': (12, 30, 70), 'cadmium': (240, 195, 0),
    'lemon': (236, 222, 60), 'red': (228, 40, 30), 'crimson': (175, 10, 40), 'pink': (244, 188, 218),
    'turquoise': (0, 188, 206), 'green': (40, 180, 70), 'lightgreen': (150, 214, 112), 'orange': (250, 140, 10),
    'blush': (244, 170, 150), 'mint': (206, 234, 228), 'darkgreen': (18, 88, 70), 'yellow': (255, 236, 40),
    'paleyellow': (255, 246, 170), 'palepink': (250, 220, 236), 'paleturq': (170, 228, 236),
    'paleblue': (150, 165, 240), 'palecrimson': (226, 140, 160), 'black': (0, 0, 0),
}
GROUP = {}
for name, rgb in COLOURS.items():
    if name == WHITE:
        GROUP[name] = [0xF8] * 4
    elif name == 'black':
        GROUP[name] = [0x00] * 4
    else:
        y, j, k = vdp.rgb_to_yjk(*rgb)
        GROUP[name] = vdp.yjk_group(y, j, k)

TINT = 0.45                     # a trace: its stripe's colour lifted this far toward white (project decision 23 Nov)


def tint(name):
    """The trace colour of a field: its colour lifted toward white, as a YJK group (registered in GROUP)."""
    key = 'tint-' + name
    if key not in GROUP:
        r, g, b = COLOURS[name]
        y, j, k = vdp.rgb_to_yjk(*(round(v + (255 - v) * TINT) for v in (r, g, b)))
        GROUP[key] = vdp.yjk_group(y, j, k)
    return GROUP[key]


GX, GY = 64, 212        # the grid: 64 groups of 4 pixels, 212 lines
STRIP = 4               # the framing strips


def framed(x, y, w, h, colour, sides, strip_colours):
    """A plane framed on two sides: sides e.g. 'lt' (left, top), strip_colours in the same order."""
    out = [(x, y, w, h, colour)]
    for s, c in zip(sides, strip_colours):
        if s == 'l':
            out.append((x, y, STRIP, h, c))
        elif s == 'r':
            out.append((x + w - STRIP, y, STRIP, h, c))
        elif s == 't':
            out.append((x, y, w, STRIP, c))
        elif s == 'b':
            out.append((x, y + h - STRIP, w, STRIP, c))
    return out


class Compiler:
    def __init__(self):
        self.grid = [[WHITE] * GX for _ in range(GY)]
        self.s = vdp.Stream()
        self.cost = []          # (frame, VDP crystal cycles) of every keyframe

    def paint(self, planes):
        g = [[WHITE] * GX for _ in range(GY)]
        for x, y, w, h, c in planes:
            assert x % 4 == 0 and w % 4 == 0, (x, w)
            for yy in range(max(0, y), min(GY, y + h)):
                row = g[yy]
                for gx in range(max(0, x // 4), min(GX, (x + w) // 4)):
                    row[gx] = c
        return g

    def show(self, frame, planes):
        """Repaint to the composition at the frame."""
        self.s.until(frame)
        new = self.paint(planes)
        # runs of changed groups per line, then merged down
        open_runs = {}      # (gx0, gx1, colour) -> start line
        rects = []
        for yy in range(GY + 1):
            runs = set()
            if yy < GY:
                old, nw = self.grid[yy], new[yy]
                gx = 0
                while gx < GX:
                    if old[gx] != nw[gx]:
                        c, g0 = nw[gx], gx
                        while gx < GX and old[gx] != nw[gx] and nw[gx] == c:
                            gx += 1
                        runs.add((g0, gx, c))
                    else:
                        gx += 1
            for r in list(open_runs):
                if r not in runs:
                    rects.append((r, open_runs.pop(r), yy))
            for r in runs:
                if r not in open_runs:
                    open_runs[r] = yy
        cycles = 0
        for (g0, g1, c), y0, y1 in rects:
            x, w, h = g0 * 4, (g1 - g0) * 4, y1 - y0
            if c in (WHITE, 'black'):
                self.s.fill(x, y0, w, h, GROUP[c][0])
                cycles += w * h * 44
            else:
                self.s.plane(x, y0, w, h, GROUP[c])
                cycles += w * 40 + w * (h - 1) * 74
        self.grid = new
        if cycles:
            self.cost.append((frame, cycles))


# ------------------------------------------------------------------------------------------------ For unto us
def for_unto_us(ev, c):
    """The scenes of "For unto us a child is born" (the C64 demo's story: ritornello, the voices, the waves, the
    four Wonderfuls, the lens, the scroller, the dissolved stretto, the last ritornello, the convergence)."""
    B = ev['beat']
    beats = ev['beats']
    fps = driver.FPS

    def F(bar, beat=1, frac=0.0):
        i = (bar - 1) * (ev['grid'] // B) + beat - 1
        b = beats[min(i, len(beats) - 1)]
        return round((b['t'] + frac * 60 / b['bpm']) * fps)

    def Fg(g):
        i = min(int(g // B), len(beats) - 1)
        return round((beats[i]['t'] + (g - i * B) / B * 60 / beats[i]['bpm']) * fps)

    # the home composition: the orchestra's band above, the continuo's below, four voice planes on the floor;
    # the planes stay put. Out of them rise the waveforms (asm/wave.z80, from the sound driver's live state):
    # each voice's pitch contour above its plane, violin I hanging from the orchestra's band, the bassi rising
    # into the continuo's (project decision 23 Nov after draft 3: the planes no longer slide together).
    TOP = (12, 12, 232, 28)
    BOT = (12, 176, 232, 24)
    COLS = {'vcanto': 12, 'valto': 72, 'vtenore': 132, 'vbasso': 192}
    CW, CY, CH = 52, 116, 48
    style = {
        'vcanto': ('pink', 'lb', ('green', 'lightgreen')),
        'valto': ('turquoise', 'rb', ('darkgreen', 'pink')),
        'vtenore': ('ultramarine', 'lb', ('orange', 'blush')),
        'vbasso': ('crimson', 'rb', ('lemon', 'mint')),
    }

    def top_band(w):
        x0, y0, w0, h0 = TOP
        return framed(x0, y0, w, h0, 'cadmium', 'lb', ('ultramarine', 'red')) if w >= 8 else []

    def bot_band(w):
        x0, y0, w0, h0 = BOT
        return framed(x0 + w0 - w, y0, w, h0, 'navy', 'tr', ('orange', 'turquoise')) if w >= 8 else []

    def column(part, h):
        col, sides, strips = style[part]
        if h < 8:
            return []
        return framed(COLS[part], CY + CH - h, CW, h, col, sides, strips)

    def entry_of(part):
        for start, dur, midi, fl in ev['lines'][part]:
            if start >= 6 * ev['grid']:
                return start
        return None

    entries = {p: entry_of(p) for p in COLS}
    accents = ev['accents']
    wonder = [(32, 3), (48, 3), (67, 3), (84, 1)]
    # the waves' colours, out of sight in VRAM page 1 (line 256): wave n at x = 8 n (asm/wave.z80 copies them)
    for n, col in enumerate(('pink', 'turquoise', 'ultramarine', 'crimson', 'cadmium', 'navy')):
        c.s.plane(8 * n, 256, 4, 44, GROUP[col])
    state = {'top_w': 0, 'bot_w': 0, 'cols': {}, 'flash': 0}

    def composition():
        planes = []
        planes += top_band(state['top_w']) if state['top_w'] else []
        planes += bot_band(state['bot_w']) if state['bot_w'] else []
        for part, h in state['cols'].items():
            planes += column(part, h)
        if state['flash'] and state['cols']:
            # the acclamation: a bright yellow band across the voice planes and their gaps, one step lower
            # each time (it also lights the waves, which take their colour from the planes)
            n = (state['flash'] - 1) % 5
            planes.append((16, CY + 2 + n * 8, 224, 6, 'yellow'))
        return planes

    timeline = []
    def at(frame, fn):
        timeline.append((frame, fn))
    masks = []                                   # (frame, wave mask)

    # ritornello: the orchestra's band grows left to right, the continuo's right to left, bars 1-2
    f0, f1 = F(1), F(3)
    for i in range(0, 233, 8):
        at(f0 + (f1 - f0) * i // 232, lambda st, w=min(232, i + 8): st.update(top_w=w, bot_w=w))
    masks.append((F(3), 0x30))                   # violin I and the bassi: waves from bar 3
    # the voices' planes rise from the floor at their first entry, over one bar; then their waves start
    WAVE = {'vcanto': 0, 'valto': 1, 'vtenore': 2, 'vbasso': 3}
    for part, g in entries.items():
        a, b = Fg(g), Fg(g + ev['grid'] // 2)
        for k in range(1, 13):
            at(a + (b - a) * k // 12, lambda st, p=part, h=round(CH * k / 12): st['cols'].__setitem__(p, h))
        masks.append((b + 1, 1 << WAVE[part]))
    # an acclamation: the yellow band
    for g in accents:
        fa = Fg(g)
        n = sum(1 for a in accents if a <= g and a >= max(w for w in [((wb - 1) * ev['grid'] + (wbt - 1) * B) for wb, wbt in wonder] if w <= g))
        at(fa, lambda st, n=n: st.update(flash=n))
        at(fa + 8, lambda st: st.update(flash=0))

    timeline.sort(key=lambda t: t[0])
    events_at = {}
    for fr, fn in timeline:
        events_at.setdefault(fr, []).append(fn)
    mask_at = {}
    acc = 0
    for fr, m in sorted(masks):
        acc |= m
        mask_at[fr] = acc
    for fr in sorted(set(events_at) | set(mask_at)):
        if fr in events_at:
            for fn in events_at[fr]:
                fn(state)
            c.show(fr, composition())
        if fr in mask_at:
            c.s.until(fr)
            c.s.waves(mask_at[fr])

    # the final chord (bar 99 beat 1): four large planes, a pinwheel round a bright yellow field, close in on
    # it until only white gaps remain (the C64 demo's closing image, mirrored: 3.6 s, here in 4-pixel steps)
    fz = F(99)
    c.s.until(fz)
    c.s.waves(0)
    c.s.fill(16, 40, 228, 20, 0xF8)              # the waves' areas back to white (the compiler sees white there)
    c.s.fill(12, 72, 236, 44, 0xF8)
    c.s.fill(12, 164, 232, 12, 0xF8)

    def pinwheel(gap, cw, ch):
        cx0, cy0 = 128 - cw // 2, 106 - ch // 2
        cx1, cy1 = cx0 + cw, cy0 + ch
        L, T, R, Bt = 12, 12, 244, 200
        out = []
        out += framed(L, T, cx1 - L, cy0 - gap - T, 'ultramarine', 'lt', ('lemon', 'pink'))
        out += framed(cx1 + gap, T, R - cx1 - gap, cy1 - T, 'crimson', 'tr', ('mint', 'orange'))
        out += framed(cx0, cy1 + gap, R - cx0, Bt - cy1 - gap, 'turquoise', 'rb', ('darkgreen', 'red'))
        out += framed(L, cy0, cx0 - gap - L, Bt - cy0, 'navy', 'bl', ('cadmium', 'green'))
        out.append((cx0, cy0, cw, ch, 'yellow'))
        return out

    steps = 27
    for k in range(steps + 1):
        e = k / steps
        e = e * e * (3 - 2 * e)
        gap = 8 + round((44 - 8) * (1 - e) / 4) * 4
        cw = 24 + round((96 - 24) * e / 8) * 8
        ch = 16 + round((80 - 16) * e / 2) * 2
        c.show(fz + k * 8, pinwheel(gap, cw, ch))
    # held to the end of the last chord, then dark
    fd = F(99, 4) + round(1.5 * fps)
    c.show(fd, [(0, 0, 256, 212, 'black')])
    return fd



def build(ev):
    c = Compiler()
    s = c.s
    # SCREEN 12 on: YJK (R#25 bit 3), white
    s.reg(25, 0x08)
    s.fill(0, 0, 256, 212, 0xF8)
    end = for_unto_us(ev, c)
    s.until(end + round(2 * driver.FPS))
    s.end()
    return s, c.cost


def build_credits(ev, picture, prompt):
    """The end credits: the "In Memoriam Roland" picture (SCREEN 12, blitted from the ROM in four bank-sized
    pieces: it appears from the top down, about a second), held through the chorale; then the prompt
    'PRESS ANY KEY TO RESTART'. picture: [(bank, address, first line, lines)], prompt: (bank, address)."""
    s = vdp.Stream()
    s.reg(25, 0x08)
    s.fill(0, 0, 256, 212, 0x00)            # dark, as "For unto us" ended
    s.wait(round(1.0 * driver.FPS))
    s.fill(0, 0, 256, 212, 0xF8)            # white
    for bank, addr, y, n in picture:
        s.blit(0, y, 256, n, bank, addr)
    s.until(round((ev['seconds'] + 2.0) * driver.FPS))
    bank, addr = prompt
    s.blit(0, 202, 256, 10, bank, addr)
    s.wait(1)
    s.end()
    return s


# ------------------------------------------------------------------------------------------------ Pifa
# The later pieces (project decision 23 Nov 2026): a grid of planes, full colour, white gaps, which dissolves
# into vertical stripes, one a voice; each stripe then plays its voice's bars: a white mark at the pitch, drawn
# at the top as it sounds, the stripe running down (asm/wave.z80, direction 2, from the sound driver's state).
TRACE_X = 200                   # the trace tints' swatches in VRAM page 1 (x, line 256 + 8 n)
PIFA_STRIPES = [   # x, the three planes (top, middle = the stripe's colour, bottom), the B part's colour
    (8, ('lemon', 'cadmium', 'orange'), 'orange'),
    (56, ('palepink', 'pink', 'crimson'), 'crimson'),
    (104, ('paleturq', 'turquoise', 'darkgreen'), 'darkgreen'),
    (152, ('mint', 'lightgreen', 'green'), 'green'),
    (200, ('paleblue', 'ultramarine', 'navy'), 'navy'),
]
PIFA_SW = 44                    # a stripe's width (white gaps of 4 pixels: project decision 23 Nov, half of 8)
PIFA_ROWS = [(12, 60), (76, 60), (140, 60)]


def pifa(ev, c):
    """The Pifa: the grid of fifteen planes appears quaver by quaver, dissolves into five stripes (violins I,
    II, III, viola, bassi) over the second bar, and the stripes play their voices; the B part turns them to
    the deeper colours, the da capo back; at the last fermata the traces stop and the stripes fade to white,
    then dark."""
    beats = ev['beats']
    fps = driver.FPS
    G, B = ev['grid'], ev['beat']
    bar_q = G // B

    def F(q):
        q = min(q, len(beats) - 1)
        return round(beats[q]['t'] * fps)

    def swatches(colours):
        for n, col in enumerate(colours):
            c.s.plane(64, 256 + 8 * n, PIFA_SW, 4, GROUP[col])
            c.s.plane(TRACE_X, 256 + 8 * n, 8, 4, tint(col))

    def stripes(colours):
        return [(x, 12, PIFA_SW, 188, col) for (x, _, _), col in zip(PIFA_STRIPES, colours)]

    a_cols = [p[1][1] for p in PIFA_STRIPES]
    b_cols = [p[2] for p in PIFA_STRIPES]
    swatches(a_cols)
    # the grid, plane by plane (a quaver each), in the order of the voices
    grid = []
    k = 0
    for row, (y, h) in enumerate(PIFA_ROWS):
        for x, cols, _ in PIFA_STRIPES:
            grid.append((x, y, PIFA_SW, h, cols[row]))
            c.show(F(k * bar_q // 15), list(grid))
            k += 1
    # the dissolve, bar 2: the gaps close and the outer planes take the stripe's colour, one stripe a beat
    for i, (x, cols, _) in enumerate(PIFA_STRIPES):
        done = stripes(a_cols[:i + 1])
        rest = [p for p in grid if not any(p[0] == d[0] for d in done)]
        c.show(F(bar_q + 2 * i + 2), rest + done)
    c.s.until(F(2 * bar_q))
    c.s.waves(0x1F, 1)
    a_end, b_end = 11 * bar_q, 21 * bar_q
    # the B part: the deeper colours (the traces start again on them); the da capo: back
    c.s.until(F(a_end))
    c.s.waves(0, 1)
    swatches(b_cols)
    c.show(F(a_end), stripes(b_cols))
    c.s.waves(0x1F, 1)
    c.s.until(F(b_end))
    c.s.waves(0, 1)
    swatches(a_cols)
    c.show(F(b_end), stripes(a_cols))
    c.s.waves(0x1F, 1)
    # the last fermata: the traces stop, the stripes fade to white one by one, then dark
    f0 = F(len(beats) - 3)
    c.s.until(f0)
    c.s.waves(0, 1)
    c.show(f0, stripes(a_cols))
    for i in range(5):
        c.show(f0 + 20 * (i + 1), stripes(a_cols)[i + 1:])
    end = round((ev['seconds'] + 1.5) * fps)
    c.show(end, [(0, 0, 256, 212, 'black')])
    return end


def build_pifa(ev):
    c = Compiler()
    s = c.s
    s.reg(25, 0x08)
    s.fill(0, 0, 256, 212, 0xF8)
    end = pifa(ev, c)
    s.until(end + round(1.0 * driver.FPS))
    s.end()
    return s, c.cost


# ------------------------------------------------------------------------------------------------ Glory to God
GLORY_SW = 36
GLORY_STRIPES = [   # x, the three planes of the grid (the middle one the stripe's), the "peace" colour
    (8, ('paleyellow', 'yellow', 'cadmium'), 'navy'),
    (48, ('palepink', 'pink', 'red'), 'crimson'),
    (88, ('paleturq', 'turquoise', 'ultramarine'), 'ultramarine'),
    (128, ('mint', 'lightgreen', 'darkgreen'), 'darkgreen'),
    (168, ('lemon', 'cadmium', 'orange'), 'navy'),
    (208, ('paleblue', 'ultramarine', 'navy'), 'navy'),
]
GLORY_CH = [0, 1, 2, 3, 4, 7]           # soprano, alto, tenor, bass, violin I, the bassi


def glory(ev, c):
    """Glory to God: light breaking in after the Pifa: the grid of eighteen planes appears within the first
    beat, dissolves into six stripes (the four voices, violin I, the bassi) over bars 2-3, the stripes play
    their voices; "and peace on earth" (bars 5-7, 14-16) turns them to the deep colours, "Glory" back to light;
    in the postlude the traces stop and the stripes fade, then dark."""
    beats = ev['beats']
    fps = driver.FPS
    G, B = ev['grid'], ev['beat']

    def F(bar, beat=1):
        i = min((bar - 1) * (G // B) + beat - 1, len(beats) - 1)
        return round(beats[i]['t'] * fps)

    def swatches(colours):
        for n, col in enumerate(colours):
            c.s.plane(112, 256 + 8 * n, GLORY_SW, 4, GROUP[col])
            c.s.plane(TRACE_X, 256 + 8 * n, 8, 4, tint(col))

    def stripes(colours):
        return [(x, 12, GLORY_SW, 188, col) for (x, _, _), col in zip(GLORY_STRIPES, colours)]

    light = [p[1][1] for p in GLORY_STRIPES]
    peace = [p[2] for p in GLORY_STRIPES]
    swatches(light)
    grid = []
    k = 0
    f0, f1 = F(1), F(1, 2)
    for row, (y, h) in enumerate(PIFA_ROWS):
        for x, cols, _ in GLORY_STRIPES:
            grid.append((x, y, GLORY_SW, h, cols[row]))
            c.show(f0 + (f1 - f0) * k // 18, list(grid))
            k += 1
    for i in range(6):
        done = stripes(light[:i + 1])
        rest = [p for p in grid if not any(p[0] == d[0] for d in done)]
        c.show(F(2, 1) + (F(3, 1) - F(2, 1)) * i // 6, rest + done)
    c.s.until(F(3))
    c.s.waves(0x3F, 2)
    for a, b in ((5, 8), (14, 17)):
        c.s.until(F(a))
        c.s.waves(0, 2)
        swatches(peace)
        c.show(F(a), stripes(peace))
        c.s.waves(0x3F, 2)
        c.s.until(F(b))
        c.s.waves(0, 2)
        swatches(light)
        c.show(F(b), stripes(light))
        c.s.waves(0x3F, 2)
    fp = F(45)
    c.s.until(fp)
    c.s.waves(0, 2)
    c.show(fp, stripes(light))
    for i in range(6):
        c.show(fp + (F(49, 4) - fp) * (i + 1) // 7, stripes(light)[i + 1:])
    end = round((ev['seconds'] + 1.5) * fps)
    c.show(end, [(0, 0, 256, 212, 'black')])
    return end


def build_glory(ev):
    c = Compiler()
    s = c.s
    s.reg(25, 0x08)
    s.fill(0, 0, 256, 212, 0xF8)
    end = glory(ev, c)
    s.until(end + round(1.0 * driver.FPS))
    s.end()
    return s, c.cost


# ------------------------------------------------------------------------------------------------ Rejoice greatly
REJOICE_STRIPES = [   # x, width, the grid's three planes (the middle one the stripe's), the B part's colour
    (8, 68, ('paleyellow', 'yellow', 'orange'), 'pink'),
    (80, 52, ('palepink', 'pink', 'crimson'), 'ultramarine'),
    (136, 52, ('paleturq', 'turquoise', 'darkgreen'), 'darkgreen'),
    (192, 52, ('paleblue', 'ultramarine', 'navy'), 'navy'),
]
REJOICE_CH = [0, 4, 5, 7]           # the soprano (the widest stripe), violins I, II, the bassi


def rejoice(ev, c):
    """Rejoice greatly: a 4x3 grid appears through the opening ritornello, dissolves into four stripes (the
    soprano's the widest) before her entry; the stripes play their voices. B ("He is the righteous Saviour")
    in quieter colours, the da capo back to the light; at the fine the traces stop, the stripes fade, dark."""
    beats = ev['beats']
    fps = driver.FPS
    G, B = ev['grid'], ev['beat']
    bq = G // B

    def F(bar):                                  # a performance bar (float) -> frame
        q = min(int(round(bar * bq)), len(beats) - 1)
        return round(beats[q]['t'] * fps)

    def swatches(colours):
        for n, col in enumerate(colours):
            c.s.plane(0, 256 + 8 * n, 68, 4, GROUP[col])   # x 0-67: the For unto us swatches are redrawn at its start
            c.s.plane(TRACE_X, 256 + 8 * n, 8, 4, tint(col))

    def stripes(colours):
        return [(x, 12, w, 188, col) for (x, w, _, _), col in zip(REJOICE_STRIPES, colours)]

    light = [p[2][1] for p in REJOICE_STRIPES]
    deep = [p[3] for p in REJOICE_STRIPES]
    swatches(light)
    grid = []
    k = 0
    for row, (y, h) in enumerate(PIFA_ROWS):
        for x, w, cols, _ in REJOICE_STRIPES:
            grid.append((x, y, w, h, cols[row]))
            c.show(F(k * 0.5), list(grid))      # one plane every half bar of the ritornello
            k += 1
    for i in range(4):
        done = stripes(light[:i + 1])
        rest = [p for p in grid if not any(p[0] == d[0] for d in done)]
        c.show(F(6.5 + i * 0.4), rest + done)
    c.s.until(F(8))
    c.s.waves(0x0F, 3)
    for a, cols in ((91.25, deep), (113, light)):
        c.s.until(F(a))
        c.s.waves(0, 3)
        swatches(cols)
        c.show(F(a), stripes(cols))
        c.s.waves(0x0F, 3)
    fz = F(113 + 91.25)
    c.s.until(fz)
    c.s.waves(0, 3)
    c.show(fz, stripes(light))
    for i in range(4):
        c.show(fz + 24 * (i + 1), stripes(light)[i + 1:])
    end = round((ev['seconds'] + 1.5) * fps)
    c.show(end, [(0, 0, 256, 212, 'black')])
    return end


def build_rejoice(ev):
    c = Compiler()
    s = c.s
    s.reg(25, 0x08)
    s.fill(0, 0, 256, 212, 0xF8)
    end = rejoice(ev, c)
    s.until(end + round(1.0 * driver.FPS))
    s.end()
    return s, c.cost
