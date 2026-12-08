#!/usr/bin/env python3
"""The machine-neutral step of the Messiah demos: score -> event list (JSON).

Shared by the C64 demo (the C64 demo's author, 100 Hz SID player) and the MSX2+ demo (60 Hz FM + PSG driver). Each machine
derives its own ticks from the per-beat bpm; this file holds no ticks.

    python3 events.py <piece> <sceaux src dir> <out.json>        e.g. for_unto_us ~/…/src-nsceaux/AMchorus

Output (all times in the score's own grid units; GRID units a bar, BEAT units a beat):
  piece, title, bars, grid, beat, tuning, seconds (the length with the tempo map)
  lines:  {part: [[start, dur, midi, flags], ...]}    flags: 1 staccato, 2 in a melisma (4+ grid-unit run),
                                                      4 accent (an acclamation), 8 a dynamic mark starts here,
                                                      16 a trill, 32 a fermata
  beats:  [{bar, beat, bpm, level, t}]                one per beat: bpm (crotchets or the beat's unit a
                                                      minute), level 0-15 rounded (the C64 demo's `plan` fields),
                                                      level_f unrounded, t the beat's start in seconds
  accents: [grid positions]
  scenes:  [{bar, beat, name, t}]

The notes are after the edition by Nicolas Sceaux (CC BY-SA 4.0); this program is MIT.
"""
import importlib
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import lily  # noqa: E402

STAC, MEL, ACC, DYN = 1, 2, 4, 8


def interp(points, n_beats):
    """One value per beat from (bar, beat, value) breakpoints, linear between them (the C64 demo's rule)."""
    pts = [((b - 1) * 4 + (bt - 1), v) for b, bt, v in points]
    out = []
    for i in range(n_beats):
        prev = max((p for p in pts if p[0] <= i), key=lambda p: p[0])
        nxt = [p for p in pts if p[0] > i]
        if not nxt or prev[0] == i:
            out.append(prev[1])
            continue
        nx = min(nxt, key=lambda p: p[0])
        out.append(prev[1] + (i - prev[0]) / (nx[0] - prev[0]) * (nx[1] - prev[1]))
    return out


def melisma_ids(notes):
    """Notes inside a run of four or more consecutive single-unit notes."""
    mel, run = set(), []
    for n in notes + [None]:
        if n is not None and n.dur == 1 and (not run or run[-1].start + 1 == n.start):
            run.append(n)
            continue
        if len(run) >= 4:
            mel.update(id(x) for x in run)
        run = [n] if n is not None and n.dur == 1 else []
    return mel


def interp_beats(points, n_beats):
    """interp() for breakpoints given as (beat index, value)."""
    return interp([(b // 4 + 1, b % 4 + 1, v) for b, v in points], n_beats)


def build(piece, src):
    P = importlib.import_module(f'pieces.{piece}')
    beats_per_bar = P.GRID // P.BEAT
    own = getattr(P, 'lines', None)            # a piece with its own reader or note text
    if own:
        if hasattr(P, 'SRC'):
            P.SRC = src
        parsed = own()
        total = getattr(P, 'LENGTH', None) or sum(n[1] for n in next(iter(parsed.values())))
        P.BARS = -(-total // P.GRID)
        n_beats = total // P.BEAT
        bpm = P.bpm_per_beat(n_beats, interp_beats)
        lev = P.levels(n_beats) if hasattr(P, 'levels') else interp_beats(P.DYNAMICS_BEATS, n_beats)
    else:
        n_beats = P.BARS * beats_per_bar
        bpm = [x * P.HOME_BPM / 100 for x in interp(P.TEMPO, n_beats)]
        lev = interp(P.DYNAMICS, n_beats)
    t, beats = 0.0, []
    for b in range(n_beats):
        beats.append({'bar': b // beats_per_bar + 1, 'beat': b % beats_per_bar + 1, 'bpm': round(bpm[b], 3),
                      'level': round(lev[b]), 'level_f': round(lev[b], 3), 't': round(t, 4)})
        t += 60 / bpm[b]
    acc = sorted(((bar - 1) * P.GRID + (bt - 1) * P.BEAT) for bar, bt in P.ACCENTS)
    accset = set(acc)
    lines = {}
    for part in P.PARTS:
        if own:
            lines[part] = [[st, du, mi, int(f) * 32 if isinstance(f, bool) else f] for st, du, mi, f in parsed[part]]
            continue
        notes, total, _marks = lily.parse(os.path.join(src, f'{part}.ily'))
        if total != P.BARS * P.GRID:
            raise SystemExit(f'{part}: {total / P.GRID} bars, expected {P.BARS}')
        mel = melisma_ids(notes)
        lines[part] = [[n.start, n.dur, n.midi,
                        (STAC if n.stac else 0) | (MEL if id(n) in mel else 0) |
                        (ACC if n.start in accset else 0) | (DYN if n.dyn else 0)] for n in notes]
    n_beats_total = len(beats)
    scenes = [{'bar': b, 'beat': bt, 'name': name, 't': beats[min(n_beats_total - 1, (b - 1) * beats_per_bar + bt - 1)]['t']}
              for b, bt, name in getattr(P, 'SCENES', [])]
    return {'piece': piece, 'title': P.TITLE, 'bars': P.BARS, 'grid': P.GRID, 'beat': P.BEAT,
            'tuning': P.TUNING, 'seconds': round(t, 2), 'source': 'after the edition by Nicolas Sceaux (CC BY-SA 4.0)',
            'lines': lines, 'beats': beats, 'accents': acc, 'scenes': scenes}


def grid_time(ev, g):
    """Seconds at grid position g (linear inside a beat)."""
    b = ev['beats']
    i = min(int(g // ev['beat']), len(b) - 1)
    frac = (g - i * ev['beat']) / ev['beat']
    return b[i]['t'] + frac * 60 / b[i]['bpm']


if __name__ == '__main__':
    out = build(sys.argv[1], sys.argv[2])
    with open(sys.argv[3], 'w') as f:
        json.dump(out, f, separators=(',', ':'))
    print(f"{out['title']}: {out['bars']} bars, {out['seconds']} s, "
          + ', '.join(f'{k} {len(v)}' for k, v in out['lines'].items()))
