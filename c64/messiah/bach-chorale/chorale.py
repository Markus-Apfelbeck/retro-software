"""J. S. Bach, Johannes-Passion BWV 245, No. 40, the closing chorale "Ach Herr, lass dein lieb Engelein"
(third verse of Martin Schalling's "Herzlich lieb hab ich dich, o Herr", 1571).

The note text, transcribed by hand for this project from the Bach-Gesellschaft-Ausgabe, Jahrgang XII/1
(Leipzig, 1863), pp. 131-132 (the scan: archive.org item "bach-gesellschaft-ausgabe", file
"BGA Band 12.pdf", SHA-1 27e4df82b389a26003140d1afa239ad901a70b20, PDF pages 156-157; public domain).
Our transcription is offered under CC0 1.0 (the work and the edition are public domain).

Format: per voice, one string per bar; tokens are pitch:duration in semiquavers, '^' marks a fermata.
Pitches name their accidental in full (the key signature, three flats, is already applied): Eb5, A3
is A natural. Bar 0 is the upbeat. The Stollen (bars 0-7) is sung twice (the BGA's repeat sign: verse
lines 1-2 and 3-4); bar 7 is three beats, the upbeat of the repeat or of the Abgesang completes it.
"""

TITLE = 'Ach Herr, lass dein lieb Engelein (BWV 245/40)'
KEY = 'Eb major'
METER = (4, 4)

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


def check():
    for v, bars in VOICES.items():
        for i, bar in enumerate(bars):
            total = sum(int(tok.split(':')[1].rstrip('^')) for tok in bar.split())
            want = 4 if i in (0, 8) else 12 if i in (7, 22) else 16
            assert total == want, (v, i, total, want)
    lens = {v: sum(n[1] for n in notes(v)) for v in VOICES}
    assert len(set(lens.values())) == 1, lens
    return lens


if __name__ == '__main__':
    print(check())
