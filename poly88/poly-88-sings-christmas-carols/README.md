# Poly-88 Sings Christmas Carols

Six carols on PAiA's 8780 Equally Tempered D/A converter, Handel's "For unto us a child is born" among them: new
8080 machine code of 2026 for the PolyMorphic Poly-88 and the System 8813. One build writes the cassette (as a
`.cas` image and as a playable `.wav`) and an Exec disk. Formerly "The Christmas Player"; the program's own title
screen still says THE CHRISTMAS PLAYER in this version.

## What it plays

| Key | Carol | The tune's source (public domain) |
| --- | --- | --- |
| 1 | Jingle Bells | James Lord Pierpont, "The One Horse Open Sleigh" (1857); the chorus as sung since the 1890s |
| 2 | Silent Night | Franz Xaver Gruber, "Stille Nacht, heilige Nacht" (1818), words by Joseph Mohr |
| 3 | O Tannenbaum | Ernst Anschütz, "O Tannenbaum" (1824), to a traditional German folk tune |
| 4 | Deck the Halls | "Nos Galan", in Edward Jones, *Musical and Poetical Relicks of the Welsh Bards* (1794) |
| 5 | Joy to the World | Lowell Mason, "Antioch" (1839), to words by Isaac Watts (1719) |
| 6 | For unto us | G. F. Handel, *Messiah*, HWV 56 (1741), the chorus complete (99 bars, about four minutes), after the edition by Nicolas Sceaux (CC BY-SA 4.0) |

The 8780 sounds one note at a time. The player gives it more than PAiA's own Easy Music did: three octaves (C3 to
C6), dotted notes and ties, a tempo per carol (the + and - keys play it from 67 % to 200 %), articulation through
the card's gate flag D6 (legato keeps D6 set into the next note, staccato sounds half the length), and in Handel's
chorus two lines on one voice: on every tick of the 60 Hz clock while a note sounds, the tune for two ticks and the
bass for one, with the gate held. The screen shows the carol's title and composer, the bar, the speed and the note
sounding, with bars moving left as high as each note's pitch, drawn in the VTI's 2 x 3 graphics cells.

## Run it

**Needs:** PAiA's 8780 on port FFH (D0-D5 the semitone, D6 the gate). The Poly-88 with Monitor 4.0 and memory to
43FFH (the program is 9,141 bytes at 2000H), or the System 8813 with Exec and an Exec system disk in drive 1.

**In the exhibit:** [Run online](https://exhibit.nullo.de/exhibit/poly88?software=poly88.program.christmas-player&do=start)
opens the Poly-88 with the 8780 attached, loads the tape and starts it; or open the Library, choose *Poly-88 Sings
Christmas Carols* and *Run* (on the System 8813 model *Run* boots Exec 96 and starts the disk). Browsers keep the
sound off until the page is touched once. By hand on the Poly-88: Machine › Hardware add-ons, attach the PAiA 8780;
insert `christmas-player-1.1.1.cas` into the cassette deck; at the Monitor type `PXMAS` and RETURN. By hand on the
8813: attach the 8780; the Exec system disk in drive 1 and `christmas-player-1.1.1.dsk` in drive 2; at Exec's `$`
type `<2>Christmas` and RETURN.

**On the real machine:**
- **Cassette:** play `christmas-player-1.1.1.wav` (Polyphase, 2400 baud) from a recorder into the cassette
  interface, or record it onto a cassette first. At the Monitor 4.0 type `P` `XMAS` RETURN. The loader echoes the
  comment record, reads 36 records into 2000H and jumps to 2000H on the auto-execute record (about 45 seconds).
- **Disk (System 8813):** write `christmas-player-1.1.1.dsk` (89,600 bytes: 35 tracks of 10 sectors of 256 bytes,
  hard-sectored single density, track by track) to a disk. Boot Exec, put the disk in drive 2, type
  `<2>Christmas` RETURN (the file `Christmas.GO`, loaded and started at 3200H).

**What it shows:** the menu with the six carols and "The carols play automatically in 20 s", counting down. Keys:
1-6 play that carol; A all six in turn, then the page on how it was made; H that page; Q back to the Monitor or
Exec; during a carol SPACE the next one, M or ESC the menu, + and - faster or slower. With no key the carols play by
themselves, all six in turn, then again.

## Build it

**Tools (pinned, in this repository):** Node.js 22.18 or newer (it runs the TypeScript build as it is, by type stripping); the ASM80 assembler 1.11.14 (Martin Maly, MIT), a pinned copy in `tools/asm80` with its three small dependencies; the tape writer `shared/poly88-tape`. The
Messiah arrangement tools (`tools/messiah-*.py`) need Python 3 only to make the score again; the build does not run
them.

**One command** (from the repository's root):

```sh
sh poly88/build.sh     # every Poly-88 program, each image checked byte for byte
```

`node build.ts dist 1.1.1` in this folder (also `npm run build`) writes `dist/christmas-player-1.1.1.cas`,
`.wav`, `.dsk` and the tape and disk listings:

| Image (`../images/`) | SHA-256 |
|---|---|
| `christmas-player-1.1.1.cas` | `dd4c8a7b9cb1ed5cefd9352adeb84e77d9eefbf5e57baaa630a10e60acf44b9b` |
| `christmas-player-1.1.1.wav` | `6ec978bf9ad240092e95b1d9364d38dcacfbf9c5c73f04e1ac0ba220d2c337dc` |
| `christmas-player-1.1.1.dsk` | `a8d60e2dce830c24b01f9f14a7b7e0d890c2dcc44c48d735f303938f9b5d17dc` |

**Verify:** `sh poly88/build.sh` compares every built file with its image and checks `../images/SHA256SUMS`. By
hand: `cd poly88/images && sha256sum -c SHA256SUMS`.

**Linux, macOS, Windows:** the Node build is the same everywhere. `build.sh` needs a POSIX shell, `cmp` and
`sha256sum` (macOS: `shasum -a 256 -c`; Windows: Git Bash or WSL, or `npm run build` and `certutil -hashfile`).

## How it was made

- 8080 assembly (`asm/player.a80`), assembled by ASM80 1.11.14. The carols are typed as scores in a small text
  notation (`src/carols.ts`); `src/score.ts` compiles them to the player's note events.
- The tape's records come from `shared/poly88-tape` (POLYFORMAT, *POLY-88 System Volume II*, Appendix D); the
  disk's directory from `src/execdisk.ts`, written from PolyMorphic's *System Programmer's Guide*, Section 2, and
  checked by reading PolyMorphic's own Exec disks with the same rules.
- The tape build and the disk build differ in three places: where the program loads (2000H; Exec's USER area,
  3200H), where the screen is (the Poly-88's VTI at F800H; the 8813's at 1800H) and how a waiting key is seen (the
  Monitor's KBUFF at 0C0CH; Exec's ring buffer pointers at 2D82H and 2D84H). Time is the 60 Hz TIMER at 0C00H.
- The arpeggio costs at most 181 of the 30,720 states of a 60 Hz tick at 1.8432 MHz (0.6 %), counted from the
  listing by the 8080's published instruction timings.
- Tested on the emulator: the tape on the Poly-88 and the disk under Exec 96 on the 8813, every byte written to
  port FFH and its tick held to the score, and the pitch of every note of 8 ticks or more within 0.5 %.
- Nothing of PolyMorphic's or PAiA's is on the tape or the disk: the program uses the Monitor's and Exec's
  documented system cells only.

**In this version:** the "how it was made" page's footer reads "Sources: tools/poly88-christmas; the README of this
pack", the program's path before it moved here. The text is part of the pinned bytes and changes with the next
version.

## Licence

MIT (`LICENSE`), the project's own work of 2026, except **carol 6**: its note events (`src/carols.ts`, id
`for-unto-us`) and the carol as built into the media are derived from Nicolas Sceaux's LilyPond edition of Handel's
*Messiah* (github.com/nsceaux/nenuvar, `Haendel/Oratorio/Messiah/AMchorus`, commit 4a3ac1ba1992) and licensed
**CC BY-SA 4.0** (https://creativecommons.org/licenses/by-sa/4.0/). The other five melodies are public domain; their
transcriptions and all arrangements are the project's (MIT).

## Provenance

`PROVENANCE`. The images are byte for byte the media of the library pack `poly88.program.christmas-player` 1.1.4
(program version 1.1.1).
