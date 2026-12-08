# The Messiah demo's music: "For unto us a child is born" on one SID

The music of the demo: Handel's chorus "For unto us a child is born" (*Messiah* HWV 56, No. 12), all 99 bars, on a stock C64's three SID voices. Phase 1: the arrangement, the player and audio renders; the visuals come in phase 2.

## Credits and licences
- **Music:** G. F. Handel (1741), public domain.
- **Note text:** after the edition by Nicolas Sceaux, CC BY-SA 4.0 (github.com/nsceaux/nenuvar, `Haendel/Oratorio/Messiah/AMchorus`; the commit and the files' SHA-1s are in `src-nsceaux/`). The files in `src-nsceaux/` and the generated music data (`build/music.asm`, the PSID's data part) are **CC BY-SA 4.0**.
- **Code** (`tools/`, and the shared player `../sid-player/player.asm`): **MIT**, new code of this project.

## Files
| File | What |
|---|---|
| `tools/score.py` | our reader for the edition's LilyPond parts (absolute italiano notes, ties, plain `R1` rests) |
| `tools/arrange.py` | the arrangement and the interpretation: sections (who plays what), the tempo map, the dynamics map, the accents, the instruments, the tuning; writes `build/music.asm` and `build/arrangement.json` |
| `../sid-player/player.asm` | the shared 6502 player (ACME): three event streams, a tempo curve (one increment a beat), dynamics (volume, filter cutoff and resonance, sustain levels), vibrato, pulse-width sweeps, accents; arpeggios and hard restart per instrument (unused in draft 2) |
| `tools/build.py` | arrangement + `acme` + PSID header: `build/messiah.sid` (song 1 voiced for the 8580, song 2 the 6581 fallback; CIA timer at 100 Hz) |
| `tools/arc.py` | loudness and brightness per bar of a render, against the planned level (the arc of tension) |

## Build and render
```
cd c64/messiah/demo
python3 tools/build.py                      # build/messiah.sid (A = 440 Hz, equal temperament)
cd ../..                                    # c64/
```
Needs `acme` (the ACME cross-assembler).

## The demo (phase 2)
| File | What |
|---|---|
| `demo.asm` | the visuals: colour planes per SID voice that dissolve into waves, lines and one vector line; stacked fields and the raster light (12 bands of 16 lines in each acclamation's colour family) by raster splits, each written in the horizontal blank by its own interrupt entry; the border one calm colour a frame, written only in the vertical blank; the acclamations' slams; the lens, the meander and the sine scroller (sprites); open top and bottom borders; at the final chord the planes close in on a light-yellow field; then the end credits "In Memoriam Roland" (a hires screen with the portrait) over the chorale "Ach Herr, lass dein lieb Engelein", quietly, from a second copy of the player; then "press any key to restart" (everything as loaded, from bar 1); its own interrupt vectors (KERNAL banked out) |
| `tools/demo_tables.py` | the tables (character set, sections, the light's colour families, the closing planes' rectangles) |
| `tools/credits.py`, `tools/portrait.py`, `data/portrait.asm` | the end credits' screen; the portrait as a grey-ramp hires bitmap (made from a photograph, used with the family's agreement, that is not in the repository; only the bitmap is) |
| `tools/build_demo.py` | everything in one ACME pass, with the chorale's player at $9000: `build/demo.bin` ($1000-$bf3f), `build/demo.prg`, `build/demo-run.prg` (starts with RUN) |
| `tools/framed_mock.py` | mock-ups (stills, not the demo) of planes edged by contrasting bands, for the next chapters |

Out since 23 Nov 2026 (project decisions; in the history before that date): the star still (a half FLI), the
rectangular fractal and the rose window.

## Measurements (23 Nov 2026)
- Note-ons reaching the SID equal the arrangement's notes on all three voices (806 / 824 / 504).
- The player: about 650 cycles a call on average, 2,500 at most; twice a frame.
- The x64sc gate: 9 shots across the piece (the planes, the lens, the scroller, the vector line, the fractal, the still): 0 differing pixels.
- Credits in the scroller: Handel; after the edition by Nicolas Sceaux, CC BY-SA 4.0; "inspired by the light art of the ZERO era".
