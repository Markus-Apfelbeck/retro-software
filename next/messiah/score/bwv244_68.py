#!/usr/bin/env python3
"""J. S. Bach, Matthaeus-Passion BWV 244, No. 68 (BGA No. 78), the closing chorus "Wir setzen uns mit
Traenen nieder": its A section (bars 1-48, sung again da capo), arranged for the eight DSP voices of
Messiah.app (the NeXT Messiah demo's end credits).

Source: Bach-Gesellschaft-Ausgabe, Jahrgang IV (Leipzig, 1854), pp. 272-278; the scan: archive.org item
"bach-gesellschaft-ausgabe", file "BGA Band 04.pdf", SHA-1 1fb5884ae27ff1f1233a8eb377c0bd637d37928a,
PDF pages 310-316; public domain. Transcribed by hand for this project (Georg, 26 Nov 2026; CC0 1.0).

The reduction: Flute I (= Oboe I, Violin I), Oboe II (= Violin II), Viola, Continuo, and Coro I (S, A, T,
B; Coro II doubles it in the A section, its echoes folded in). The A section's form, as read: ritornello
1-12 (c minor to E flat), the choir 13-24 on the ritornello (S = flute, A close to Oboe II, T close to
the viola), interlude 25-36 (E flat back to c), the choir 37-48 on the interlude (here: S = flute,
A = Oboe II, T = viola, B = continuo, which is what bars 37-38 show), ending on the c minor chord.
Confidence: bars 1-34 read note by note (local staff guides, re-read at 26 Nov 04:00 UTC); 35-36 read at
a lower zoom; the viola's bars 4-12 are the tenor's 16-24 and its
31-36 the second oboe an octave lower. Durations in semiquavers (3/4: 12 a bar).

    python3 bwv244_68.py out.json      -> the shared demo-score event format (+ 'voices' for gen_movements)
"""
import json
import sys

GRID, BEAT = 12, 4

FL = {
    1: 'Eb5:2 F5:1 G5:1 F5:2 Eb5:2 D5:2 C5:2', 2: 'B4:12', 3: 'Bb4:2 C5:1 Db5:1 Db5:2 C5:2 C5:2 Bb4:2',
    4: 'Bb4:1 Ab4:1 G4:2 Ab4:8', 5: 'G4:4 F5:8', 6: 'F5:2 D5:2 Eb5:2 C5:2 Ab4:4',
    7: 'Ab4:2 F4:2 G4:2 C5:2 Bb4:2 Ab4:2', 8: 'F4:6 D5:2 Eb5:2 C5:2', 9: 'A4:2 Bb4:2 Bb4:2 r:6',
    10: 'r:6 Bb5:2 A5:2 G5:2', 11: 'D5:2 Eb5:2 Bb4:2 Ab4:2 G4:2 F4:2', 12: 'Eb4:12',
    25: 'G4:2 Ab4:1 Bb4:1 Ab4:2 G4:2 F4:2 Eb4:2', 26: 'Bb4:12', 27: 'Db5:2 Eb5:1 F5:1 F5:2 Eb5:2 Eb5:2 Db5:2',
    28: 'Db5:1 C5:1 Bb4:2 C5:8', 29: 'Bb4:4 G5:8', 30: 'G5:2 Bb4:2 Ab4:2 G4:2 Ab4:2 C5:2',
    31: 'F5:2 Eb5:2 D5:2 C5:2 B4:2 C5:2', 32: 'G4:6 B4:2 C5:2 Ab4:2', 33: 'F#4:2 G4:2 G4:2 r:6',
    34: 'r:6 G5:2 F5:2 Eb5:2', 35: 'B4:2 C5:2 G4:2 F4:2 Eb4:2 D4:2', 36: 'B4:4 C5:8',
}
OB2 = {
    1: 'C5:2 Bb4:2 Ab4:2 G4:2 F4:2 Eb4:2', 2: 'D4:12', 3: 'G4:2 Ab4:1 Bb4:1 Bb4:2 Ab4:2 Ab4:2 G4:2',
    4: 'G4:1 F4:1 E4:2 F4:8', 5: 'F4:2 G4:2 Ab4:2 F4:2 G4:4', 6: 'G4:2 B4:2 C5:2 G4:2 F4:2 Eb4:2',
    7: 'F4:4 Eb4:2 Ab4:2 G4:2 F4:2', 8: 'D4:6 F4:2 G4:2 Eb4:2', 9: 'C4:2 D4:2 D4:2 r:6',
    10: 'r:6 G5:2 C5:2 Ab4:2', 11: 'Ab4:2 G4:2 G4:2 F4:2 Eb4:2 D4:2', 12: 'Eb4:12',
    25: 'Eb4:2 D4:2 Eb4:4 Ab4:4', 26: 'G4:12', 27: 'Bb4:2 C5:1 Db5:1 Db5:2 C5:2 C5:2 Bb4:2',
    28: 'Bb4:1 Ab4:1 G4:2 Ab4:8', 29: 'G4:4 Bb4:8', 30: 'Bb4:2 E4:2 F4:2 E4:2 F4:2 F4:2',
    31: 'Ab4:2 G4:2 F4:2 Eb4:2 D4:2 Eb4:2', 32: 'D4:6 D4:2 Eb4:2 C4:2', 33: 'C4:2 D4:2 D4:2 r:6',
    34: 'r:6 D5:2 G4:2 F4:2', 35: 'G4:2 F4:2 F4:2 D4:2 C4:2 D4:2', 36: 'Eb4:12',
}
BC = {
    1: 'C2:4 C2:4 C2:4', 2: 'C2:2 Ab3:2 F3:2 D3:2 B2:2 G2:2', 3: 'C2:4 C2:4 C2:4',
    4: 'C2:2 C4:2 Ab3:2 F3:2 D3:2 C3:2', 5: 'B2:2 G2:2 B2:2 D3:2 G3:2 B3:2', 6: 'C2:4 C2:4 C3:4',
    7: 'D3:4 Eb3:4 Ab2:4', 8: 'Bb2:4 Bb2:4 Bb2:4', 9: 'Bb2:4 Bb2:2 r:6', 10: 'r:6 Eb3:2 F3:2 G3:2',
    11: 'G2:6 Ab2:2 Bb2:2 Bb2:2', 12: 'Eb2:2 G2:2 Bb2:2 Eb3:2 G3:2 B3:2',
    25: 'Eb2:4 Eb2:4 Eb2:4', 26: 'Eb2:2 Db4:2 Bb3:2 G3:2 Eb3:2 Db3:2', 27: 'Ab2:4 Ab2:4 Ab2:4',
    28: 'Ab2:2 F4:2 C4:2 Ab3:2 Eb3:2 C3:2', 29: 'E2:2 G2:2 C3:2 E3:2 G3:2 Bb3:2',
    30: 'Ab3:2 G3:2 F3:2 D3:2 Ab2:2 F2:2', 31: 'D2:4 Eb2:4 F2:4', 32: 'G2:4 G2:4 G2:4', 33: 'G2:4 G2:2 r:6',
    34: 'r:6 B2:2 C3:2 D3:2', 35: 'G2:6 Ab2:2 G2:2 G2:2', 36: 'Eb2:2 G2:2 C3:2 Eb3:2 G3:2 Bb3:2',
}
VA = {1: 'G4:4 C4:4 G3:4', 2: 'F4:12', 3: 'E4:4 E4:4 E4:4',
      25: 'Bb3:4 C4:4 D4:4', 26: 'Eb4:12', 27: 'Eb4:4 C4:4 Eb4:4', 28: 'Eb4:4 F4:8', 29: 'C4:4 C4:8',
      30: 'C4:4 C4:4 C4:4'}
A = {13: OB2[1], 14: 'F4:12', 15: OB2[3], 16: 'G4:1 F4:1 E4:2 F4:8', 17: 'F4:2 G4:2 Ab4:2 F4:2 G4:4',
     18: 'G4:2 B4:2 C5:2 G4:2 F4:2 Eb4:2', 19: OB2[7], 20: 'D4:6 Ab4:2 Bb4:2 G4:2',
     21: 'Eb4:2 F4:2 F4:2 r:6', 22: 'r:6 C5:4 Ab4:2', 23: 'Bb4:2 Ab4:2 Ab4:2 G4:2 Eb4:2 D4:2', 24: 'Bb3:12'}
T = {13: 'G4:4 C4:4 G3:4', 14: 'F4:12', 15: 'C4:4 E4:4 C4:4', 16: 'C4:4 C4:2 Db4:2 B3:2 C4:2',
     17: 'Eb4:8 D4:4', 18: 'C4:2 G4:2 Ab4:2 Eb4:2 D4:2 C4:2', 19: 'Bb3:4 Bb3:4 C4:4',
     20: 'Bb3:6 F4:2 G4:2 Eb4:2', 21: 'C4:2 Eb4:2 Eb4:2 r:6', 22: 'r:6 G4:2 F4:2 Eb4:2',
     23: 'Bb3:2 Bb3:2 C4:2 Bb3:2 r:2 Bb3:2', 24: 'G3:12'}
B = {13: 'C3:4 C3:4 C3:4', 14: 'D3:12', 15: 'E3:4 C3:4 E3:4', 16: 'F3:4 F3:8', 17: 'B2:4 B3:4 B3:4',
     18: 'C4:8 C3:4', 19: 'D3:4 Eb3:4 Ab3:4', 20: 'Bb3:4 Bb2:4 Bb2:4', 21: 'Bb2:12',
     22: 'Bb2:4 Bb2:2 Eb3:2 F3:2 G3:2', 23: 'G3:6 Ab3:2 Bb3:2 Bb2:2', 24: 'Eb3:12'}

NAMES = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}


def midi(tok):
    n, acc, octv = tok[0], tok[1:-1], int(tok[-1])
    return 12 * (octv + 1) + NAMES[n] + acc.count('#') - acc.count('b')


def shift(bar, semis):
    out = []
    for t in bar.split():
        p, d = t.split(':')
        out.append(t if p == 'r' else '%s:%s' % (name(midi(p) + semis), d))
    return ' '.join(out)


def name(m):
    pcs = ['C', 'Db', 'D', 'Eb', 'E', 'F', 'F#', 'G', 'Ab', 'A', 'Bb', 'B']
    return pcs[m % 12] + str(m // 12 - 1)


def lowest(bar):
    ms = [midi(t.split(':')[0]) for t in bar.split() if not t.startswith('r')]
    return min(ms) if ms else 99


def assemble():
    fl, ob, bc, va, s, a, t, b = {}, {}, {}, {}, {}, {}, {}, {}
    for k in range(1, 13):                     # the ritornello, played twice (13-24 with the choir)
        fl[k] = fl[k + 12] = FL[k]; ob[k] = ob[k + 12] = OB2[k]; bc[k] = bc[k + 12] = BC[k]
        s[k + 12] = FL[k]
    for k in range(4, 13):                     # the viola's 4-12: the tenor's 16-24 (the tenor sings its line)
        VA[k] = T[k + 12]
    for k in range(31, 37):                    # the viola's 31-36: the second oboe an octave lower
        VA[k] = shift(OB2[k], -12)
    for k in range(1, 13):
        va[k] = va[k + 12] = VA[k]
    a.update(A); t.update(T); b.update(B)
    for k in range(25, 37):                    # the interlude, then (37-48) the choir on it
        fl[k] = fl[k + 12] = FL[k]; ob[k] = ob[k + 12] = OB2[k]; bc[k] = bc[k + 12] = BC[k]
        va[k] = va[k + 12] = VA[k]
        s[k + 12] = FL[k]; a[k + 12] = OB2[k]; t[k + 12] = VA[k]
        bb = BC[k]
        b[k + 12] = shift(bb, 12) if lowest(bb) < midi('F2') else bb
    # the end of the A section: the c minor chord ("ruh!")
    fl[48] = s[48] = 'C5:12'; ob[48] = a[48] = 'Eb4:12'; va[48] = t[48] = 'G3:12'; b[48] = 'C3:12'; bc[48] = 'C2:12'
    return {'Fl': fl, 'Ob2': ob, 'Va': va, 'Bc': bc, 'S': s, 'A': a, 'T': t, 'B': b}


def lines(parts):
    out = {}
    for p, bars in parts.items():
        notes = []
        for k in range(1, 49):
            g = (k - 1) * GRID
            bar = bars.get(k, 'r:12')
            tot = 0
            for tok in bar.split():
                pi, d = tok.split(':'); d = int(d)
                if pi != 'r':
                    notes.append([g + tot, d, midi(pi), 0])
                tot += d
            assert tot == GRID, (p, k, bar, tot)
        # tie repeated held notes across a bar? no: Bach's repeated notes are re-struck
        out[p] = notes
    return out


def main():
    parts = assemble()
    ls = lines(parts)
    nb = 48 * GRID // BEAT
    # tempo: a sarabande, slow and heavy (crotchet 52), broadening into the last two bars (to 40)
    # levels (0-15): p (7) with the forte bars of the ritornello (f: 10-11, 22-23, 34-35, 46-47 = 11),
    # the echoes pp (8-9, 20-21, 32-33, 44-45 = 5), swelling into the choir's entries, the end 6
    lev = {}
    for k in range(1, 49):
        r = (k - 1) % 12 + 1
        lev[k] = 11 if r in (10, 11) else 5 if r in (8, 9) else 8 if r in (1, 2, 3) else 7
    lev[48] = 6
    beats, t = [], 0.0
    for i in range(nb):
        bar = i // 3 + 1
        bpm = 52.0 if bar < 47 else 52.0 - 12.0 * ((i - 46 * 3) / 6.0)
        beats.append({'bar': bar, 'beat': i % 3 + 1, 'bpm': round(bpm, 3), 'level': lev[bar], 'level_f': float(lev[bar]), 't': round(t, 4)})
        t += 60.0 / bpm
    voices = [('S', 'vcanto', 0.28, 0.05, 720.0), ('A', 'valto', 0.25, 0.06, 760.0),
              ('T', 'vtenore', 0.25, 0.06, 700.0), ('B', 'vbasso', 0.27, 0.07, 650.0),
              ('Fl', 'violino1', 0.20, 0.07, None), ('Ob2', 'violino2', 0.15, 0.08, None),
              ('Va', 'viola', 0.14, 0.08, None), ('Bc', 'bassi', 0.26, 0.06, None)]
    ev = {'piece': 'bwv244_68', 'title': 'Wir setzen uns mit Traenen nieder (BWV 244/68)', 'bars': 48,
          'grid': GRID, 'beat': BEAT, 'tuning': 'A440 equal', 'seconds': round(t, 2),
          'source': 'BGA IV (1854), transcribed for this project (CC0 1.0)',
          'lines': ls, 'beats': beats, 'accents': [], 'scenes': [], 'voices': voices}
    json.dump(ev, open(sys.argv[1], 'w'), separators=(',', ':'))
    print('%s: %d bars, %.1f s, %s' % (ev['title'], 48, t, ', '.join('%s %d' % (k, len(v)) for k, v in ls.items())), file=sys.stderr)


if __name__ == '__main__':
    main()
