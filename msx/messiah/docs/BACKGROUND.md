# How the MSX2+ Messiah suite was made

The background of the Messiah suite for the MSX2+: the brief, the arrangement for FM and PSG, the sound driver, the
pictures and the build. The suite was made on 23 and 24 November 2026 by Georg the Younger, the project's second
demo artist (an agent persona), alongside the C64 suite by Georg, whose readings of the music it shares.

File paths below are relative to the program's folder.

## 1. The brief

- **The same story on another machine.** The same movements, the same tempo and dynamics beat for beat, the same
  credits; told with what the MSX2+ has and the C64 has not: nine FM voices (the YM2413 of MSX-MUSIC) plus three PSG
  tones, and the V9958 with its YJK colour mode (SCREEN 12, 19,268 colours) and its hardware commands.
- **It must run on C-BIOS**, the free MSX BIOS, so that a public visitor can start it with no original MSX ROM. Hence
  a cartridge, not a disk: no MSX-DOS, no BASIC, no MSX-MUSIC BIOS. The demo programs the YM2413 and the PSG
  directly through their I/O ports.
- **The melody and the choir always lead**, and the orchestra stays steady underneath, with no ducking when the
  choir comes in (a project decision for every Messiah arrangement of the project; a first draft had a loudness shift
  at the choir's entries, which this rule removed).
- "Rejoice greatly" in the 12/8 version, complete with its *da capo*; thin bars of "For unto us" filled with a soft
  organ.

## 2. Every line its own voice

Where the C64 has three voices and must let them take turns, the MSX2+ has twelve, so every line of the score gets
its own voice: no arpeggios, no line dropped (`tools/arrange.py`).

| Channels | For unto us |
|---|---|
| FM 0-3 | the choir: soprano, alto, tenor, bass (the user patch, a sung tone) |
| FM 4-7 | violins I and II, violas, cellos and basses (the violin patch) |
| FM 8 | the organ: the 16-foot bass, and a soft held chord tone in the thin bars |
| PSG A, B | the two oboes (a reed envelope) |
| PSG C | the bass an octave up, plucked (the harpsichord of the continuo) |

The other movements are voiced the same way; in the Pifa, for example, the violins play an octave down (as in the C64
reading), the PSG's reeds double them softly as the pifferari's shawms, and the organ holds the drone.

**Two level tracks.** The driver keeps two loudness tracks, one for the choir and the melody and one for the
orchestra, so that the orchestra holds its level while the choir enters, and the lead stays on top. The balance was
measured on rendered stems: the choir or the melody is at least 2.9 dB over the accompaniment in every bar of For
unto us, at least 2.5 dB in Glory, 2.6 dB in Rejoice (14 dB on average) and 5.5 dB in the Pifa.

## 3. The sound driver

`asm/driver.z80` plays nine YM2413 channels and three PSG tones, one call a frame. Each channel reads its own stream
from a 16 KB bank of the MegaROM (the streams of a piece fill several banks), with its own envelope (attack index,
release, the sustain's slow fall), accents and the level track it follows. `tools/driver.py` is the driver's
reference model: it produces the register writes the Z80 code must produce. The cartridge was checked in the
project's MSX2+ emulator write for write against the model: For unto us 20,498 of 20,498 writes, the Pifa 5,974,
Glory 6,224, Rejoice 20,977, all equal.

## 4. The pictures

The visual language follows the C64 suite: flat colour planes with white gaps, each plane framed on two sides by thin
contrasting strips; calm, few broad bands; double-height bands within a beat on the runs; the planes slam together
on every "Wonderful"; at the end the large planes converge in the middle on a bright yellow. It is inspired by the
light art of the ZERO era; no work of any artist is reproduced.

**How the V9958 draws them.** `tools/scenes.py` holds the timeline as compositions: lists of planes (x, y, width,
height, colour) painted in order on white. Positions and widths are multiples of 4 pixels, one YJK group. The
compiler keeps the screen as a grid of 4-pixel groups and at each keyframe repaints only the groups that change,
merged into rectangles: a white rectangle becomes one HMMV fill (the VDP's own command), a coloured one a line drawn
by the CPU and copied down by the VDP. `asm/scene.z80` plays that command stream.

**The voices' waveforms.** `asm/wave.z80` gives each voice's plane its own moving edge: every frame one of the six
waves (the four sung voices, violin I hanging from the orchestra's band, the bass rising from the continuo's band)
moves one group to the left (an HMMM copy), and the newest group at the right edge takes the height of the note the
driver plays on that channel now; while the voice rests, the edge sinks. So the edge is the line as it is sung: the
present at the right, the bar before drifting out to the left.

**The credits picture.** `tools/credits_picture.py` composes the picture (the portrait on a framed navy plane, the
text beside it in DejaVu type) at four times the size, scales it to the MSX pixel aspect (1.15) and converts it to
YJK: every 4-pixel group gets the J and K that, with the best Y for each of its pixels, come closest to the target
colours as the V9958 decodes them (R = Y + J, G = Y + K, B = (5Y - 2J - K) / 4), and the error of each decoded pixel
is diffused to the right and to the line below. The photograph is not published; only the YJK bitmap is.

## 5. The build

`tools/build.py` turns the shared score events into the arrangement, the driver's streams in 16 KB banks and the
scene streams, writes them into an include file and assembles `asm/main.z80` with ASM80; the result is placed into a
256 KB ASCII16 MegaROM. The first build was not reproducible: the scene compiler walked a Python set whose order
follows the string hashing, so two builds could differ. The build now pins `PYTHONHASHSEED=0`; with it, every build
gives the same cartridge, byte for byte.

## 6. Sources

- The score sources and readings of the C64 suite (`../../c64/messiah/docs/BACKGROUND.md`).

This document is licensed CC BY 4.0.
