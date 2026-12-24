#!/usr/bin/env python3
"""sounds: the sounds of Willi's drawn boards and the title tune, as recipes. Everything is computed here; no recording is used.

  python3 front/sounds.py OUTDIR [RATE]       each sound as a WAV file, to listen to

A sound is a sum of damped tones and noise bursts: (start in s, frequency in Hz, strength, seconds to a third of the strength, kind).
render() gives it at any rate as numbers from -1 to 1, peak PEAK; a machine's own script turns them into its samples (amiga/sound_data.py).
The tune is written in notes: a bass, a lead and a broken chord, 16 rows a bar. Our own work, MIT licence.
"""
import math
import struct
import sys

PEAK = 0.95


def knock(t, pitch=1.0, strength=1.0):
    """A wooden man set down on a wooden board."""
    return [(t, 310 * pitch, .9 * strength, .028, "tone"), (t, 742 * pitch, .55 * strength, .017, "tone"), (t, 1480 * pitch, .34 * strength, .008, "tone"),
            (t, 2300 * pitch, .16 * strength, .005, "tone"), (t, 0, .5 * strength, .0035, "noise")]


def bell(t, f, strength, length):
    """A small metal bar: three partials that are no whole multiples."""
    return [(t, f, strength, length, "tone"), (t, f * 2.76, .32 * strength, length * .4, "tone"), (t, f * 5.4, .1 * strength, length * .16, "tone")]


SOUNDS = {      # name: (seconds, parts)
    "move": (.105, knock(0)),
    "capture": (.17, knock(0, 1.25, .8) + knock(.055, .82, 1.0)),
    "castle": (.25, knock(0) + knock(.125, .9)),
    "promote": (.46, bell(0, 587.3, .7, .07) + bell(.085, 740, .7, .07) + bell(.17, 880, .9, .11)),
    "check": (.30, knock(0, 1.0, .7) + bell(.03, 880, .7, .06) + bell(.12, 698.5, .7, .07)),
    "mate": (.95, knock(0, .8, .8) + bell(.05, 440, .5, .2) + bell(.05, 349.2, .5, .22) + bell(.25, 293.7, .7, .27) + bell(.25, 146.8, .8, .3)),
    "menu": (.022, [(0, 1250, .5, .004, "tone"), (0, 2600, .25, .002, "tone")]),
}
ORDER = ["move", "capture", "castle", "promote", "check", "mate", "menu"]       # as in view.h


def render(name, rate):
    seconds, parts = SOUNDS[name]
    n, out, seed = int(seconds * rate), [], 1
    noise = []
    for i in range(n):                                  # a noise that is the same everywhere (a 16-bit shift register)
        seed = (seed >> 1) ^ (0xB400 if seed & 1 else 0)
        noise.append((seed & 0xff) / 127.5 - 1)
    for i in range(n):
        v = 0.0
        for start, f, strength, decay, kind in parts:
            t = i / rate - start
            if t < 0 or (kind == "tone" and f * 2.05 > rate):
                continue
            a = strength * math.exp(-t / decay) * min(1.0, t * 2500 + .2)
            v += a * (math.sin(2 * math.pi * f * t) if kind == "tone" else noise[i])
        fade = min(1.0, (n - 1 - i) / (0.12 * n))       # to rest, without a click
        out.append(v * fade)
    top = max(map(abs, out))
    level = {"menu": .35, "move": .85}.get(name, 1.0)
    return [v / top * PEAK * level for v in out]


# ---- the tune: "Opening", D minor, eight bars, 16 rows a bar, 6 ticks of 1/50 s a row ----
TICKS = 6
LEAD = """A4:2 D5:2 F5:4 E5:2 D5:2 A4:4 | A#4:2 D5:2 F5:4 G5:2 F5:2 D5:4 | A5:4 G5:2 F5:2 C5:4 F5:4 | E5:4 D5:2 C5:2 G4:4 E5:4 |
          A4:2 D5:2 F5:4 E5:2 F5:2 A5:4 | A#5:4 A5:2 G5:2 D5:4 G5:4 | A5:3 G5:3 F5:2 E5:4 C#5:4 | D5:10 -:2 F4:2 G4:2"""
CHORDS = ["D2 D4 F4 A4", "A#1 D4 F4 A#4", "F2 C4 F4 A4", "C2 C4 E4 G4", "D2 D4 F4 A4", "G1 D4 G4 A#4", "A1 C#4 E4 A4", "D2 D4 F4 A4"]
ARP = [0, 1, 2, 1, 0, 1, 2, 1, 0, 2, 1, 2, 0, 2, 1, 2]
BASS = {0: 0, 3: 0, 6: 12, 8: 0, 11: 7, 14: 12}         # row: half tones above the root
NAMES = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]


def note(s):
    """A note's number: A4 is 69."""
    return 12 * (int(s[-1]) + 1) + NAMES.index(s[:-1])


def tune():
    """Rows of (bass, lead, chord): a note's number, 0: the last one goes on, 1: silence."""
    lead = []
    for bar in LEAD.split("|"):
        rows = []
        for item in bar.split():
            n, k = item.split(":")
            rows += [1 if n == "-" else note(n)] + [0] * (int(k) - 1)
        if len(rows) != 16:
            raise SystemExit("sounds: a bar of %d rows: %s" % (len(rows), bar))
        lead += rows
    out = []
    for b, chord in enumerate(CHORDS):
        root, notes = note(chord.split()[0]), [note(n) for n in chord.split()[1:]]
        for r in range(16):
            out.append((root + BASS[r] if r in BASS else 0, lead[16 * b + r], notes[ARP[r]]))
    return out


# one cycle of each voice, by the strengths of its partials; the points a cycle has
WAVES = {"bass": (64, [1, .55, .38, .22, .15, .1, .07]), "lead": (16, [1, .28, .30, .08, .1]), "chord": (16, [1, .6, .1, .3, .2, .05])}


def wave(name):
    n, partials = WAVES[name]
    w = [sum(a * math.sin(2 * math.pi * (k + 1) * i / n) for k, a in enumerate(partials)) for i in range(n)]
    top = max(map(abs, w))
    return [v / top * PEAK for v in w]


def main():
    rate = int(sys.argv[2]) if len(sys.argv) > 2 else 22050
    for name in ORDER:
        s = render(name, rate)
        data = b"".join(struct.pack("<h", int(v * 32000)) for v in s)
        with open("%s/%s.wav" % (sys.argv[1], name), "wb") as f:
            f.write(b"RIFF" + struct.pack("<I", 36 + len(data)) + b"WAVEfmt " + struct.pack("<IHHIIHH", 16, 1, 1, rate, 2 * rate, 2, 16)
                    + b"data" + struct.pack("<I", len(data)) + data)
        print("%-8s %5d points, %.3f s" % (name, len(s), len(s) / rate))
    print("tune: %d rows, %.1f s" % (len(tune()), len(tune()) * TICKS / 50))


if __name__ == "__main__":
    main()
