# T100 Sings Christmas Carols

Six carols on the machine's one square-wave voice, Handel's "For unto us" among them: new Z80 machine code of 2026
on a self-starting disk for the Toshiba T100 and the Pasopia PA7010. The scores and the note events are those of
Poly-88 Sings Christmas Carols (`../../poly88/poly-88-sings-christmas-carols/src/carols.ts`), tuned as T-BASIC tunes
its SOUND statement. Formerly "The Christmas Player"; the disk's own title still says THE CHRISTMAS PLAYER in this
version.

## Run it

**Needs:** a Toshiba T100 or Pasopia PA7010 with a 5.25-inch drive as drive A, and its speaker.

**In the exhibit:** [Run online](https://exhibit.nullo.de/exhibit/t100-rust?software=t100.disk.christmas-player&do=start)
opens the T100 with the disk in drive A and switches it on; or the Library's *T100 Sings Christmas Carols* and
*Run*. By hand: insert `christmas-player-1.0.0.d88.bin` into drive A and switch the machine off and on. Browsers keep
the sound off until the page is touched once.

**On the real machine:** write `christmas-player-1.0.0.imd` (ImageDisk) to a double-sided double-density 5.25-inch
disk, for example with a Greaseweazle; put it in drive A and switch on. The disk starts by itself: the machine's IPL
loads the boot sector, which loads the player (16,231 bytes at 0100H, four tracks). The drive, the boot and every hardware behaviour
the disk relies on are in `../the-machine-and-its-story/REAL-HARDWARE.md`, which both disks share.

**What it shows:** `THE CHRISTMAS PLAYER`, "Six carols on the machine's one square-wave voice, tuned as T-BASIC
tunes its SOUND statement.", the six carols by number, and the keys: 1-6 play that carol; `A` all of them in turn;
`H` how it was made; `S` sound off and on; while a carol plays SPACE the next one, `M` or ESC the menu, `+` and `-`
faster or slower. A playing carol shows its title, the bar, the speed and the notes as bars.

## Build it

**Tools (pinned, in this repository):** Node.js 22.18 or newer, which runs the TypeScript build as it is; the ASM80
assembler 1.11.14 (Martin Maly, MIT) in `tools/asm80`. Nothing is installed.

**One command** (from the repository's root): `sh t100/build.sh` (both T100 disks, each image checked byte for
byte). In this folder `node build.ts dist 1.0.0` (also `npm run build`) writes `dist/christmas-player-1.0.0.d88.bin`,
`.imd`, `.img` (the raw sectors), the listing and the symbols. The disk's boot sector and form are those of *The
Machine and Its Story* (`../the-machine-and-its-story/asm`, `src/disk.ts`).

| Image (`../images/`) | Form | SHA-256 |
|---|---|---|
| `christmas-player-1.0.0.d88.bin` | D88, for emulators | `bafb2b159e02f551f18365633f65b5c69e70b16eb12531477611700a14376504` |
| `christmas-player-1.0.0.imd` | ImageDisk, to write a real disk | `91f8f225ef14f45ca636e9d2caed797d2d24add351a16c0c93f9da8b8d8000d9` |

**Verify:** `sh t100/build.sh` compares both files with the images and runs `sha256sum -c` on
`../images/SHA256SUMS`.

**Linux, macOS, Windows:** `node build.ts dist 1.0.0` runs the same on all three; `build.sh` needs a POSIX shell
with `cmp` and `sha256sum` (macOS: `shasum -a 256 -c`; Windows: Git Bash or WSL, or compare with `certutil
-hashfile <file> SHA256`).

**In this version:** the "how it was made" page's foot reads "Sources: tools/t100-christmas in the project's
repository; this pack's README", the program's path before it moved here. The text is part of the pinned bytes and
changes with the next version.

## Licence

MIT (`LICENSE`), the project's own work of 2026, except **carol 6** ("For unto us"): its note events come from
Nicolas Sceaux's LilyPond edition of Handel's *Messiah* (github.com/nsceaux/nenuvar, commit 4a3ac1ba1992), through
`../../poly88/poly-88-sings-christmas-carols/src/carols.ts`, and are licensed **CC BY-SA 4.0**, as is the carol as
built into the disk. The other five melodies are public domain. The disk holds nothing of Toshiba's.

## Provenance

`PROVENANCE`. The images are byte for byte the media of the library pack `t100.disk.christmas-player` 1.0.1 (disk
version 1.0.0).
