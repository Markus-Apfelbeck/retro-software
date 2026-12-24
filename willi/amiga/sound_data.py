#!/usr/bin/env python3
"""sound_data: willi/front's sounds and tune for Paula: writes sound_data.h and sounds.raw beside this file (python3 amiga/sound_data.py).

Samples are signed bytes at PERIOD colour clocks of the PAL machine (3,546,895 Hz) a point, the bells at a slower rate: every byte is memory that the engine's tables and the opening book want.
sounds.raw goes into the program as a hunk of chip memory (tools/elf2hunk.py --chip), so the samples exist once.
Our own code, MIT licence.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "front"))
import sounds  # noqa: E402

CLOCK = 3546895
PERIOD = {"promote": 760, "check": 620, "mate": 920}       # the others 480 (7,389 Hz)


def rows(values, form, width):
    return ["    " + ", ".join(form % v for v in values[i:i + width]) + "," for i in range(0, len(values), width)]


def byte(v):
    return max(-127, min(127, int(round(v * 127))))


def main():
    o = ["/* sound_data.h -- written by sound_data.py from willi/front/sounds.py. Our own sounds and tune, MIT licence. */"]
    data, table = [], []
    for name in sounds.ORDER:
        p = PERIOD.get(name, 480)
        s = [byte(v) for v in sounds.render(name, CLOCK / p)]
        s += [0] * (len(s) & 1)
        table.append((len(data), len(s) // 2, p, name))
        data += s
    waves = []
    for name in ("bass", "lead", "chord"):
        waves.append((len(data), sounds.WAVES[name][0] // 2, name))
        data += [byte(v) for v in sounds.wave(name)]
    data += [0, 0]                                      # what a channel repeats after its sound: silence
    o += ["#define SAMPLE_BYTES %d" % len(data), "#define SILENCE_AT %d" % (len(data) - 2), "typedef struct { unsigned short at, words, period; } SoundAt;",
                                 "static const SoundAt sounds_at[] = {  /* in the order of SOUND_MOVE and the rest */"]
    o += ["    { %d, %d, %d },  /* %s */" % t for t in table] + ["};", "static const SoundAt waves_at[] = {  /* bass, lead, chord */"]
    o += ["    { %d, %d, 0 },  /* %s */" % t for t in waves] + ["};"]
    t = sounds.tune()
    used = [n for r in t for n in r if n > 1]
    lo, hi = min(used), max(used)
    o += ["#define TUNE_ROWS %d" % len(t), "#define TUNE_TICKS %d" % sounds.TICKS, "#define TUNE_LOW %d" % lo,
          "/* bass, lead, chord: a note's number, 0: the last one goes on, 1: silence */", "static const unsigned char tune_rows[TUNE_ROWS][3] = {"]
    o += rows(["{ %d, %d, %d }" % r for r in t], "%s", 8) + ["};", "/* the periods of a cycle of 16 points; the bass's 64 points take a quarter */",
                                                              "static const unsigned short periods[] = {"]
    o += rows([min(65535, round(CLOCK / (440 * 2 ** ((n - 69) / 12.0) * 16))) for n in range(lo, hi + 1)], "%d", 12) + ["};"]
    with open(os.path.join(HERE, "sound_data.h"), "w") as f:
        f.write("\n".join(o) + "\n")
    with open(os.path.join(HERE, "sounds.raw"), "wb") as f:
        f.write(bytes(v & 255 for v in data))
    print("sound_data: %d bytes of samples, %d rows" % (len(data), len(t)))


if __name__ == "__main__":
    main()
