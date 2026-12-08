"""Handel, Messiah HWV 56, No. 18, "Rejoice greatly, O daughter of Zion": the air for soprano in Sceaux's edition,
the 12/8 version (B flat major, Allegro), complete with the da capo: A (to the fine, 91 bars and a dotted
crotchet), B ("He is the righteous Saviour ... and he shall speak peace", to bar 113), A da capo to the fine.

The reading agreed by the C64 demo's author and the MSX2+ demo's author (23 Nov 2026; project decision: the 12/8 version complete):
- A at a dotted crotchet of about 54 (quavers 162), the runs light and detached; short breaths before "Rejoice"
  re-enters (bars 8, 43, 85) and at the end of the first solo (36); Sceaux's Adagio at bar 83.25 (the cadence
  before the last ritornello, about half tempo), a tempo again for the ritornello;
- B calmer, a dotted crotchet of about 48, p, a rallentando into Sceaux's Adagio at bar 111;
- the da capo a tempo, a little brighter (the soprano's level one higher), broadening into the fine.
- Terraces: f ritornelli and entries, mf the runs, B p/mp; the soprano always on top, the strings steady.
TEMPO (quavers a minute) and DYNAMICS at bar breakpoints of the performance (bars 0-91.25 A, 91.25-113 B,
113-204.25 A da capo), as the Pifa's spec. Time in 32nds; a beat is a quaver.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import lily  # noqa: E402

TITLE = 'Rejoice greatly'
SOURCE_DIR = 'ATairSoprano'
GRID = 48
BEAT = 4
PARTS = ('vsoprano', 'violino1', 'violino2', 'bassi')
TUNING = 'A440 equal'
FINE = 91 * GRID + 12               # the fine: a dotted crotchet into bar 92
TOTAL = 113 * GRID
DC = 113                            # the da capo starts at this performance bar
LENGTH = TOTAL + FINE               # the performance in 32nds

_A = [(0, 162), (7.6, 162), (8, 146), (8.05, 162),          # the ritornello, a breath, "Rejoice"
      (35.7, 162), (36, 150), (36.05, 162),                 # the end of the first solo
      (42.6, 162), (43, 146), (43.05, 162),                 # a breath before "Rejoice" re-enters
      (82.9, 162), (83.25, 92), (84, 84), (84.6, 162),      # Sceaux's Adagio, then a tempo
      (90.6, 162)]
TEMPO = (_A + [(91.25, 150),                                # the fine, the first time only a breath
               (91.3, 144), (108, 144), (110, 128), (111, 92), (112.5, 84), (112.95, 100)]   # B, rall., Adagio
         + [(DC + b, v) for b, v in _A] + [(DC + 91.25, 120)])                             # da capo, broadening
_AD = [(0, 12), (7.9, 12), (8, 11), (14, 10), (16, 11), (24, 10), (25, 11), (35, 10), (36, 12), (42.9, 12),
       (43, 11), (53, 10), (55, 11), (74, 10), (76, 11), (83, 10), (84.6, 12), (91, 12)]
DYNAMICS = (_AD + [(91.3, 7), (100, 8), (108, 7), (112.9, 6)]
            + [(DC + b, min(15, v + 1)) for b, v in _AD] + [(DC + 91.25, 12)])
ACCENTS = []
TRILL, FERMATA = 16, 32
SRC = None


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
    """The performance: A, B, A da capo to the fine: {part: [(start, dur, midi, flags)]} in 32nds."""
    out = {}
    for p in PARTS:
        notes, total = lily.parse_full(os.path.join(SRC, f'{p}.ily'))
        assert total == TOTAL, (p, total / GRID)
        perf = []
        for s, d, m, tr, fe in notes:
            fl = (TRILL if tr else 0) | (FERMATA if fe else 0)
            perf.append((s, d, m, fl))
            if s < FINE:
                perf.append((s + TOTAL, min(d, FINE - s), m, fl))
        out[p] = sorted(perf)
    return out


def bpm_per_beat(n_beats, _interp_beats):
    return _interp_bars(TEMPO, n_beats)


def levels(n_beats):
    return _interp_bars(DYNAMICS, n_beats)
