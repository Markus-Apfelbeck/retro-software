#!/usr/bin/env python3
"""Read the note text of Nicolas Sceaux's LilyPond edition of "For unto us a child is born" (CC BY-SA 4.0).

Our own small reader for the subset the edition's part files use: italiano note names in absolute octaves,
durations with dots, rests, whole-bar rests (R1*n), ties (~), beams, articulations and dynamics.
Ties are merged into one note. Dynamics (\\p, \\f) and staccato wedges (-!) are kept as marks.
Time is counted in 16ths.

    python3 score.py <src dir>          prints the bar count of every part and the dynamics marks
"""
import re
import sys

NAMES = {'do': 0, 're': 2, 'mi': 4, 'fa': 5, 'sol': 7, 'la': 9, 'si': 11}
PARTS = ('vcanto', 'valto', 'vtenore', 'vbasso', 'bassi', 'violino1')
TOK = re.compile(
    r"(?P<mr>R1(?:\*(?P<mrn>\d+))?)"
    r"|(?P<rest>r(?![a-z]))(?P<rd>\d+\.?)?"
    r"|(?P<n>do|re|mi|fa|sol|la|si)(?P<acc>dd|bb|d|b)?(?P<oct>[',]*)!?(?P<d>\d+\.?)?"
    r"|(?P<tie>~)"
    r"|(?P<dyn>\\(?:pp|p|mp|mf|f|ff))(?![a-zA-Z])"
    r"|(?P<stac>-!)"
    r"|(?P<bar>\|)")


class Note:
    __slots__ = ('start', 'dur', 'midi', 'stac', 'dyn')

    def __init__(self, start, dur, midi):
        self.start, self.dur, self.midi, self.stac, self.dyn = start, dur, midi, False, None

    def __repr__(self):
        return f'Note({self.start},{self.dur},{self.midi})'


def dur16(d):
    n = 16 // int(d.rstrip('.'))
    return n * 3 // 2 if d.endswith('.') else n


def parse(path):
    """Return (notes, total16, marks): notes is a list of Note (MIDI numbers, LilyPond do = C3 = MIDI 48)."""
    text = open(path).read()
    text = re.sub(r'%.*', '', text)
    text = re.sub(r'\\(?!(?:pp|p|mp|mf|f|ff)(?![a-zA-Z]))[a-zA-Z]+', ' ', text)
    text = re.sub(r'"[^"]*"', ' ', text)
    notes, marks, t, dur, tie, pending_dyn = [], [], 0, '4', False, None
    for m in TOK.finditer(text):
        if m.group('mr'):
            t += 16 * int(m.group("mrn") or 1)
        elif m.group('rest'):
            if m.group('rd'):
                dur = m.group('rd')
            t += dur16(dur)
            tie = False
        elif m.group('n'):
            if m.group('d'):
                dur = m.group('d')
            acc = {'d': 1, 'dd': 2, 'b': -1, 'bb': -2}.get(m.group('acc') or '', 0)
            o = m.group('oct')
            midi = 48 + 12 * (o.count("'") - o.count(',')) + NAMES[m.group('n')] + acc
            n16 = dur16(dur)
            if tie and notes and notes[-1].midi == midi and notes[-1].start + notes[-1].dur == t:
                notes[-1].dur += n16
            else:
                notes.append(Note(t, n16, midi))
                if pending_dyn:
                    notes[-1].dyn, pending_dyn = pending_dyn, None
            tie = False
            t += n16
        elif m.group('tie'):
            tie = True
        elif m.group('dyn'):
            marks.append((t, m.group('dyn')[1:]))
            if notes and notes[-1].start + notes[-1].dur == t + 0 and False:
                pass
            # a dynamic written after a note belongs to that note
            if notes and notes[-1].start + notes[-1].dur == t:
                notes[-1].dyn = m.group('dyn')[1:]
            else:
                pending_dyn = m.group('dyn')[1:]
        elif m.group('stac'):
            if notes:
                notes[-1].stac = True
    return notes, t, marks


def load(src):
    return {p: parse(f'{src}/{p}.ily') for p in PARTS}


def bar_of(t16):
    """1-based bar and 1-based 16th within it."""
    return t16 // 16 + 1, t16 % 16 + 1


if __name__ == '__main__':
    parts = load(sys.argv[1])
    for p, (notes, total, marks) in parts.items():
        lo = min(n.midi for n in notes)
        hi = max(n.midi for n in notes)
        print(f'{p:9s} {total / 16:6.2f} bars  {len(notes):4d} notes  MIDI {lo}-{hi}  marks',
              ' '.join(f'{bar_of(t)[0]}.{bar_of(t)[1]}:{d}' for t, d in marks))
