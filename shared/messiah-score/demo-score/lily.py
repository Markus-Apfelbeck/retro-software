#!/usr/bin/env python3
"""Read the note text of Nicolas Sceaux's LilyPond edition of Handel's Messiah (CC BY-SA 4.0).

Shared by the C64 and the MSX2+ Messiah demos (machine-neutral). Written for the C64 demo
(c64/messiah/demo/tools/score.py), moved here unchanged except for this header and PARTS.

Our own small reader for the subset the edition's part files use: italiano note names in absolute octaves,
durations with dots, rests, whole-bar rests (R1*n), ties (~), beams, articulations and dynamics.
Ties are merged into one note. Dynamics (\\p, \\f) and staccato wedges (-!) are kept as marks.
Time is counted in 16ths.

    python3 score.py <src dir>          prints the bar count of every part and the dynamics marks
"""
import os
import re
import sys

NAMES = {'do': 0, 're': 2, 'mi': 4, 'fa': 5, 'sol': 7, 'la': 9, 'si': 11}
PARTS = ('vcanto', 'valto', 'vtenore', 'vbasso', 'bassi', 'violino1', 'violino2', 'viola', 'oboe1', 'oboe2')
TOK = re.compile(
    r"(?P<mr>R1(?:\*(?P<mrn>\d+))?)"
    r"|(?P<rest>r(?![a-z]))(?P<rd>\d+\.?)?"
    r"|(?P<n>do|re|mi|fa|sol|la|si)(?P<acc>dd|bb|d|b)?(?P<oct>[',]*)!?(?P<d>\d+\.?)?"
    r"|(?P<tie>~)"
    r"|(?P<dyn>\\(?:pp|p|mp|mf|f|ff))(?![a-zA-Z])"
    r"|(?P<stac>-!)"
    r"|(?P<bar>\|)"
    r"|DUR(?P<durset>\d+\.?)")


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
    text = simplify(text)
    notes, marks, t, dur, tie, pending_dyn = [], [], 0, '4', False, None
    for m in TOK.finditer(text):
        if m.group('durset'):
            dur = m.group('durset')
        elif m.group('mr'):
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


def simplify(text):
    """Two voices on one staff (<< { a } \\\\ { b } >>): the upper voice only; a chord <a b>4: its first note with
    the chord's duration (added for the suite; the For unto us parts have neither)."""
    while True:
        m = re.search(r'<<\s*\{', text)
        if not m:
            break
        depth, i = 0, m.end() - 1
        while True:                                   # the end of the first voice's braces
            if text[i] == '{':
                depth += 1
            elif text[i] == '}':
                depth -= 1
                if depth == 0:
                    break
            i += 1
        first = text[m.end():i]
        end = text.index('>>', i)
        # the duration that carries on after >> is the last voice's (LilyPond reads the voices in order)
        durs = re.findall(r"(?:do|re|mi|fa|sol|la|si|r)(?:dd|bb|d|b)?[',]*!?(\d+\.?)", text[i:end])
        tail = f' DUR{durs[-1]} ' if durs else ' '
        text = text[:m.start()] + ' ' + first + tail + text[end + 2:]
    return re.sub(r'<\s*([a-z]+[^\s<>]*)[^<>]*>(\d+\.?)?', lambda c: ' ' + c.group(1) + (c.group(2) or '') + ' ', text)


def load(src, parts=PARTS):
    return {p: parse(f'{src}/{p}.ily') for p in parts}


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


# ---------------------------------------------------------------------------------------------- 32nds (12/8)
# the C64 demo's reader for the Pifa (c64/messiah/pifa/tools/arrange.py): time in 32nds, whole-bar rests of a dotted
# whole (12/8), trills and fermatas kept. Moved here unchanged except for the names.
U32 = 32
TOK32 = re.compile(
    r"(?P<mr>R1\.?(?:\*(?P<mrn>\d+))?)"
    r"|(?P<rest>r(?![a-z]))(?P<rd>\d+\.?)?"
    r"|(?P<n>do|re|mi|fa|sol|la|si)(?P<acc>dd|bb|d|b)?(?P<oct>[',]*)!?(?P<d>\d+\.?)?"
    r"|(?P<tie>~)|(?P<trill>\\trill)|(?P<ferm>\\fermata)|(?P<bar>\|)")


def dur32(d):
    n = U32 // int(d.rstrip('.'))
    return n * 3 // 2 if d.endswith('.') else n


def parse32(path, bar=48):
    """[start, duration, midi, trill, fermata] in 32nds; LilyPond do = C3 = MIDI 48 (absolute octaves)."""
    text = re.sub(r'%.*', '', open(path).read())
    text = re.sub(r'\\(?!trill|fermata)[a-zA-Z]+', ' ', text)
    notes, t, d, tie = [], 0, '4', False
    for m in TOK32.finditer(text):
        if m.group('mr'):
            t += bar * int(m.group('mrn') or 1)
        elif m.group('rest'):
            d = m.group('rd') or d
            t += dur32(d)
            tie = False
        elif m.group('n'):
            d = m.group('d') or d
            acc = {'d': 1, 'dd': 2, 'b': -1, 'bb': -2}.get(m.group('acc') or '', 0)
            o = m.group('oct')
            midi = 48 + 12 * (o.count("'") - o.count(',')) + NAMES[m.group('n')] + acc
            if tie and notes and notes[-1][2] == midi and notes[-1][0] + notes[-1][1] == t:
                notes[-1][1] += dur32(d)
            else:
                notes.append([t, dur32(d), midi, False, False])
            tie = False
            t += dur32(d)
        elif m.group('tie'):
            tie = True
        elif m.group('trill') and notes:
            notes[-1][3] = True
        elif m.group('ferm') and notes:
            notes[-1][4] = True
    return notes, t


# ---------------------------------------------------------------------------------------- the full reader
# For "Rejoice greatly" (ATairSoprano): \includeNotes "x" (the part files include their sections), two parts
# on one staff (<< \includeNotes "a" \\ \includeNotes "b" >>: the upper), durations with a factor (r2*3/2,
# R1.*3, sib,1*3/2), and the whole-bar rests R1 / R1. by their own length. Time in 32nds; trills and fermatas
# kept as in parse32.
DUR = r"\d+\.?(?:\*\d+(?:/\d+)?)?"
TOKX = re.compile(
    r"(?P<mr>R(?P<mrd>" + DUR + r"))"
    r"|(?P<rest>[rs](?![a-z]))(?P<rd>" + DUR + r")?"
    r"|(?P<n>do|re|mi|fa|sol|la|si)(?P<acc>dd|bb|d|b)?(?P<oct>[',]*)!?(?P<d>" + DUR + r")?"
    r"|(?P<tie>~)|(?P<trill>\\trill)|(?P<ferm>\\fermata)|(?P<bar>\|)"
    r"|DUR(?P<durset>" + DUR + r")")


def durx(d, unit=32):
    base, _, factor = d.partition('*')
    n = unit // int(base.rstrip('.'))
    n = n * 3 // 2 if base.endswith('.') else n
    if factor:
        num, _, den = factor.partition('/')
        n = n * int(num) // int(den or 1)
    return n


def include(path):
    """The text of a part with its \\includeNotes expanded (two included parts on one staff: braces added)."""
    d = os.path.dirname(path)
    text = re.sub(r'%.*', '', open(path).read())
    text = re.sub(r'<<\s*\\includeNotes\s+"([^"]+)"\s*\\\\\s*\\includeNotes\s+"([^"]+)"\s*>>',
                  lambda m: '<< { \\includeNotes "%s" } \\\\ { \\includeNotes "%s" } >>' % (m.group(1), m.group(2)), text)
    # each included section starts with the default duration (a crotchet), as a voice of its own would: the
    # second violins' section b2 begins with a bare "do''" that is a crotchet in the score
    return re.sub(r'\\includeNotes\s+"([^"]+)"', lambda m: ' DUR4 ' + include(os.path.join(d, m.group(1) + '.ily')) + ' ', text)


def parse_full(path, unit=32):
    text = include(path)
    text = re.sub(r'\\(?!trill|fermata)[a-zA-Z]+', ' ', text)
    text = re.sub(r'"[^"]*"', ' ', text)
    text = re.sub(r'#\S*', ' ', text)                       # Scheme values (#'stencil, ##t, #ly:...)
    text = re.sub(r'\b(?!R\d|DUR)[A-Z][\w.]*', ' ', text)  # context and grob names (Staff.NoteCollision)
    text = simplify_x(text)
    notes, t, d, tie = [], 0, '4', False
    for m in TOKX.finditer(text):
        if m.group('durset'):
            d = m.group('durset')
        elif m.group('mr'):
            t += durx(m.group('mrd'), unit)
        elif m.group('rest'):
            d = m.group('rd') or d
            t += durx(d, unit)
            tie = False
        elif m.group('n'):
            d = m.group('d') or d
            acc = {'d': 1, 'dd': 2, 'b': -1, 'bb': -2}.get(m.group('acc') or '', 0)
            o = m.group('oct')
            midi = 48 + 12 * (o.count("'") - o.count(',')) + NAMES[m.group('n')] + acc
            n = durx(d, unit)
            if tie and notes and notes[-1][2] == midi and notes[-1][0] + notes[-1][1] == t:
                notes[-1][1] += n
            else:
                notes.append([t, n, midi, False, False])
            tie = False
            t += n
        elif m.group('tie'):
            tie = True
        elif m.group('trill') and notes:
            notes[-1][3] = True
        elif m.group('ferm') and notes:
            notes[-1][4] = True
    return notes, t


def simplify_x(text):
    """simplify() with durations that may carry a factor."""
    while True:
        m = re.search(r'<<\s*\{', text)
        if not m:
            break
        depth, i = 0, m.end() - 1
        while True:
            if text[i] == '{':
                depth += 1
            elif text[i] == '}':
                depth -= 1
                if depth == 0:
                    break
            i += 1
        first = text[m.end():i]
        end = text.index('>>', i)
        durs = re.findall(r"(?:do|re|mi|fa|sol|la|si|r)(?:dd|bb|d|b)?[',]*!?(" + DUR + r")", text[i:end])
        tail = f' DUR{durs[-1]} ' if durs else ' '
        text = text[:m.start()] + ' ' + first + tail + text[end + 2:]
    return re.sub(r'<\s*([a-z]+[^\s<>]*)[^<>]*>(' + DUR + r')?', lambda c: ' ' + c.group(1) + (c.group(2) or '') + ' ', text)
