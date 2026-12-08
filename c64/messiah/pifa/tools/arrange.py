#!/usr/bin/env python3
"""The SID arrangement of the Pifa (Pastoral Symphony) from Handel's Messiah (HWV 56, No. 13), for the shared
player (../sid-player/player.asm). The note text is after the edition by Nicolas Sceaux (CC BY-SA 4.0), so the
music data is CC BY-SA 4.0 too; this program is MIT.

    python3 tools/arrange.py <src dir> <out music.asm> [--json out.json]      (run in c64/messiah/pifa)

Three lines anyway (the pifferari's bagpipe): violin 1 on voice 1 and violin 2 on voice 2, in thirds, both an
octave down (warm, the project's verdict on the first Messiah draft); the bass's drone on voice 3. Viola and
violin 3 double them and are left out. The form as Handel wrote it: A (11 bars), B (10 bars), A da capo,
ending on the fermata. Time in 32nds (the ornaments): the player's semiquaver is our 32nd, its beat a quaver,
so the tempo map is in quavers a minute. Trills (-\\trill) are the note and its upper neighbour alternating
(the player's arpeggio, a step every 5 ticks: about 10 Hz). The interpretation is in the tables below;
INTERPRETATION.md explains it.
"""
import importlib.util
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_spec = importlib.util.spec_from_file_location('messiah_arrange', os.path.join(HERE, '..', 'demo', 'tools', 'arrange.py'))
_m = importlib.util.module_from_spec(_spec)
sys.path.insert(0, os.path.join(HERE, '..', 'demo', 'tools'))
_spec.loader.exec_module(_m)
sys.path.pop(0)
freq_table, fc_hi, asm_bytes = _m.freq_table, _m.fc_hi, _m.asm_bytes

U = 32                       # units a whole note
BAR = 48                     # 12/8
NAMES = {'do': 0, 're': 2, 'mi': 4, 'fa': 5, 'sol': 7, 'la': 9, 'si': 11}
TOK = re.compile(
    r"(?P<mr>R1\.?(?:\*(?P<mrn>\d+))?)"
    r"|(?P<rest>r(?![a-z]))(?P<rd>\d+\.?)?"
    r"|(?P<n>do|re|mi|fa|sol|la|si)(?P<acc>dd|bb|d|b)?(?P<oct>[',]*)!?(?P<d>\d+\.?)?"
    r"|(?P<tie>~)|(?P<trill>\\trill)|(?P<ferm>\\fermata)|(?P<bar>\|)")


def dur(d):
    n = U // int(d.rstrip('.'))
    return n * 3 // 2 if d.endswith('.') else n


def parse(path):
    """[start, duration, midi, trill, fermata] in 32nds; LilyPond do = C3 = MIDI 48 (absolute octaves)."""
    text = re.sub(r'%.*', '', open(path).read())
    text = re.sub(r'\\(?!trill|fermata)[a-zA-Z]+', ' ', text)
    notes, t, d, tie = [], 0, '4', False
    for m in TOK.finditer(text):
        if m.group('mr'):
            t += BAR * int(m.group('mrn') or 1)
        elif m.group('rest'):
            d = m.group('rd') or d
            t += dur(d)
            tie = False
        elif m.group('n'):
            d = m.group('d') or d
            acc = {'d': 1, 'dd': 2, 'b': -1, 'bb': -2}.get(m.group('acc') or '', 0)
            o = m.group('oct')
            midi = 48 + 12 * (o.count("'") - o.count(',')) + NAMES[m.group('n')] + acc
            if tie and notes and notes[-1][2] == midi and notes[-1][0] + notes[-1][1] == t:
                notes[-1][1] += dur(d)
            else:
                notes.append([t, dur(d), midi, False, False])
            tie = False
            t += dur(d)
        elif m.group('tie'):
            tie = True
        elif m.group('trill') and notes:
            notes[-1][3] = True
        elif m.group('ferm') and notes:
            notes[-1][4] = True
    return notes, t


# ---------------------------------------------------------------- the interpretation
A_BARS, B_BARS = 11, 10
# Tempo in quavers a minute (dotted crotchet x 3) at bar breakpoints of the performance (A, B, A da capo),
# linear between. Larghetto, e mezzo piano: a calm siciliano, dotted crotchet about 44.
TEMPO = [(0, 132), (9, 132), (10.5, 120),            # A: the shepherds' piping; a breath before the fermata
         (11, 135), (16, 138), (19, 132), (20.5, 120),  # B: a little more motion towards its high point
         (21, 128), (29, 126), (31, 112), (32, 96)]   # A da capo: softer, slower into the last fermata
FERMATA_STRETCH = 0.7        # the fermata's quavers at 0.7 of the tempo
# Dynamics, a level 0-15 at bar breakpoints: mezzo piano, the B part's swell, the da capo quieter
DYNAMICS = [(0, 7), (6, 8), (10, 7), (11, 7), (15, 9), (18, 9), (21, 6), (28, 6), (32, 4)]

DYN, VIB, METRIC, HR = 1, 2, 4, 8
INSTRUMENTS = {
    #          wave  AD    SR    flags      gate  pw min max spd vib arp boost
    'vln1':  (0x40, 0x5a, 0x0a, DYN | VIB, 0xe8, 6, 6, 8, 1, 24, 5, 0),   # violin 1: pulse, slow bow, vibrato
    'vln2':  (0x20, 0x6a, 0x09, DYN | VIB, 0xe8, 8, 8, 8, 0, 36, 5, 1),   # violin 2: sawtooth, softer
    'drone': (0x10, 0x8c, 0x0a, DYN,       0xe8, 8, 8, 8, 0, 0, 0, 1),    # the drone: triangle, a slow swell
}
INST_ORDER = list(INSTRUMENTS)
OCTAVE_DOWN = {'vln1': 12, 'vln2': 12, 'drone': 0}


def upper_neighbour(midi, in_b):
    scale = {0, 2, 4, 6, 7, 9, 11} if in_b else {0, 2, 4, 5, 7, 9, 11}
    for k in (1, 2):
        if (midi + k) % 12 in scale:
            return midi + k
    return midi + 2


def performance(notes):
    """A, B, A: the notes laid out in performance time; per note its section (B or not)."""
    a_end, b_end = A_BARS * BAR, (A_BARS + B_BARS) * BAR
    out = []
    for s, d, m, tr, fe in notes:
        if s < a_end:
            out.append((s, d, m, tr, fe, False))
            out.append((s + b_end, d, m, tr, fe, False))
        else:
            out.append((s, d, m, tr, fe, True))
    return sorted(out), b_end + a_end


def states(notes, length, inst):
    st = [None] * length
    for s, d, m, tr, fe, in_b in notes:
        m -= OCTAVE_DOWN[inst]
        pitches = (upper_neighbour(m, in_b), m) if tr else (m,)
        for k in range(s, min(s + d, length)):
            if fe and d >= 4 and k == s + d - 1:
                continue                                  # a fermata breathes: its last 32nd silent
            st[k] = (inst, pitches, k == s, s)
    return st


def encode(st):
    out, last, i, n, L = [], None, 0, 0, len(st)
    while i < L:
        s = st[i]
        j = i + 1
        if s is None:
            while j < L and st[j] is None and j - i < 255:
                j += 1
            out += [0x60, j - i]
        else:
            while j < L and st[j] is not None and not st[j][2] and st[j][:2] == s[:2] and j - i < 255:
                j += 1
            if s[0] != last:
                out.append(0x70 + INST_ORDER.index(s[0]))
                last = s[0]
            if len(s[1]) > 1:
                out += [0xc0 + len(s[1])] + [p - 24 for p in s[1]] + [j - i]
            else:
                out += [s[1][0] - 24, j - i]
            n += 1
        i = j
    out.append(0xff)
    return out, n


def interp(points, n, per):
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


def level_tables():
    cut = [900 * (4000 / 900) ** ((lv - 5) / 10) if lv >= 5 else 900 * (lv + 1) / 6 for lv in range(16)]
    return {
        'vol8580': [min(15, round(6 + lv * 0.6)) for lv in range(16)],
        'vol6581': [min(15, round(9 + lv * 0.4)) for lv in range(16)],
        # the melody leads, always (project decision 23 Nov 2026): violin 1's sustain well above violin 2's
        # and the drone's, which stay steady underneath (measured per voice: tools/build.py --solo)
        'sus1': [min(15, round(4 + lv * 0.8)) for lv in range(16)],
        'sus2': [min(15, round(1 + lv * 0.55)) for lv in range(16)],
        'sus3': [min(15, round(1 + lv * 0.6)) for lv in range(16)],
        'res': [max(1, min(3, lv // 4)) for lv in range(16)],
        'fc8580': [fc_hi(h, '8580') for h in cut],
        'fc6581': [fc_hi(h, '6581') for h in cut],
    }


def main():
    args = sys.argv[1:]
    src, out = args[0], args[1]
    jout = args[args.index('--json') + 1] if '--json' in args else None
    parts = {k: parse(os.path.join(src, f'{p}.ily')) for k, p in (('vln1', 'violino1'), ('vln2', 'violino2'), ('drone', 'bassi'))}
    for k, (notes, total) in parts.items():
        assert total == (A_BARS + B_BARS) * BAR, (k, total / BAR)
    streams, length = [], None
    solo = os.environ.get('PIFA_SOLO')                    # a check: one voice alone (1-3), the others rest
    for c, k in enumerate(INST_ORDER):
        perf, length = performance(parts[k][0])
        st = states(perf, length, k)
        if solo and int(solo) != c + 1:
            st = [None] * length
        streams.append(encode(st))
    beats = length // 4                                   # player beats: quavers
    bpm = interp(TEMPO, beats, 12)
    fermata_beats = set()
    for k in INST_ORDER:
        perf, _ = performance(parts[k][0])
        for s, d, m, tr, fe, b in perf:
            if fe:
                fermata_beats.update(range(s // 4, (s + d - 1) // 4 + 1))
    for b in fermata_beats:
        bpm[b] *= FERMATA_STRETCH
    dyn = [round(x) for x in interp(DYNAMICS, beats, 12)]
    inc = [round(65536 * x / 1500) for x in bpm]
    lt = level_tables()
    I = [INSTRUMENTS[k] for k in INST_ORDER]
    asm = [
        '; Pifa (Handel, Messiah HWV 56, No. 13): the music data, after the edition by Nicolas Sceaux (CC BY-SA 4.0);',
        '; this data: CC BY-SA 4.0. Generated by tools/arrange.py (A = 440 Hz, equal temperament); do not edit by hand.',
        f'NBEATS = {beats}',
        asm_bytes('freqLo', [f & 0xff for f in freq_table()]), asm_bytes('freqHi', [f >> 8 for f in freq_table()]),
        asm_bytes('tempoTab', [x for v in inc for x in (v & 0xff, v >> 8)]), asm_bytes('dynTab', dyn),
        asm_bytes('volTab', lt['vol8580'] + lt['vol6581']), asm_bytes('resTab', lt['res']),
        asm_bytes('susTab', lt['sus1'] + lt['sus2'] + lt['sus3']),
        asm_bytes('fcTab', lt['fc8580'] + lt['fc6581']), asm_bytes('kickTab', [20, 8]),
    ]
    for c, name in enumerate(('iWave', 'iAD', 'iSR', 'iFlags', 'iGate', 'iPw', 'iPwMin', 'iPwMax', 'iPwSpd', 'iVib', 'iArp', 'iBoost')):
        asm.append(asm_bytes(name, [x[c] for x in I]))
    for c, (data, _) in enumerate(streams):
        asm.append(asm_bytes(f'stream{c}', data))
    open(out, 'w').write('\n'.join(asm) + '\n')
    summary = {'bars': length / BAR, 'beats': beats, 'seconds': round(sum(60 / x for x in bpm), 1),
               'notes': [n for _, n in streams], 'stream_bytes': [len(d) for d, _ in streams], 'tuning': 'A440 equal',
               # per player beat (a quaver): the bar (12/8, of the performance A B A), the quaver in it, tempo, level
               'plan': [{'bar': b // 12 + 1, 'beat': b % 12 + 1, 'bpm': round(bpm[b], 1), 'level': dyn[b]} for b in range(beats)]}
    if jout:
        json.dump(summary, open(jout, 'w'), indent=1)
    print(json.dumps({k: summary[k] for k in ('bars', 'beats', 'seconds', 'notes', 'stream_bytes')}))


if __name__ == '__main__':
    main()
