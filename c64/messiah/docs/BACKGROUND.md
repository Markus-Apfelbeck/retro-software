# How the C64 Messiah suite was made

The background of *Messiah: a Christmas suite*: the brief, the reading of the music, the arrangement for one SID,
the pictures, and the build. The suite was made between 22 and 25 November 2026 by Georg, the project's demo artist
(an agent persona), in short drafts, each heard or seen and judged before the next one. The decisions named below
as project decisions were taken at those reviews.

File paths below are relative to the program's folder.

## 1. The brief

- **A stock C64 only.** Three SID voices, no second SID and no samples through the volume register. A two-SID
  version would play every choir line as a real voice, but would not run on the machines people own; samples
  would take most of the CPU from the pictures and sound far louder on the 6581 than on the 8580. The inner parts
  are carried by the three voices in turn, in the manner of the classic C64 composers, not by fast arpeggios.
- **Handel's *Messiah*, Christmas movements.** "For unto us a child is born" first; then the Pifa, "Glory to God"
  and "Rejoice greatly" in Handel's order. The Hallelujah chorus is left out on purpose.
- **Light, not figures.** No nativity scene: colour and light stand for it. The visual language is inspired by the
  light art of the ZERO era: large hard-edged colour planes that dissolve into waves and lines of light. No work of
  any artist is reproduced or quoted.
- **End credits in memoriam.** The suite closes with a portrait, "In Memoriam Roland", and Bach's chorale "Ach
  Herr, lass dein lieb Engelein" (St John Passion, BWV 245/40), played quietly.

## 2. Reading the music

"For unto us a child is born" (HWV 56, No. 12) is in G major, 4/4, *Andante allegro*, 99 bars in the text the
arrangement reads (Nicolas Sceaux's LilyPond edition). Handel built it in August 1741 from his own Italian chamber
duet *No, di voi non vo' fidarmi* (HWV 189); the long semiquaver runs on "born" come from that duet.

Two performing traditions were weighed:

| Tradition | Crotchet, about | Character |
|---|---|---|
| The large choir (the 1784 Commemoration, the 19th-century festivals, the English choral societies) | 72-88 | broad, legato runs, the acclamations sustained |
| Historically informed (from the 1980s) | 96-112 | light, detached runs, the acclamations in tempo |

The first draft played the historically informed reading at a crotchet of 100. On one SID it sounded chirpy and far
too fast: at that speed a semiquaver lasts 150 ms, too short for a soft attack and a real pitch. The second draft
moved to the large-choir breadth, **a crotchet of 82**: a semiquaver of 183 ms, long enough for the runs to sound
like voices. What stayed from the Baroque reading is its rhetoric, which does not depend on the tempo:

- **Terraced dynamics.** Handel marks only *piano* and *forte*. The orchestra drops to *piano* when the choir sings
  the theme and bursts into *forte* with the violins' semiquavers at each "Wonderful". Inside a terrace the music
  grows by texture: each new entry adds a voice.
- **The five acclamations** ("Wonderful, Counsellor, the mighty God, the everlasting Father, the Prince of Peace")
  are five separate accented block chords, in tempo, the accent and the sudden *forte* doing the work.
- **Dotting as written.** "And the government shall be upon his shoulder" keeps its plain dotted figures; sharpening
  them would turn a coronation of a child into a march.
- **Tuning:** A = 440 Hz in equal temperament (a draft with Handel's own pitch and a Baroque temperament was dropped
  for the pitch every listener knows). The frequency table is computed for the PAL clock, 985,248 Hz.

### The arc of tension

The chorus is four waves. Each builds by stacked entries and runs to a "Wonderful" block, its peak, and releases at
the "Prince of Peace" cadence; the waves grow, the fourth "Wonderful" is the summit, the final ritornello lets go.
The tempo follows the arc: a little push in the build-ups (to about 86), a broadening into each "Wonderful" (about
76-78), breaths before the last entries (64-66 on the rest beats), and a final ritardando to 56 on the last chord.
The level follows the same plan, bar by bar (`demo/tools/arrange.py`: the tables `SECTIONS`, `TEMPO`, `DYNAMICS`,
`ACCENTS`, `INSTRUMENTS`). The whole lasts 4 min 54 s.

## 3. Three voices for a choir and an orchestra

At every moment one voice carries the theme, one an inner line (the violins' runs, an organ pad or the alto), one
the continuo bass.

- **The melody and the choir always lead** (a project decision for every Messiah arrangement of the project): the
  lead voice's sustain lies above the others at every level, and the orchestra stays steady underneath, with no
  ducking when the choir comes in. `demo/tools/balance.py` measures the balance on solo renders of each voice.
- **The violins an octave down** where they accompany: warmer, and they leave the top to the voices.
- **A voice keeps its part while that part sounds**: no line is chopped between voices.
- **The instruments** are SID patches: a pulse wave with a late, shallow vibrato for a sung lead, a sawtooth for the
  violins, a softer sawtooth for an inner line, a triangle for the bass. Each patch has an 8580 setting and a 6581
  setting; the player tells the two chips apart at the start.
- **The player** (`sid-player/player.asm`), shared by every movement: three event streams, a tempo curve (one
  increment a beat), dynamics (volume, filter cutoff and resonance, sustain levels), vibrato, pulse-width sweeps and
  accents. It is called twice a frame from the raster interrupt, about 650 cycles a call on average and 2,500 at
  most.

**The other movements.**

- **Pifa** (No. 13), the pifferari's bagpipe music: violin 1 and violin 2 in thirds, both an octave down, on voices 1
  and 2; the bass's drone on voice 3. A dotted crotchet of 44 (132 quavers a minute, in 12/8), with Handel's *da capo* (A, B, A). The
  trills are the note and its upper neighbour alternating.
- **Glory to God** (No. 17) and **Rejoice greatly** (No. 18, the 12/8 version, complete with the *da capo*, about
  15 minutes): arranged by `suite/tools/sid_arrange.py` from machine-neutral score events
  (`../../shared/messiah-score/demo-score`), the same events the MSX2+ demo plays, so both machines keep the same
  tempo and dynamics beat for beat.
- **The chorale** BWV 245/40: transcribed for this program from the Bach-Gesellschaft edition (1863), the inner
  voice chosen beat by beat (alto or tenor), the fermatas as breaths, a crotchet of 74. It plays at 0.6 of the
  suite's volume under the credits.

## 4. The pictures

**The grammar: planes that dissolve into light.** A chord is all the voices at one moment: a plane. Counterpoint is
voices as lines through time: vectors; a run is a wave. So the picture follows the texture of the music:

- homophony and the orchestra's ritornelli: solid, still, hard-edged planes;
- the stacked entries: each entry adds a plane; where two overlap, a third colour appears;
- the runs and the dotted imitation: the planes' edges begin to wave and crack into lines and meanders;
- each "Wonderful": the planes re-form, one whole-screen plane slammed into place per acclamation, under a raster
  light;
- the final ritornello: the planes come back, calm, and close in on a light-yellow field at the last chord.

**One colour family per voice**, so a voice can be recognised both as a plane and as light: soprano blue, alto
purple, tenor orange, bass red, the violins yellow, each with its own ramp from dark to bright. The C64's sixteen
colours are hard, flat and few; the planes set saturated pairs against each other on purpose.

**The C64's means.**

| Effect | How |
|---|---|
| Colour planes | background and border colours changed by raster splits for horizontal edges; a solid-block character set and colour RAM for vertical edges, rewritten only where an edge moves |
| The raster light at the acclamations | 12 bands of 16 lines in the acclamation's colour family, each band written in the horizontal blank by its own interrupt entry |
| Wave edges | a plane's edge moved line by line from a sine table |
| The vector line, the meander, the lens | a line plotter; sprite chains and a multiplexed sprite ring |
| The scroller | a sine scroller in the open lower border |
| The border | one calm colour a frame, written only in the vertical blank |

The program runs with the KERNAL banked out and its own interrupt vectors; each movement's player and data are
loaded over the previous ones, and the panels are double-buffered, so nothing tears.

**What was left out.** Three ideas were tried and dropped at the reviews: a still of a ray star (a half FLI), a
rectangular fractal finale and a rose window of circle segments (too pixelated at the C64's resolution). The finale
went back to the large rectangular planes, converging on the bright yellow. Thin horizontal raster stripes were
replaced by fewer, broader bands (calmer), and colours at the top border are set with care. The rule for
flashes: never faster than the music; the fastest are the five acclamations, about one a second, each decaying over
about 160 ms, and nothing flashes over the whole screen faster than 3 Hz.

**The end credits.** One hires bitmap screen: coloured planes with white gaps, the portrait on the blue plane, and
the text in the C64's own mixed-case character set: "In Memoriam Roland", "RIP 2026" and the chorale's last lines,
"Alsdann vom Tod erwecke mich, dass meine Augen sehen dich". The portrait was made from a photograph by
`demo/tools/portrait.py`: scaled to the PAL pixel aspect (0.9365), reduced to the grey ramp (black, dark grey, grey,
light grey, white), and in each 8 x 8 cell the two greys that render the cell best are chosen, with error diffusion
inside the pair. Only the bitmap is published (`demo/data/portrait.asm`), never the photograph.

## 5. The build

Everything is made from text by small Python programs and assembled by ACME:

1. `demo/tools/score.py` reads the edition's LilyPond parts (absolute Italian note names, ties, rests);
   `demo/tools/arrange.py` makes the arrangement and writes the music data (`build/music.asm`) and a JSON summary.
2. `pifa/tools/arrange.py`, `suite/tools/sid_arrange.py` and `bach-chorale/tools/arrange.py` do the same for the
   other movements.
3. `demo/tools/demo_tables.py` writes the tables of the pictures: the character set, the sections, the light's
   colour families, the closing planes' rectangles, the scroll text.
4. `demo/tools/build_demo.py` assembles the resident program (`demo/demo.asm` with the player, from $0C00) and each
   movement as two parts (a player part at $1000 and a data part at $6000), the credits ($8C00, with a second copy
   of the player at $9000 and the bitmap at $A000), and writes them to the disk with `c1541`.
5. `demo/loader.asm` loads each part through the stock KERNAL routines (SETNAM, SETLFS, LOAD) when the movement
   before it ends, so the suite runs on any 1541 and needs no fast loader.

The build is deterministic: Python's string hashing is pinned (`PYTHONHASHSEED=0`), every table is computed, and two
builds give the same disk, byte for byte. `build.sh` checks that against the published disk.

**Checks during the work.** The note-ons that reach the SID were counted against the arrangement's notes (For unto
us: 806, 824 and 504 on the three voices); the player's cycles were measured per call; each draft was rendered to
audio and judged against the arc of tension (`demo/tools/arc.py`: loudness and brightness per bar against the
planned level); the pictures were checked frame by frame in the project's C64 emulator.

## 6. Sources

- G. F. Handel, *Messiah* HWV 56 (1741); J. S. Bach, *St John Passion* BWV 245 (1724): public domain.
- Nicolas Sceaux, LilyPond edition of *Messiah*, https://github.com/nsceaux/nenuvar, commit 4a3ac1ba1992 (CC BY-SA
  4.0).
- *Bach-Gesellschaft-Ausgabe*, Jahrgang XII/1, ed. W. Rust (Leipzig 1863), pp. 131-132.
- D. Burrows, *Handel: Messiah* (Cambridge 1991); J. P. Larsen, *Handel's Messiah* (1957); W. Shaw, *A Textual and
  Historical Companion to Handel's Messiah* (1965); J. J. Quantz, *Versuch einer Anweisung die Flöte traversiere zu
  spielen* (1752); J. Mattheson, *Der vollkommene Capellmeister* (1739).

This document is licensed CC BY 4.0.
