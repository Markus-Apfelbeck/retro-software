#!/usr/bin/env python3
"""The Christmas Player's score text for Handel's "For unto us a child is born" (the complete chorus: last bar 99), from the
event table that tools/messiah-arrange.py reduces from Nicolas Sceaux's edition (CC BY-SA 4.0).

The top line (the highest sounding choir voice; the first violins in the ritornello) is the melody;
the continuo is the arpeggio partner (/X). The melody is kept in the player's C3 to C6: the
ritornello's violins and anything above C6 an octave down, a bass-only stretch an octave up until it
is in range. usage: messiah-score.py <arrangement.json>  (prints the score text)
"""
import json
import sys

NAMES = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B']
LEN = {2: 's', 4: 'e', 6: 'e.', 8: 'q', 12: 'q.', 16: 'h', 24: 'h.', 32: 'w'}   # thirty-seconds


def name(midi):  # MIDI 60 = C4
    return f"{NAMES[midi % 12]}{midi // 12 - 1}"


def lengths(units):
    """Split a length in thirty-seconds into the score's note values, longest first."""
    out = []
    for u in sorted(LEN, reverse=True):
        while units >= u:
            out.append(u)
            units -= u
    assert units == 0
    return out


def main():
    rows = json.load(open(sys.argv[1]))['rows']
    segs = []  # (start16, n16, melody or None, partner or None, struck)
    for i, r in enumerate(rows):
        top, bass = r['top'], r['bass']
        struck = r['top_on'] if top is not None else r['bass_on']
        mel, par = (top, bass) if top is not None else (bass, None)
        if mel is not None and top is not None and i < 96:
            mel -= 12  # the ritornello (bars 1-6, the first violins): in the voices' octave
        if mel is not None:
            while mel > 84:
                mel -= 12
            while mel < 48:
                mel += 12
        if par == mel:
            par = None
        prev = segs[-1] if segs else None
        if prev and prev[2] == mel and prev[3] == par and not struck and i % 16:
            segs[-1] = (prev[0], prev[1] + 1, mel, par, prev[4])
        else:
            segs.append((i, 1, mel, par, struck or mel is None))
    toks, partner = ['T96'], None
    for k, (s, n, mel, par, struck) in enumerate(segs):
        if s and s % 16 == 0:
            toks.append('|')
        if mel is None:
            toks += [f"R{LEN[u]}" for u in lengths(2 * n)]
            continue
        if par != partner:
            toks.append(f"/{name(par)}" if par is not None else '/-')
            partner = par
        nxt = segs[k + 1] if k + 1 < len(segs) else None
        tied = nxt is not None and nxt[2] == mel and not nxt[4]
        parts = lengths(2 * n)
        for j, u in enumerate(parts):
            last = j == len(parts) - 1
            toks.append(f"{name(mel)}{LEN[u]}" + ('~' if (not last or tied) else ''))
    print(' '.join(toks))


main()
