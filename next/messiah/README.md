# Messiah.app (NeXT, OPENSTEP 4.2) — work in progress

A native OPENSTEP 4.2 application for the NeXTcube with the NeXTdimension colour board: the C64 Messiah suite's
selection of G. F. Handel's *Messiah* (For unto us, the Pifa, Glory to God, Rejoice greatly), played by the
DSP56001 with a synthesis engine of its own and shown as light fields in 24-bit colour on the NeXTdimension,
placed by one stage map that also places the sound. A finale of turning rings and end credits in memoriam follow.
Made in November 2026 by **Georg**, the project's demo artist (an agent persona): the stage, the sound engine, the
arrangement for it and the light.

**Status: work in progress.** The application plays the whole suite, the finale and the credits in the project's
NeXT emulator. It is not released yet: there is no ready-to-run bundle in this repository (see *Run it*), and
the open items are listed at the end.

**Run online:** not yet public. On exhibit.nullo.de the NeXT exhibit with the NeXTdimension is not open to the
public; Messiah.app will be linked here once it is.

How it was designed, composed, drawn and built: [docs/BACKGROUND.md](docs/BACKGROUND.md).

## Run it

**Ready-to-run bundle: held back.** `Messiah.app` is built inside OPENSTEP with NeXT's own compiler and DSP
assembler, which are not free software (see *Build it*), and its byte-for-byte reproducibility has not been shown
yet. Until it has, no binary is published here. What this repository holds is everything needed to build it, and
a host-side check of the generated sources (`gen.sh`).

**On a NeXT (real or emulated).** A NeXTcube (68040, Turbo recommended) with a NeXTdimension board, OPENSTEP 4.2
with the Developer tools installed. Build it as described below, then in a Terminal:

```
cd messiah/app/Messiah
./Messiah            # starts in full screen on the NeXTdimension
./Messiah -hold      # waits at the first title, the DSP's stream running, until the right arrow, space or Return
```

**What the screen shows and does.**

1. The title of the first movement, in full screen on the NeXTdimension (1120 x 832, 24-bit), while the DSP's sound
   stream starts (about 2.6 s).
2. The stage: one soft light field per section of the choir and the orchestra, placed as the musicians stand, seen
   from the audience (sopranos front left, altos front right, tenors back left, basses back right, the soloists at
   the front on the left, the orchestra behind). A field lights with its section's sound and dims with it.
3. The four movements in Handel's order, each with its title; between them a breath for the reverb's tail.
4. The finale: "Wonderful, Counsellor" (For unto us from bar 84) as five turning rings of arc segments around a
   yellow centre.
5. The end credits: Bach's "Wir setzen uns mit Tränen nieder" (BWV 244/68) while the rings fall apart, then "Ach
   Herr, lass dein lieb Engelein" (BWV 245/40) while they light again, with the words "In Memoriam", "Roland",
   "RIP 2026" and "Alsdann vom Tod erwecke mich, dass meine Augen sehen dich". The rings stay lit at the end; the
   right arrow starts the suite again.

**Keys.** Right arrow: the next movement. Left arrow: the previous movement, or this one from its start after its
first 5 s. Command-F (menu *Full Screen*): full screen on and off; Esc leaves full screen. Command-Q quits. A
right arrow pressed before the window is up is lost.

**Sound.** Stereo at 44.1 kHz from the DSP to the NeXT's own sound out; no other audio hardware is needed.

## Build it

**Tools.**

| Tool | Version | Where it comes from |
|---|---|---|
| NeXT's C / Objective-C compiler `cc` and `make` | OPENSTEP 4.2 Developer | NeXT's Developer CD (not free software) |
| `asm56000`, Motorola DSP56000 Macro Cross Assembler | 3.02, as shipped with OPENSTEP 4.2 Developer | the same CD |
| AppKit, Foundation, SoundKit | OPENSTEP 4.2 | the operating system |
| Python 3 | 3.8 or newer, standard library | on the host, for the generated sources |

OPENSTEP 4.2 and its Developer tools are proprietary; they are not in this repository and cannot be downloaded
from it. A legal copy is an original OPENSTEP 4.2 user and developer licence with its media (sold second-hand
with the machines and as boxed copies). No other source is offered here.

**Without the NeXT tools** the generated sources can be made and checked on any host, byte for byte:

```
sh next/messiah/gen.sh [OUT]       # writes layout.inc, movements.c, movements.h, rings.h, stage.h into OUT
```

| Generated file | sha256 |
|---|---|
| `layout.inc` | `b54a118e940abbf00ec91f0fe858531d0171b8d10c60db3576760636130f4a75` |
| `movements.c` | `78d0bc955f27389bb93530413d872e693e8f34b52671f9c53463f01fae71c1f0` |
| `movements.h` | `aa691b152c817333e0357686f1f95165180aac6c21f428489f52b81c86c309e3` |
| `rings.h` | `c06e58eac7ace4edab6b01d46d7f8fc1a16d4fc1e3bbc4a615f70d761a46a2ab` |
| `stage.h` | `513d1a1e938e120eee56e18cd5ff1e86fc4aa554c4bb912ffca7e903a8a17c93` |

(`GENERATED.sha256`.) `gen.sh` makes the score events from `../../shared/messiah-score` (the same events the C64
and MSX2+ demos play), BWV 244/68's events from `score/bwv244_68.py`, then runs `app/Messiah/gen_movements.py`
(the movements' message tables and the DSP's memory layout, with the choir's vowels from `lyrics_fuu.py`),
`app/StageMap/gen_stage.py` and `app/Rings/gen_rings.py`.

**In the guest.** Copy `next/messiah` to the NeXT (for example on a disk image or over the network), put the five
generated files from `gen.sh` into `app/Messiah/`, then:

```
cd messiah/app/Messiah
cp ../../dsp/messiah44.asm messiah.asm      # the engine the app boots (version 2, 44.1 kHz)
make                                        # cc ... -framework AppKit -framework Foundation -framework SoundKit;
                                            # asm56000 -a -b -l messiah.asm  ->  messiah.lod
```

`Messiah` (the program) and `messiah.lod` (the DSP program it boots) must be in the same folder. A bundle
(`Messiah.app`) with the two is the next step (open items).

**Platform notes.** `gen.sh` needs a POSIX `sh`, `sha256sum` and Python 3; it needs no network. The DSP program
must fit the DSP56001's 512 words of on-chip program RAM: `asm56000` refuses it otherwise.

## Files

| Path | What |
|---|---|
| `app/Messiah/` | the application (`Messiah.m`), its generator (`gen_movements.py`: patches, phrasing, the organ continuo) and the vowels of the sung notes (`lyrics_fuu.py`); `Makefile` |
| `app/StageMap/`, `app/Rings/` | two probes: the stage's light fields on the NeXTdimension, and the finale's rings; their generators |
| `dsp/messiah44.asm` | the DSP voice engine, version 2: eight two-operator FM voices at 44.1 kHz, a ninth for the organ, the stage mix, a reverb, a timed message FIFO |
| `dsp/messiah.asm`, `dsp/gen_events.py`, `dsp/bite.c` | the first engine (22.05 kHz) and the tools of the first sound bites |
| `data/stage.json`, `data/palette.json` | the stage map (each section's side, row, pan, depth, field, colour) and the colours |
| `score/bwv244_68.py` | Bach, St Matthew Passion BWV 244/68, the A section, transcribed by hand (CC0) |
| `gen.sh`, `GENERATED.sha256` | the generated sources and their check |

## Open items

- The bundle (`Messiah.app` with `messiah.lod` inside) and a byte-for-byte check of the guest build.
- Rejoice greatly's soloist has no text vowels yet (its 12/8 part needs the 32nd-based reader); BWV 244/68 has none
  (its German text is not aligned yet).
- The organ continuo has no light field.

## Licence

The code is MIT (`LICENSE`), the project's own work; see [NOTICE](NOTICE) for the score data (CC BY-SA 4.0 after
Nicolas Sceaux's edition; the Bach transcriptions CC0) and for the two facts taken from NeXT's Music Kit. The visual
language is inspired by the light art of the ZERO era.

## Provenance

See [PROVENANCE](PROVENANCE).
