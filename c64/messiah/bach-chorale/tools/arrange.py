#!/usr/bin/env python3
"""The SID arrangement of Bach's closing chorale of the St John Passion, "Ach Herr, lass dein lieb
Engelein" (BWV 245/40), for the shared player (../sid-player/player.asm). MIT (the code); the note text
is our transcription of the Bach-Gesellschaft edition (public domain; chorale.py, CC0).

    python3 tools/arrange.py <out music.asm> [--json out.json]        (run in c64/messiah/bach-chorale)

Four voices on three: the soprano on voice 1, the bass on voice 3, and on voice 2 one held inner voice,
the alto or the tenor, chosen beat by beat (the one that completes the chord, a dissonance first, with
a preference for staying). No arpeggios. The interpretation (tempo map with fermatas, dynamics map,
instruments) is in the tables below; INTERPRETATION.md explains it.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, HERE)
import importlib.util  # noqa: E402
import chorale as score  # noqa: E402  (our note text)

# the Messiah's SID helpers (frequency table, cutoff curves, ACME byte lines), loaded by path
_spec = importlib.util.spec_from_file_location('messiah_arrange', os.path.join(HERE, '..', 'demo', 'tools', 'arrange.py'))
_m = importlib.util.module_from_spec(_spec)
sys.path.insert(0, os.path.join(HERE, '..', 'demo', 'tools'))
_spec.loader.exec_module(_m)
sys.path.pop(0)
freq_table, fc_hi, asm_bytes = _m.freq_table, _m.fc_hi, _m.asm_bytes

V = {v: score.notes(v) for v in 'SATB'}
L = sum(n[1] for n in V['S'])
BEATS = L // 4
EB_SCALE = {3, 5, 7, 8, 10, 0, 2}

# The performance in beats: the Stollen (0-27), its repeat (28-55), the Abgesang (56-111).
# Tempo (crotchets a minute) at beat breakpoints, linear between; fermata beats are then slowed.
# Draft 2 (project decision, 22 Nov 2026): more flowing, after the historically informed readings
# (Gardiner): home tempo 74, fermatas as a breath rather than a hold. Draft 1: 60, fermatas two beats.
TEMPO = [(0, 74), (17, 76), (21, 72), (27, 68),          # "Ach Herr ... in Abrahams Schoss tragen"
         (28, 70), (55, 64),                             # "Den Leib ... ruhn bis am jüngsten Tage": sleep
         (56, 76), (75, 78), (84, 74), (95, 72),         # "Alsdann vom Tod erwecke mich": the awakening
         (100, 72), (104, 70), (108, 64), (111, 56)]     # "ich will dich preisen ewiglich"
FERMATA_STRETCH = 0.8        # a fermata beat a little longer (1.25 beats), the breath in its last semiquaver
FINAL_STRETCH = 0.6          # the last chord
DYNAMICS = [(0, 8), (17, 10), (20, 10), (27, 8),         # mp, the swell to "Abrahams Schoss"
            (28, 6), (55, 5),                            # the repeat: p, darker
            (56, 12), (63, 12), (71, 13), (84, 12),      # f: the terrace at "Alsdann"
            (88, 13), (96, 14), (104, 14), (106, 15), (111, 15)]  # "erhöre mich" twice; "ewiglich"

DYN, VIB, METRIC, HR = 1, 2, 4, 8
INSTRUMENTS = {
    #          wave  AD    SR    flags      gate  pw min max spd vib arp boost
    'sop':   (0x40, 0x49, 0x09, DYN | VIB, 0xe8, 7, 7, 8, 2, 20, 0, 0),   # soprano: pulse 44-56 %
    'inner': (0x20, 0x59, 0x09, DYN | VIB, 0xe8, 8, 8, 8, 0, 35, 0, 1),   # alto/tenor: sawtooth
    'bass':  (0x10, 0x3a, 0x08, DYN,       0xe8, 8, 7, 9, 1, 0, 0, 0),    # bass: triangle, soft under the melody (23 Nov 2026)
}
INST_ORDER = list(INSTRUMENTS)


def interp(points, n):
    out = []
    for i in range(n):
        prev = max((p for p in points if p[0] <= i), key=lambda p: p[0])
        nxt = [p for p in points if p[0] > i]
        if not nxt:
            out.append(prev[1])
            continue
        nx = min(nxt, key=lambda p: p[0])
        out.append(prev[1] + (i - prev[0]) / (nx[0] - prev[0]) * (nx[1] - prev[1]))
    return out


def grid(notes):
    g = [None] * L
    for n in notes:
        for k in range(n[0], n[0] + n[1]):
            g[k] = n
    return g


G = {v: grid(V[v]) for v in 'SATB'}


def fermata_beats():
    fb = set()
    for v in 'SATB':
        for s, d, m, f in V[v]:
            if f:
                fb.update(range(s // 4, (s + d - 1) // 4 + 1))
    return fb


def choose_inner():
    """Per beat: 'A' or 'T', the inner voice that voice 2 holds."""
    plan, prev = [], 'A'
    for b in range(BEATS):
        i0 = b * 4
        outer = {G['S'][i0][2] % 12, G['B'][i0][2] % 12}
        bass = G['B'][i0][2] % 12
        sc = {}
        for v in 'AT':
            n = G[v][i0]
            pc = n[2] % 12
            s = 3 if pc not in outer else 0
            if (pc - bass) % 12 in (1, 2, 5, 6, 10, 11) or pc not in EB_SCALE:
                s += 2                                       # the dissonance or the chromatic note
            if any(G[v][k] is not G[v][k - 1] for k in range(i0 + 1, i0 + 4)):
                s += 1                                       # it moves inside the beat
            if v == prev:
                s += 2.0                                     # stay: a held voice, few changes
            sc[v] = s
        prev = max('AT', key=lambda v: (sc[v], v == 'A'))
        plan.append(prev)
    return plan


def states():
    inner = choose_inner()
    ch = {1: [], 2: [], 3: []}
    for i in range(L):
        for c, v in ((1, 'S'), (2, inner[i // 4]), (3, 'B')):
            n = G[v][i]
            s, d, m, f = n
            # a fermata note breathes: its last semiquaver is silent
            if f and d >= 2 and i == s + d - 1:
                ch[c].append(None)
                continue
            inst = {1: 'sop', 2: 'inner', 3: 'bass'}[c]
            ch[c].append((inst, m, i == s, (v, s)))
    for c in (1, 2):
        st = ch[c]
        for i in range(1, L):
            if st[i] and st[i - 1] and st[i][3] != st[i - 1][3]:
                st[i] = st[i][:2] + (True,) + st[i][3:]
    return inner, ch


def encode(st):
    out, last, i, n = [], None, 0, 0
    while i < L:
        s = st[i]
        j = i + 1
        if s is None:
            while j < L and st[j] is None and j - i < 255:
                j += 1
            out += [0x60, j - i]
        else:
            while j < L and st[j] is not None and not st[j][2] and st[j][:2] == s[:2]:
                j += 1
            if s[0] != last:
                out.append(0x70 + INST_ORDER.index(s[0]))
                last = s[0]
            out += [s[1] - 24, j - i]
            n += 1
        i = j
    out.append(0xff)
    return out, n


def level_tables():
    cut = [900 * (4000 / 900) ** ((lv - 5) / 10) if lv >= 5 else 900 * (lv + 1) / 6 for lv in range(16)]
    return {
        'vol8580': [min(15, round(6 + lv * 0.6)) for lv in range(16)],
        'vol6581': [min(15, round(9 + lv * 0.4)) for lv in range(16)],
        # the melody (the soprano) leads, always (project decision 23 Nov 2026): measured per voice with
        # ARRANGE_SOLO
        'sus1': [min(15, round(3 + lv * 0.85)) for lv in range(16)],
        'sus2': [min(15, round(1 + lv * 0.52)) for lv in range(16)],
        'sus3': [min(15, round(lv * 0.55)) for lv in range(16)],
        'res': [max(1, min(3, lv // 4)) for lv in range(16)],
        'fc8580': [fc_hi(h, '8580') for h in cut],
        'fc6581': [fc_hi(h, '6581') for h in cut],
        'cut_hz': [round(h) for h in cut],
    }


def main():
    args = sys.argv[1:]
    out = args[0]
    jout = args[args.index('--json') + 1] if '--json' in args else None
    score.check()
    inner, ch = states()
    solo = os.environ.get('ARRANGE_SOLO')                 # a check: one voice alone (1-3), the others rest
    if solo:
        ch = {c: (ch[c] if int(solo) == c else [None] * len(ch[c])) for c in (1, 2, 3)}
    streams = [encode(ch[c]) for c in (1, 2, 3)]
    fb = fermata_beats()
    bpm = interp(TEMPO, BEATS)
    for b in fb:
        bpm[b] *= FINAL_STRETCH if b >= BEATS - 3 else FERMATA_STRETCH
    dyn = [round(x) for x in interp(DYNAMICS, BEATS)]
    inc = [round(65536 * x / 1500) for x in bpm]
    lt = level_tables()
    I = [INSTRUMENTS[k] for k in INST_ORDER]
    asm = [
        '; "Ach Herr, lass dein lieb Engelein" (J. S. Bach, St John Passion BWV 245, No. 40): the music data.',
        '; Note text transcribed from the Bach-Gesellschaft edition (public domain); this data: CC0 1.0.',
        '; Generated by tools/arrange.py (A = 440 Hz, equal temperament); do not edit by hand.',
        f'NBEATS = {BEATS}',
        asm_bytes('freqLo', [f & 0xff for f in freq_table()]), asm_bytes('freqHi', [f >> 8 for f in freq_table()]),
        asm_bytes('tempoTab', [x for v in inc for x in (v & 0xff, v >> 8)]), asm_bytes('dynTab', dyn),
        asm_bytes('volTab', lt['vol8580'] + lt['vol6581']), asm_bytes('resTab', lt['res']),
        asm_bytes('susTab', lt['sus1'] + lt['sus2'] + lt['sus3']),
        asm_bytes('fcTab', lt['fc8580'] + lt['fc6581']), asm_bytes('kickTab', [20, 8]),
    ]
    for k, name in enumerate(('iWave', 'iAD', 'iSR', 'iFlags', 'iGate', 'iPw', 'iPwMin', 'iPwMax', 'iPwSpd', 'iVib', 'iArp', 'iBoost')):
        asm.append(asm_bytes(name, [x[k] for x in I]))
    for k, (s, _) in enumerate(streams):
        asm.append(asm_bytes(f'stream{k}', s))
    open(out, 'w').write('\n'.join(asm) + '\n')
    secs = sum(60 / x for x in bpm)
    summary = {'beats': BEATS, 'seconds': round(secs, 1), 'tuning': 'A440 equal',
               'notes': [n for _, n in streams], 'stream_bytes': [len(s) for s, _ in streams],
               'inner_changes': sum(1 for a, b in zip(inner, inner[1:]) if a != b),
               # beats where voice 2 doubles the soprano's or bass's note while the other inner voice had the missing one
               'incomplete_beats': sum(1 for b, v in enumerate(inner)
                                       if G[v][b * 4][2] % 12 in {G['S'][b * 4][2] % 12, G['B'][b * 4][2] % 12}
                                       and G['T' if v == 'A' else 'A'][b * 4][2] % 12 not in {G['S'][b * 4][2] % 12, G['B'][b * 4][2] % 12}),
               'inner': ''.join(inner), 'levels': lt,
               'plan': [{'bar': b // 4 + 1, 'beat': b % 4 + 1, 'bpm': round(bpm[b], 1), 'level': dyn[b], 'inner': inner[b]}
                        for b in range(BEATS)]}
    if jout:
        json.dump(summary, open(jout, 'w'), indent=1)
    print(json.dumps({k: summary[k] for k in ('beats', 'seconds', 'notes', 'inner_changes', 'incomplete_beats')}))


if __name__ == '__main__':
    main()
