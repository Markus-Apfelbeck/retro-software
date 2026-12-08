"""J. S. Bach, Johannes-Passion BWV 245, No. 40, the closing chorale "Ach Herr, lass dein lieb Engelein".

The note text and the form are the C64 demo's transcription from the Bach-Gesellschaft-Ausgabe XII/1 (1863),
pp. 131-132 (c64/messiah/bach-chorale/chorale.py; CC0 1.0), copied unchanged; so are his draft-2 reading
(TEMPO and DYNAMICS at beat indexes, the fermatas a breath: 1.25 beats, the last chord 1.67) from
c64/messiah/bach-chorale/tools/arrange.py. In the demos it is the end credits "In Memoriam Roland", played quietly.
"""

TITLE = 'Ach Herr, lass dein lieb Engelein (BWV 245/40)'
SOURCE_DIR = None                # no LilyPond source: the transcription below
GRID = 16
BEAT = 4
PARTS = ('S', 'A', 'T', 'B')
TUNING = 'A440 equal'
HOME_BPM = 100                   # the TEMPO values below are absolute crotchets a minute

S = [
    'Eb5:4',
    'D5:4 C5:4 Bb4:4 Ab4:2 G4:2',
    'C5:4 C5:4 Bb4:4^ Eb5:4',
    'D5:4 C5:4 Bb4:4 Ab4:2 G4:2',
    'C5:4 C5:4 Bb4:4^ Bb4:4',
    'C5:4 D5:4 Eb5:2 F5:2 G5:4',
    'F5:4 Eb5:8 D5:4',
    'Eb5:12',
    # the Abgesang: "Alsdann vom Tod erwecke mich ..."
    'Eb5:4',
    'Eb5:4 F5:4 Eb5:2 D5:2 C5:2 D5:2',
    'Eb5:4 Eb5:4 D5:4^ D5:4',
    'Eb5:4 F5:4 Eb5:2 D5:2 C5:2 D5:2',
    'Eb5:2 G5:2 F5:4 D5:4^ G5:4',
    'G5:4 G5:4 F5:4 Eb5:4',
    'Eb5:4 D5:4 Eb5:4^ D5:4',
    'Eb5:4 D5:4 C5:4 Bb4:4',
    'Bb4:4 A4:4 Bb4:4^ G5:4',
    'F5:4 Eb5:4 D5:4^ G5:4',
    'Ab5:2 G5:2 F5:4 G5:4 Eb5:4',
    'Eb5:4 D5:4 Eb5:4^ Eb5:4',
    'Eb5:4 Eb5:4 F5:4 Eb5:4',
    'Eb5:12 D5:4',
    'Eb5:12^',
]
A = [
    'Bb4:4',
    'Bb4:4 G4:4 G4:4 F4:2 Eb4:2',
    'Eb4:4 Ab4:4 G4:4^ G4:4',
    'G4:2 F4:2 Eb4:2 F4:2 G4:2 F4:2 Eb4:2 D4:2',
    'Eb4:2 F4:2 F4:4 G4:4^ G4:4',
    'Ab4:2 C5:2 Bb4:2 Ab4:2 G4:2 F4:2 Eb4:4',
    'F4:8 G4:4 Ab4:4',
    'G4:12',
    'G4:4',
    'Ab4:4 Ab4:4 G4:6 G4:2',
    'F4:2 G4:2 A4:4 Bb4:4^ Bb4:4',
    'Bb4:4 Ab4:4 G4:4 Ab4:4',
    'Bb4:4 C5:4 Bb4:4^ Bb4:4',
    'Bb4:4 C5:4 C5:4 Ab4:4',
    'G4:4 F4:4 G4:4^ Ab4:4',
    'G4:4 F4:2 Bb4:2 G4:4 G4:4',
    'G4:4 F4:4 F4:4^ Eb4:4',
    'F4:2 G4:1 Ab4:1 G4:2 A4:2 B4:4^ C5:4',
    'C5:4 B4:2 C5:2 G4:4 G4:4',
    'Gb4:2 F4:2 F4:4 G4:4^ G4:4',
    'Ab4:4 Ab4:4 Ab4:4 G4:4',
    'F4:8 F4:8',
    'G4:12^',
]
T = [
    'G4:4',
    'F4:4 Eb4:4 D4:4 Db4:4',
    'C4:2 Bb3:2 C4:2 D4:2 Eb4:4^ G3:2 Ab3:2',
    'Bb3:4 C4:2 D4:2 Eb4:4 Ab3:2 Bb3:2',
    'C4:2 Eb4:2 D4:2 C4:2 D4:4^ Eb4:4',
    'Eb4:2 Ab4:2 G4:2 F4:2 Eb4:2 Bb3:2 Db4:4',
    'C4:8 Bb3:8',
    'Bb3:12',
    'Bb3:4',
    'C4:4 C4:4 C4:2 D4:2 Eb4:2 D4:2',
    'C4:4 F4:4 F4:4^ F4:4',
    'Bb3:4 Bb3:4 Bb3:4 F4:4',
    'Eb4:2 D4:2 C4:4 F4:4^ Eb4:4',
    'Eb4:4 Eb4:4 F4:4 F4:4',
    'Bb3:4 Bb3:4 Bb3:4^ F4:4',
    'Bb3:2 C4:2 D4:4 Eb4:4 D4:4',
    'Eb4:2 D4:2 C4:4 D4:4^ Bb3:2 C4:2',
    'D4:4 Eb4:2 C4:2 G4:4^ C4:4',
    'F4:2 Eb4:2 D4:2 C4:2 D4:4 C4:4',
    'C4:4 Bb3:4 Bb3:4^ Db4:4',
    'C4:2 D4:2 Eb4:4 Bb3:4 Bb3:4',
    'C4:8 Bb3:8',
    'Bb3:12^',
]
B = [
    'Eb3:4',
    'Bb3:4 C4:4 G3:4 Bb3:4',
    'Ab3:4 Ab2:4 Eb3:4^ C3:4',
    'G3:4 Ab3:4 Eb3:2 D3:2 C3:2 Bb2:2',
    'Ab2:4 Ab3:4 G3:4^ Eb3:4',
    'Ab3:4 Bb3:4 C4:2 D3:2 Eb3:4',
    'Ab2:4 A2:4 Bb2:8',
    'Eb3:12',
    'Eb3:4',
    'Ab3:2 G3:2 F3:4 C3:4 C4:2 Bb3:2',
    'A3:2 G3:2 F3:4 Bb3:4^ Bb3:2 Ab3:2',
    'G3:2 F3:2 Eb3:2 D3:2 Eb3:4 F3:4',
    'G3:4 A3:4 Bb3:4^ Eb3:4',
    'Eb4:2 D4:2 C4:2 Bb3:2 Ab3:2 Bb3:2 C4:2 Ab3:2',
    'Bb3:4 Bb2:4 Eb3:4^ F3:4',
    'G3:2 A3:2 Bb3:2 G3:2 Eb3:2 F3:2 G3:2 Eb3:2',
    'C3:4 F3:4 Bb2:4^ Eb3:4',
    'Bb3:4 C4:4 G3:4^ E3:4',
    'F3:2 G3:2 Ab3:4 B2:4 C3:4',
    'A3:4 Bb3:4 Eb3:4^ Eb3:4',
    'Ab3:2 Bb3:2 C4:4 D3:4 Eb3:4',
    'A2:8 Bb2:8',
    'Eb2:12^',
]
VOICES = {'S': S, 'A': A, 'T': T, 'B': B}

# The bars as performed: the Stollen twice (its upbeat sung again before the repeat), then the Abgesang.
# Entries are indexes into the lists above; bar 8 is the Abgesang's upbeat.
FORM = [0, 1, 2, 3, 4, 5, 6, 7, 0, 1, 2, 3, 4, 5, 6, 7] + list(range(8, 23))

NAMES = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}


def midi(p):
    acc = p[1:-1]
    return 12 * (int(p[-1]) + 1) + NAMES[p[0]] + {'': 0, 'b': -1, '#': 1}[acc]


def notes(voice):
    """(start16, dur16, midi, fermata) for one voice, through FORM."""
    out, t = [], 0
    for b in FORM:
        for tok in VOICES[voice][b].split():
            p, d = tok.split(':')
            ferm = d.endswith('^')
            d = int(d.rstrip('^'))
            out.append((t, d, midi(p), ferm))
            t += d
    return out




TEMPO_BEATS = [(0, 74), (17, 76), (21, 72), (27, 68), (28, 70), (55, 64), (56, 76), (75, 78), (84, 74), (95, 72),
               (100, 72), (104, 70), (108, 64), (111, 56)]
FERMATA_STRETCH = 0.8
FINAL_STRETCH = 0.6
DYNAMICS_BEATS = [(0, 8), (17, 10), (20, 10), (27, 8), (28, 6), (55, 5), (56, 12), (63, 12), (71, 13), (84, 12),
                  (88, 13), (96, 14), (104, 14), (106, 15), (111, 15)]
ACCENTS = []


def lines():
    """{part: [(start, dur, midi, fermata)]} in semiquavers, through FORM."""
    return {v: notes(v) for v in PARTS}


def bpm_per_beat(n_beats, interp_beats):
    bpm = interp_beats(TEMPO_BEATS, n_beats)
    fb = set()
    for v in PARTS:
        for s, d, m, f in notes(v):
            if f:
                fb.update(range(s // 4, (s + d - 1) // 4 + 1))
    for b in fb:
        bpm[b] *= FINAL_STRETCH if b >= n_beats - 3 else FERMATA_STRETCH
    return bpm
