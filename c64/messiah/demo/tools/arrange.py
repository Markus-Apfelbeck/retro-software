#!/usr/bin/env python3
"""The 3-voice SID arrangement of "For unto us a child is born" (Handel, Messiah HWV 56, No. 12), complete.

The music data is after the edition by Nicolas Sceaux (CC BY-SA 4.0) and is itself CC BY-SA 4.0.
This program is MIT. It writes the player's data file (ACME syntax) and a JSON summary.

    python3 arrange.py <src dir> <out music.asm> [--json out.json]

The interpretation lives in the tables below (INTERPRETATION.md explains every choice):
  SECTIONS  who plays what (the three SID voices per section)
  TEMPO     the tempo map, in crotchets a minute at (bar, beat) breakpoints, interpolated per beat
  DYNAMICS  the dynamics map, a level 0-15 at (bar, beat) breakpoints, interpolated per beat
  ACCENTS   the five acclamations of every "Wonderful, Counsellor" block
  INSTRUMENTS  the SID instruments
"""
import json
import math
import sys

sys.path.insert(0, __file__.rsplit('/', 1)[0])
import score  # noqa: E402

BARS = 99
L = BARS * 16
SUNG = ('vcanto', 'valto', 'vtenore', 'vbasso')
SHORT = {'vcanto': 'S', 'valto': 'A', 'vtenore': 'T', 'vbasso': 'B', 'violino1': 'Vln', 'bassi': 'Bc'}


def pos(bar, beat):
    return (bar - 1) * 16 + (beat - 1) * 4


# ---------------------------------------------------------------- the interpretation
# Sections: (bar, beat, mode). ritor = the violins lead (an octave down), an organ pad holds the harmony;
# auto = the sung lines: the theme or melisma on voice 1, one more sung line on voice 2 (no arpeggios),
#        the organ pad where only one voice sings;
# wonder = the choir's top line on voice 1 with the acclamations accented, the violins' semiquavers on voice 2.
SECTIONS = [(1, 1, 'ritor'), (7, 1, 'auto'), (32, 3, 'wonder'), (38, 1, 'auto'), (48, 3, 'wonder'),
            (54, 1, 'auto'), (67, 3, 'wonder'), (73, 3, 'auto'), (84, 1, 'wonder'), (92, 1, 'ritor')]

# Keys for the continuo's diatonic filling (the music's own accidentals always win).
KEYS = [(1, 'G'), (18, 'D'), (38, 'G'), (54, 'C'), (73, 'G')]
SCALES = {'G': [7, 9, 11, 0, 2, 4, 6], 'D': [2, 4, 6, 7, 9, 11, 1], 'C': [0, 2, 4, 5, 7, 9, 11]}

# Tempo map, linear between breakpoints, one value per beat. The values are relative: 100 is the home
# tempo, HOME_BPM crotchets a minute (draft 1: 100, the HIP tempo; draft 2: 82, the large-choir tradition).
HOME_BPM = 82
TEMPO = [
    (1, 1, 100), (6, 2, 100), (6, 4, 92),                                  # ritornello, the cadence eases
    (7, 1, 100), (13, 4, 100), (17, 4, 103),                               # soprano, tenor; the melisma pushes
    (18, 1, 100), (23, 4, 103), (25, 4, 101),                              # alto, bass; the bass melisma pushes
    (26, 1, 101), (31, 2, 104), (31, 4, 98),                               # "and the government": the build
    (32, 1, 98), (32, 4, 96), (33, 1, 95), (36, 4, 95),                    # Wonderful I: broadened, weighty
    (37, 1, 93), (37, 3, 90), (37, 4, 84),                                 # Prince of Peace, a breath
    (38, 1, 100), (46, 4, 103), (47, 2, 102), (47, 4, 97),
    (48, 1, 97), (48, 4, 95), (49, 1, 95), (52, 4, 95),                    # Wonderful II
    (53, 1, 93), (53, 3, 90), (53, 4, 86),
    (54, 1, 100), (65, 4, 104), (66, 2, 103), (66, 4, 97),
    (67, 1, 96), (67, 4, 95), (68, 1, 94), (71, 4, 94),                    # Wonderful III
    (72, 1, 92), (72, 3, 88), (72, 4, 78),                                 # the breath before the last entries
    (73, 1, 100), (79, 4, 104), (83, 4, 102),                              # the last entries, the stretto
    (84, 1, 98), (84, 3, 96), (84, 4, 80),                                 # the breath before the last Wonderful
    (85, 1, 93), (88, 4, 92), (89, 4, 90), (90, 4, 88),                    # Wonderful IV, broadest
    (91, 1, 86), (91, 2, 82), (91, 4, 72),                                 # the last Prince of Peace
    (92, 1, 100), (97, 4, 100), (98, 1, 98), (98, 4, 90), (99, 1, 86), (99, 4, 68),  # ritornello, final cadence
]

# Dynamics map, level 0-15 (p is about 7, f about 13, the peak 15). Steps (terraces) are two breakpoints
# one beat apart; ramps are the crescendi the entries build.
DYNAMICS = [
    (1, 1, 11), (6, 4, 11),                                                # ritornello: f, the strings
    (7, 1, 7), (11, 4, 7), (12, 1, 8), (17, 4, 9),                         # p: soprano, then tenor
    (18, 1, 8), (25, 4, 10),                                               # alto, bass
    (26, 1, 9), (31, 4, 12),                                               # the government: crescendo
    (32, 3, 13), (33, 1, 14), (36, 4, 14), (37, 4, 12),                    # Wonderful I: f
    (38, 1, 7), (46, 4, 10), (47, 4, 11),                                  # p again, the build
    (48, 3, 13), (49, 1, 14), (53, 4, 13),                                 # Wonderful II
    (54, 1, 8), (60, 4, 11), (61, 1, 9), (66, 4, 11), (67, 1, 12),
    (67, 3, 14), (72, 4, 13),                                              # Wonderful III
    (73, 1, 11), (77, 4, 13), (78, 1, 12), (83, 4, 13),                    # the stretto, all four melismas
    (84, 1, 14), (85, 1, 15), (91, 4, 15),                                 # Wonderful IV: the summit
    (92, 1, 12), (97, 4, 12), (99, 4, 10),                                 # the last ritornello lets go
]

# The five acclamations of every block (bar offset from "Wonderful", beat): Wonderful, Counsellor,
# the mighty God, the everlasting Father, the Prince of Peace.
WONDERFUL = [33, 49, 68, 85]
ACCENT_SHAPE = [(0, 1), (1, 1), (2, 3), (3, 1), (4, 1)]
ACCENTS = {pos(w + db, beat) for w in WONDERFUL for db, beat in ACCENT_SHAPE} | {pos(91, 1)}

# Instruments: wave (control byte without the gate), AD, SR (the release; the sustain too when fixed),
# flags, gate-off point in the note's last semiquaver (phase high byte; $FF: never), pulse width start,
# min, max (high nibble values 0-15), sweep speed, vibrato delay (ticks), arpeggio rate (ticks a note),
# sustain boost (steps added to the level's sustain: the violins sit a little forward).
DYN, VIB, METRIC, HR = 1, 2, 4, 8
# Draft 2 (project decision 22 Nov 2026: "too chirpy, far too fast"): warm timbres, all through the low
# pass, soft attacks, long releases, near-legato gates, pulse near 50 % with slow sweeps; no chord arpeggios.
INSTRUMENTS = {
    #               wave  AD    SR    flags            gate  pw  min max spd vib arp boost
    'lead':        (0x40, 0x49, 0x09, DYN | VIB,        0xf0, 7, 7, 8, 2, 14, 0, 0),   # choir: pulse 44-56 %
    'lead_mel':    (0x40, 0x16, 0x07, DYN | METRIC,     0xe0, 7, 7, 8, 2, 0, 0, 0),
    'vln':         (0x20, 0x29, 0x09, DYN | VIB,        0xf0, 8, 8, 8, 0, 14, 0, 2),   # strings: sawtooth
    'vln_run':     (0x20, 0x16, 0x06, DYN | METRIC,     0xe0, 8, 8, 8, 0, 0, 0, 2),
    'inner':       (0x20, 0x4a, 0x09, DYN | VIB,        0xf8, 8, 8, 8, 0, 30, 0, 1),   # inner voice: sawtooth
    'inner_mel':   (0x20, 0x16, 0x07, DYN | METRIC,     0xe0, 8, 8, 8, 0, 0, 0, 1),
    'pad':         (0x10, 0x8a, 0x0a, DYN,              0xf8, 8, 8, 8, 0, 0, 0, 3),    # organ: triangle
    'bass':        (0x10, 0x2a, 0x08, DYN,              0xf0, 8, 7, 9, 2, 0, 0, 0),    # continuo: triangle, soft under the voices (the tune and the choir lead, 23 Nov 2026)
}
INST_ORDER = list(INSTRUMENTS)


def interp(points, n_beats):
    """One value per beat from (bar, beat, value) breakpoints, linear between them."""
    pts = [((b - 1) * 4 + (bt - 1), v) for b, bt, v in points]
    out = []
    for i in range(n_beats):
        prev = max((p for p in pts if p[0] <= i), key=lambda p: p[0])
        nxt = [p for p in pts if p[0] > i]
        if not nxt or prev[0] == i:
            out.append(prev[1])
            continue
        nx = min(nxt, key=lambda p: p[0])
        f = (i - prev[0]) / (nx[0] - prev[0])
        out.append(prev[1] + f * (nx[1] - prev[1]))
    return out


def lookup(table, bar):
    return [v for b, v in table if b <= bar][-1]


def mode_at(i):
    m = 'ritor'
    for b, bt, mm in SECTIONS:
        if pos(b, bt) <= i:
            m = mm
    return m


# ---------------------------------------------------------------- the score
def grid(notes):
    g = [None] * L
    for n in notes:
        for k in range(n.start, min(n.start + n.dur, L)):
            g[k] = n
    return g


def melisma_notes(notes):
    """Notes inside a run of four or more consecutive semiquavers."""
    mel, run = set(), []
    for n in notes + [None]:
        if n is not None and n.dur == 1 and (not run or run[-1].start + 1 == n.start):
            run.append(n)
            continue
        if len(run) >= 4:
            mel.update(id(x) for x in run)
        run = [n] if n is not None and n.dur == 1 else []
    return mel


def build(parts):
    G = {p: grid(parts[p][0]) for p in parts}
    MEL = {p: melisma_notes(parts[p][0]) for p in parts}

    def active(p, i0, i1):
        return [G[p][k] for k in range(i0, i1) if G[p][k] is not None]

    def doubles_bass(i0, i1):
        """True when the sung bass doubles the continuo in this beat (same pitch class at every 16th)."""
        b, c = G['vbasso'], G['bassi']
        hits = [(b[k].midi - c[k].midi) % 12 == 0 for k in range(i0, i1) if b[k] and c[k]]
        return bool(hits) and all(hits)

    # per beat: (lead part, inner kind, inner sources)
    plan = []
    for beat in range(BARS * 4):
        i0, i1 = beat * 4, beat * 4 + 4
        mode = mode_at(i0)
        sung = [p for p in SUNG if active(p, i0, i1)]
        mel = [p for p in sung if any(id(n) in MEL[p] for n in active(p, i0, i1))]
        mean = {p: sum(n.midi for n in active(p, i0, i1)) / len(active(p, i0, i1)) for p in sung}
        if mode == 'ritor':
            plan.append(('violino1', 'pad', ()))
            continue
        if mode == 'wonder':
            plan.append((max(sung, key=lambda p: mean[p]) if sung else None, 'line', ('violino1',)))
            continue
        if mel:
            lead = max(mel, key=lambda p: mean[p])
        elif sung:
            lead = max(sung, key=lambda p: mean[p])
        else:
            lead = 'violino1' if active('violino1', i0, i1) else None
        others = [p for p in sung if p != lead and not (p == 'vbasso' and doubles_bass(i0, i1))]
        others.sort(key=lambda p: -mean[p])
        omel = [p for p in others if p in mel]
        if omel:
            plan.append((lead, 'line', (omel[0],)))
        elif others:
            plan.append((lead, 'line', (others[0],)))
        else:
            plan.append((lead, 'pad', ()))

    # per 16th states: (inst, pitches tuple, onset, accent) or None
    def line_state(p, i, kind):
        n = G[p][i] if p else None
        if n is None:
            return None
        k = i - n.start
        if n.stac and k >= max(1, n.dur // 2):
            return None
        mel = id(n) in MEL[p] or n.dur == 1
        if p == 'violino1':
            # the violins an octave down: out of the shrill top, a viola-like warmth
            return ('vln_run' if mel else 'vln', (n.midi - 12,), k == 0, id(n))
        if kind == 'lead':
            inst = 'lead_mel' if mel or n.stac else 'lead'
        else:
            inst = 'inner_mel' if mel or n.stac else 'inner'
        return (inst, (n.midi,), k == 0, id(n))

    def key_fill(i, pcs, bass_pc):
        scale = SCALES[lookup(KEYS, i // 16 + 1)]
        chord = set(pcs)
        if bass_pc in scale:
            d = scale.index(bass_pc)
            for step in (2, 4):
                cand = scale[(d + step) % 7]
                if len(chord) >= 3:
                    break
                if all(min((cand - c) % 12, (c - cand) % 12) != 1 for c in chord):
                    chord.add(cand)
        return chord

    v1, v2, v3 = [], [], []
    prev_pad = None
    for i in range(L):
        lead, kind, src = plan[i // 4]
        v1.append(line_state(lead, i, 'lead'))
        bn = G['bassi'][i]
        v3.append(('bass', (bn.midi,), bn.start == i, id(bn)) if bn else None)
        if kind == 'line':
            v2.append(line_state(src[0], i, 'inner'))
            prev_pad = None
            continue
        # the organ pad: one held chord tone (not the bass's, not the melody's when it can avoid it),
        # moved to the nearest chord tone only when the harmony changes
        if bn is None:
            v2.append(None)
            prev_pad = None
            continue
        upper = [G[p][i] for p in SUNG + ('violino1',) if G[p][i] is not None]
        pcs = key_fill(i, {n.midi % 12 for n in upper} | {bn.midi % 12}, bn.midi % 12)
        mel_pc = v1[-1][1][0] % 12 if v1[-1] else None
        cands = [pc for pc in pcs if pc != bn.midi % 12 and pc != mel_pc] or \
                [pc for pc in pcs if pc != bn.midi % 12] or list(pcs)
        pitches = [m for m in range(52, 68) if m % 12 in cands]
        if prev_pad is not None and prev_pad % 12 in cands:
            pad = prev_pad
        else:
            ref = prev_pad if prev_pad is not None else 60
            pad = min(pitches, key=lambda m: (abs(m - ref), m))
        v2.append(('pad', (pad,), pad != prev_pad, ('pad', pad)))
        prev_pad = pad
    # the source changes at a beat boundary: a note continuing from another voice restarts
    for ch in (v1, v2):
        for i in range(1, L):
            if ch[i] and ch[i - 1] and ch[i][3] != ch[i - 1][3] and not ch[i][2]:
                ch[i] = ch[i][:2] + (True,) + ch[i][3:]
    return plan, v1, v2, v3


def encode(states, accent_ok):
    """The channel's byte stream: $00-$5F note (pitch = MIDI - 24) + duration; $60 rest + duration;
    $70+i instrument; $80 accent for the next note; $C0+n chord of n pitches + duration; $FF end."""
    out, last_inst, i = [], None, 0
    events = []
    while i < L:
        s = states[i]
        j = i + 1
        if s is None:
            while j < L and states[j] is None:
                j += 1
        else:
            while j < L and states[j] is not None and not states[j][2] and states[j][:2] == s[:2]:
                j += 1
        events.append((i, j - i, s))
        i = j
    for start, dur, s in events:
        while dur > 0:
            d = min(dur, 120)
            if s is None:
                out += [0x60, d]
            else:
                inst, pitches = s[0], s[1]
                if inst != last_inst:
                    out.append(0x70 + INST_ORDER.index(inst))
                    last_inst = inst
                if accent_ok and start in ACCENTS:
                    out.append(0x80)
                if len(pitches) == 1:
                    out += [pitches[0] - 24, d]
                else:
                    out += [0xc0 + len(pitches)] + [p - 24 for p in pitches] + [d]
            dur -= d
            start += d
            if s is not None and dur > 0:
                s = (s[0], s[1], True, s[3])
    out.append(0xff)
    return out, events


# ---------------------------------------------------------------- the SID side
PAL = 985248


def freq_table():
    """A = 440 Hz, equal temperament (project decision, 22 Nov 2026), PAL clock."""
    return [min(0xffff, round(440.0 * 2 ** ((idx + 24 - 69) / 12) * 16777216 / PAL)) for idx in range(96)]


def fc_hi(hz, rev):
    """The cutoff register's high byte for a cutoff frequency, after the curves of chip.mos6581."""
    if rev == '8580':
        fmax = 2.6e-5 / 2200e-12 * 1.1
        x = (hz - fmax / 512) / (fmax - fmax / 512) * 2047
    else:
        y = 2 * (hz - 341) / 14978 - 1
        x = 773 + 306 * math.atanh(max(-0.999, min(0.999, y)))
    return max(0, min(255, round(x / 8)))


def level_tables():
    cut = [1000 * (4500 / 1000) ** ((lv - 7) / 8) if lv >= 7 else 1000 * (lv + 1) / 8 for lv in range(16)]
    return {
        # the 8580 (the voicing): the master volume follows the level (10 at p, 15 at the summit). The
        # 6581 fallback moves it in a narrow range, 12-15 (one-step changes only at the terraces): its
        # volume register steps click (the DC step of the 6581's digis) and its filtered output is about
        # 4 dB quieter. Held at 15 throughout, its arc measured flat (0.75 against the plan).
        'vol8580': [min(15, round(6 + lv * 0.6)) for lv in range(16)],
        'vol6581': [min(15, round(9 + lv * 0.4)) for lv in range(16)],
        # the tune and the choir lead, always (project decision 23 Nov 2026): voice 1's sustain well above
        # voices 2 and 3 at every level, which stay steady underneath and never duck when voices enter
        # (measured per voice with ARRANGE_SOLO: each voice alone, its loudness)
        'sus1': [min(15, round(3 + lv * 0.85)) for lv in range(16)],
        'sus2': [min(15, round(1 + lv * 0.52)) for lv in range(16)],
        'sus3': [min(15, round(lv * 0.55)) for lv in range(16)],
        'res': [max(1, min(4, lv // 3)) for lv in range(16)],
        'fc6581': [fc_hi(h, '6581') for h in cut],
        'fc8580': [fc_hi(h, '8580') for h in cut],
        'cut_hz': [round(h) for h in cut],
    }


def asm_bytes(label, data, per=16):
    lines = [f'{label}']
    for k in range(0, len(data), per):
        lines.append('        !byte ' + ','.join(f'${b:02x}' for b in data[k:k + per]))
    return '\n'.join(lines)


def main():
    args = sys.argv[1:]
    src, out = args[0], args[1]
    jout = args[args.index('--json') + 1] if '--json' in args else None
    parts = score.load(src)
    for p, (_, total, _) in parts.items():
        assert total == L, (p, total)
    plan, v1, v2, v3 = build(parts)
    import os
    solo = os.environ.get('ARRANGE_SOLO')                 # a check: one voice alone (1-3), the others rest
    if solo:
        v1, v2, v3 = [v if int(solo) == k + 1 else [None] * len(v) for k, v in enumerate((v1, v2, v3))]
    s1, e1 = encode(v1, True)
    s2, e2 = encode(v2, False)
    s3, e3 = encode(v3, True)
    beats = BARS * 4
    bpm = [x * HOME_BPM / 100 for x in interp(TEMPO, beats)]
    dyn = [round(x) for x in interp(DYNAMICS, beats)]
    inc = [round(65536 * b / 1500) for b in bpm]  # a semiquaver's share of a 100 Hz tick, 16-bit
    tempo_bytes = [x for v in inc for x in (v & 0xff, v >> 8)]
    lt = level_tables()
    ft = freq_table()
    I = [INSTRUMENTS[k] for k in INST_ORDER]
    kick = {'6581': 8, '8580': 20}
    asm = [
        '; "For unto us a child is born" (G. F. Handel, Messiah HWV 56, No. 12): the music data.',
        '; After the edition by Nicolas Sceaux (CC BY-SA 4.0). This data file is CC BY-SA 4.0.',
        '; Generated by tools/arrange.py (A = 440 Hz, equal temperament); do not edit by hand.',
        f'NBEATS = {beats}',
        asm_bytes('freqLo', [f & 0xff for f in ft]), asm_bytes('freqHi', [f >> 8 for f in ft]),
        asm_bytes('tempoTab', tempo_bytes), asm_bytes('dynTab', dyn),
        asm_bytes('volTab', lt['vol8580'] + lt['vol6581']), asm_bytes('resTab', lt['res']),
        asm_bytes('susTab', lt['sus1'] + lt['sus2'] + lt['sus3']),
        asm_bytes('fcTab', lt['fc8580'] + lt['fc6581']),
        asm_bytes('kickTab', [kick['8580'], kick['6581']]),
    ]
    for k, name in enumerate(('iWave', 'iAD', 'iSR', 'iFlags', 'iGate', 'iPw', 'iPwMin', 'iPwMax', 'iPwSpd', 'iVib', 'iArp', 'iBoost')):
        asm.append(asm_bytes(name, [x[k] for x in I]))
    asm += [asm_bytes('stream0', s1), asm_bytes('stream1', s2), asm_bytes('stream2', s3)]
    open(out, 'w').write('\n'.join(asm) + '\n')
    secs = sum(60 / b for b in bpm)
    summary = {
        'bars': BARS, 'beats': beats, 'seconds': round(secs, 1), 'tuning': 'A440 equal',
        'stream_bytes': [len(s1), len(s2), len(s3)], 'events': [len(e1), len(e2), len(e3)],
        'notes': [sum(1 for e in ev if e[2] is not None) for ev in (e1, e2, e3)],
        'levels': lt,
        'plan': [{'bar': b // 4 + 1, 'beat': b % 4 + 1, 'lead': SHORT.get(p[0], '-') if p[0] else '-', 'inner': p[1],
                  'src': [SHORT[s] for s in p[2]], 'bpm': round(bpm[b], 1), 'level': dyn[b]} for b, p in enumerate(plan)],
    }
    if jout:
        json.dump(summary, open(jout, 'w'), indent=1)
    print(json.dumps({k: summary[k] for k in ('bars', 'seconds', 'tuning', 'stream_bytes', 'notes')}))


if __name__ == '__main__':
    main()
