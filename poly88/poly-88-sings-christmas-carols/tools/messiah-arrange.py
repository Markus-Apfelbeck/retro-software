#!/usr/bin/env python3
"""Reduce Handel's "For unto us a child is born" (Messiah, HWV 56, No. 12) to the PAiA 8780 arrangement.

Input: Nicolas Sceaux's LilyPond edition (CC BY-SA 4.0), only the note text of four voices plus the bassi.
Output: an event table in 16ths (top voice = the highest sounding choir voice, bass = the continuo)
and a preview WAV of the single-voice fast arpeggio the Christmas Player will use.
usage: arrange.py <src dir> <out dir> [last bar]
"""
import re, sys, wave, struct, math, json

NAMES = {'do': 0, 're': 2, 'mi': 4, 'fa': 5, 'sol': 7, 'la': 9, 'si': 11}
# a whole-bar rest is R1 or R1*n (n bars; a plain R1 is one bar, #2076: it was read as no time at all and
# the voices after it came a bar early)
TOK = re.compile(r"(R1)(?:\*(\d+))?|r(?![a-z])(\d+\.?)?|(do|re|mi|fa|sol|la|si)(dd|bb|d|b)?([',]*)(\d+\.?)?")


def parse(path):
    """Return a list of (start16, len16, midi or None) for one voice, in LilyPond relative-free absolute mode."""
    return parse_text(open(path).read())


def parse_text(text):
    """parse() on the note text itself."""
    text = re.sub(r'%.*', '', text)
    text = re.sub(r'\\[a-zA-Z]+', ' ', text)          # \melisma, \p, \bar ...
    text = re.sub(r'"[^"]*"', ' ', text)
    text = re.sub(r'#\S+', ' ', text)
    events, t, dur = [], 0, 4
    for m in TOK.finditer(text):
        if m.group(1):                               # whole-bar rests: R1 one bar, R1*n n bars
            t += 16 * int(m.group(2) or 1); continue
        d = m.group(7) if m.group(4) else m.group(3)
        if d:
            dur = d
        n16 = 16 // int(str(dur).rstrip('.'))
        if str(dur).endswith('.'):
            n16 = n16 * 3 // 2
        if m.group(4):
            acc = {'d': 1, 'dd': 2, 'b': -1, 'bb': -2}.get(m.group(5) or '', 0)
            octv = m.group(6).count("'") - m.group(6).count(',')
            midi = 48 + 12 * octv + NAMES[m.group(4)] + acc   # LilyPond: do (no mark) = C3 = MIDI 48
            events.append((t, n16, midi))
        t += n16
    return events


def at(events, length):
    grid = [None] * length
    for s, n, m in events:
        for i in range(s, min(s + n, length)):
            grid[i] = (m, i == s)
    return grid


def main():
    src, out = sys.argv[1], sys.argv[2]
    last_bar = int(sys.argv[3]) if len(sys.argv) > 3 else 36
    L = 16 * last_bar
    voices = {v: at(parse(f'{src}/{v}.ily'), L) for v in ('vcanto', 'valto', 'vtenore', 'vbasso')}
    v1 = at(parse(f'{src}/violino1.ily'), L)
    bass = at(parse(f'{src}/bassi.ily'), L)
    rows = []
    for i in range(L):
        sung = [voices[v][i] for v in voices if voices[v][i]]
        top = max(sung, key=lambda x: x[0]) if sung else v1[i]   # the ritornelli: the first violins
        rows.append({'t16': i, 'top': top[0] if top else None, 'top_on': bool(top and top[1]),
                     'bass': bass[i][0] if bass[i] else None, 'bass_on': bool(bass[i] and bass[i][1])})
    json.dump({'piece': 'For unto us a child is born (Messiah HWV 56, No. 12), bars 1-%d' % last_bar,
               'tempo_qpm': 96, 'grid': '16th', 'rows': rows}, open(f'{out}/arrangement.json', 'w'), indent=0)
    # 8780 range: six bits = 64 semitones; report the span used
    used = [r[k] for r in rows for k in ('top', 'bass') if r[k] is not None]
    print('bars', last_bar, 'midi span', min(used), max(used), 'semitones', max(used) - min(used) + 1)
    # preview: one voice, alternating top/bass every 20 ms (the arpeggio), square-ish wave, 22.05 kHz
    sr, sixteenth = 22050, 60 / 96 / 4
    w = wave.open(f'{out}/preview-arpeggio.wav', 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
    frames, ph = bytearray(), 0.0
    for i, r in enumerate(rows):
        for k in range(int(sr * sixteenth)):
            tt = (i * sixteenth) + k / sr
            notes = [n for n in (r['top'], r['bass']) if n is not None]
            if not notes:
                frames += struct.pack('<h', 0); continue
            n = notes[int(tt / 0.020) % len(notes)]
            ph += 440 * 2 ** ((n - 69) / 12) / sr
            s = 0.6 * math.tanh(3 * math.sin(2 * math.pi * ph))
            frames += struct.pack('<h', int(9000 * s))
    w.writeframes(bytes(frames)); w.close()


if __name__ == "__main__":
    main()
