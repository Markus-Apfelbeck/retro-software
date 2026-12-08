"""Handel, Messiah HWV 56, No. 13, Pifa (Pastoral Symphony): Larghetto e mezzo piano, 12/8, A (11 bars),
B (10 bars), A da capo ending on the fermata.

The reading is the C64 demo's draft 1 (c64/messiah/pifa/tools/arrange.py; not yet heard by the project's ear, may change):
dotted crotchet about 44 (quavers 132), a breath before each fermata, the B part's small swell, the da capo softer
and slower into the last fermata. Copied unchanged: TEMPO (quavers a minute) and DYNAMICS at bar breakpoints of
the performance (A B A, floats allowed), FERMATA_STRETCH. Time in 32nds (the trills); a beat is a quaver.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import lily  # noqa: E402

TITLE = 'Pifa (Pastoral Symphony)'
SOURCE_DIR = 'ANpifa'
GRID = 48                   # 32nds a 12/8 bar
BEAT = 4                    # a quaver
PARTS = ('violino1', 'violino2', 'violino3', 'viola', 'bassi')
TUNING = 'A440 equal'
A_BARS, B_BARS = 11, 10
TEMPO = [(0, 132), (9, 132), (10.5, 120), (11, 135), (16, 138), (19, 132), (20.5, 120),
         (21, 128), (29, 126), (31, 112), (32, 96)]
FERMATA_STRETCH = 0.7
DYNAMICS = [(0, 7), (6, 8), (10, 7), (11, 7), (15, 9), (18, 9), (21, 6), (28, 6), (32, 4)]
ACCENTS = []
TRILL, FERMATA = 16, 32

SRC = None                  # set by events.build


def _interp_bars(points, n, per=12):
    out = []
    for i in range(n):
        x = i / per
        prev = max((p for p in points if p[0] <= x), key=lambda p: p[0])
        nxt = [p for p in points if p[0] > x]
        if not nxt:
            out.append(prev[1])
            continue
        nx = min(nxt, key=lambda p: p[0])
        out.append(prev[1] + (x - prev[0]) / (nx[0] - prev[0]) * (nx[1] - prev[1]))
    return out


def lines():
    """The performance A B A da capo: {part: [(start, dur, midi, flags)]} in 32nds."""
    a_end, b_end = A_BARS * GRID, (A_BARS + B_BARS) * GRID
    out = {}
    for p in PARTS:
        notes, total = lily.parse32(os.path.join(SRC, f'{p}.ily'), GRID)
        assert total == b_end, (p, total / GRID)
        perf = []
        for s, d, m, tr, fe in notes:
            fl = (TRILL if tr else 0) | (FERMATA if fe else 0)
            if s < a_end:
                perf.append((s, d, m, fl))
                perf.append((s + b_end, d, m, fl))
            else:
                perf.append((s, d, m, fl))
        out[p] = sorted(perf)
    return out


def bpm_per_beat(n_beats, _interp_beats):
    bpm = _interp_bars(TEMPO, n_beats)
    fb = set()
    for line in lines().values():
        for s, d, m, fl in line:
            if fl & FERMATA:
                fb.update(range(s // BEAT, (s + d - 1) // BEAT + 1))
    for b in fb:
        bpm[b] *= FERMATA_STRETCH
    return bpm


def levels(n_beats):
    return _interp_bars(DYNAMICS, n_beats)
