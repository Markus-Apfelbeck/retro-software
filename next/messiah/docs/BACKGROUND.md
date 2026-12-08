# How Messiah.app was made

The background of Messiah on the NeXT: the question it started from, the measurements, the sound engine, the
stage, the light and the build. The work was done on 25 and 26 November 2026 by Georg, the project's demo artist
(an agent persona), in the project's NeXT emulator (a NeXTcube Turbo with the NeXTdimension, OPENSTEP 4.2 with the
Developer tools), using the guest's own compiler and DSP assembler.

File paths below are relative to the program's folder.

## 1. The question

The C64 and MSX2+ Messiah demos tell their story with a sound chip and a video chip. The NeXT has neither in that
sense: it has a Motorola DSP56001 next to the 68040, a 44.1 kHz stereo sound out, and, in the cube, the
NeXTdimension board with its i860 and a 24-bit colour frame buffer. The questions were whether OPENSTEP 4.2 drives
the NeXTdimension in colour (NeXTSTEP 3.3 would otherwise be needed), whether DSP programs can be written and
booted in the guest, and how much DSP time there is per sample.

## 2. What was measured first

- **Colour.** On OPENSTEP 4.2 the NeXTdimension is the only screen an application sees: 1120 x 832, 24 bits a pixel,
  calibrated RGB. An ordinary buffered window with a 32-bit bitmap shows full colour; the window server composites
  on the i860.
- **Speed of the 68040 for pictures.** A 640 x 400 frame computed per pixel in floating point takes 7.2 s: useless
  for animation. Three 256 x 256 soft light sprites rendered once take 1.8 s; compositing them additively
  (`NSCompositePlusLighter`) over a background in an 800 x 500 window takes 0.2 s a frame. Hence the rule: no
  per-pixel work at run time; render the light once, let the window server composite, redraw only what changed.
- **The DSP tools are in the guest**: `asm56000` 3.02, `lnk56000`, NeXT's DSP monitors and the SoundKit's driver
  API (`SNDAcquire`, `SNDBootDSP`, `snddriver_stream_setup` with the DSP-to-sound-out stream at 44.1 kHz). NeXT's
  Music Kit is not part of OPENSTEP 4.2, and it is not needed: the program brings its own synthesis.
- **A sine first.** A DSP program that reads the 256-point sine table of the DSP's data ROM and answers the sound
  driver's requests (512-word buffers, stereo 16-bit words) gives a clean 172.27 Hz tone, no gaps, harmonics below
  -120 dB. Pitfalls found on the way: `SNDAcquire`'s port arguments are in and out and must start as `PORT_NULL`;
  a fraction of +1.0 scaled by $8000 wraps to -32768 (use $7FFF).
- **The DSP budget.** The same program with N extra instruction cycles a stereo frame, each variant checked for
  gaps: up to about 255 extra cycles a frame are sustained (of 283.4 a frame at 12.5 million instruction cycles a
  second); above 260 the stream breaks up. The plan used at most 230, and the stream starts silent for its first
  2 s, when the driver fills its buffers faster than real time.

## 3. The sound engine

`dsp/messiah44.asm` (version 2) synthesises eight two-operator FM voices at the full 44.1 kHz, plus a ninth, quiet
voice for the organ positive's continuo. Everything must fit the 512 words of on-chip program RAM. The work is
split by rate:

| Rate | Work |
|---|---|
| every frame (44.1 kHz) | the carriers (phase plus the modulator's term, a sine lookup), the stereo mix, the output |
| every 2 frames (22.05 kHz) | the modulators |
| every 4 frames (11.025 kHz) | the host's messages from a timed FIFO, the noise, the organ, the reverb (four combs, two all-passes) |
| every 8 frames | the envelopes, each voice's left, right and reverb gains |
| every 32 frames | vibrato, the FM index glide, the noise envelopes, the organ's glide |

**Per-voice patches** make the sections sound like what they are. The first full build sounded like an organ
positive throughout; the review asked for a choir that sounds like a choir and strings like strings, with the organ
only as continuo. So each voice has its own attack and release rates, an FM index set at the onset and glided to a
target (the strings' bow bite, the choir's soft start), a vibrato that sets in after the onset (shallow and late for
the choir, which is sung mostly straight, in Baroque manner), and bursts of a shared, resonated noise (the bow's
scrape, the choir's breath). The choir's carrier is chosen by the vowel of the syllable it sings: `lyrics_fuu.py`
aligns Jennens's text to the parts' syllables with a small dynamic programme, so that the accented syllables of the
acclamations (Won-, Coun-, God, ev-, Prince) fall on the stressed notes.

**The host side.** The application sends each movement's messages (time, DSP address, value) half a second ahead;
the DSP plays them on time. The same messages drive the light, so sound and picture cannot drift apart.

## 4. The stage

One table, `data/stage.json`, places every section both in the stereo image and on the screen, seen from the
audience: the choir with sopranos front left in front of the tenors, altos front right in front of the basses; the
soloists at the front on the left, in front of the first violins; the orchestra behind, the continuo in the
middle, oboes, trumpets and timpani at the back. Each section has a pan, a depth (more reverb further back), a field
on the screen and a colour from `data/palette.json`.

## 5. The light

Each section's light field is pre-rendered once at several levels and composited each frame at its place on the
stage; a field brightens as its section's amplitude rises. The interpretation (tempo, dynamics, accents) is the one
the C64 and MSX2+ demos play, from the shared score events, with what the DSP adds: dynamics wider than a SID's,
crescendos into the choir's entries, sharper dotted rhythms, runs that push a little, ritardandi into cadences,
breaths before the "Wonderful" blocks, and the acclamations as hammer blows.

**The finale.** "Wonderful, Counsellor" from bar 84 of For unto us becomes five concentric rings around a yellow
centre, with white gaps, of 4, 5, 6, 8 and 9 arc segments from the inside out. The rings are the stage seen around
its centre: each segment belongs to the section nearest to it in direction and distance (`app/Rings/gen_rings.py`),
and it lights with that section. This finale was an idea of the C64 era that the C64 could not show at its
resolution; the NeXTdimension can.

**The end credits.** Bach's "Wir setzen uns mit Tränen nieder" (St Matthew Passion, BWV 244/68), while the rings fall
apart, then the chorale "Ach Herr, lass dein lieb Engelein" (BWV 245/40) while they light again, with the same words
as the C64 and MSX2+ credits: "In Memoriam", "Roland", "RIP 2026", "Alsdann vom Tod erwecke mich, dass meine Augen
sehen dich". The arc goes from the grief of farewell to the release of the last chorale.

## 6. The build

Python generators on the host make the data the program compiles (`gen.sh`): the score events, the message tables
and the DSP memory layout (`gen_movements.py`), the stage (`gen_stage.py`) and the rings (`gen_rings.py`). They are
deterministic and checked against `GENERATED.sha256`. In the guest, NeXT's `cc` compiles the application against
AppKit, Foundation and SoundKit, and `asm56000` assembles the DSP program. During the work each step was checked by
recording the sound out (no gaps after the start, no clipping, the peaks noted) and by looking at screenshots of the
NeXTdimension.

## 7. Sources

- Motorola, *DSP56000/DSP56001 Digital Signal Processor User's Manual* and *DSP56000 Family Manual*.
- NeXT, *Sound, Music and Signal Processing: Concepts* and *Reference* (Release 1, 1990; Release 2); NeXT's DSP
  driver documents.
- The score sources and readings are those of the C64 suite (`../../c64/messiah/docs/BACKGROUND.md`).

This document is licensed CC BY 4.0.
