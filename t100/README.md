# Toshiba T100 and Pasopia PA7010

The Toshiba Pasopia PA7010 (Japan, 1981) and its export model, the Toshiba T100: a Z80A at about 4 MHz, 64 KB of RAM,
T-BASIC in 32 KB of ROM, text and a 160 x 200 eight-colour graphics mode, one square-wave voice, and 5.25-inch
drives. The programs here are self-starting disks: the machine's IPL reads the boot sector from drive A, and the
disk does the rest.

## Programs

| Program | What it does | Images (`images/`) | Run it | Build it |
|---|---|---|---|---|
| T100 Sings Christmas Carols | six carols on the machine's one square-wave voice, Handel's "For unto us" among them | `christmas-player-1.0.0.d88.bin`, `.imd` | [Run it](t100-sings-christmas-carols/README.md#run-it) | [Build it](t100-sings-christmas-carols/README.md#build-it) |
| The Machine and Its Story (the T100 Tour) | the machines' history in six chapters, English and Japanese, with music and demonstrations | `the-machine-and-its-story-1.5.0.d88.bin`, `.imd` | [Run it](the-machine-and-its-story/README.md#run-it) | [Build it](the-machine-and-its-story/README.md#build-it) |

Both run in the browser on the public T100 exhibit at exhibit.nullo.de (`/exhibit/t100-rust`): each *Run it* section has a link that opens
the exhibit with the disk inserted and the machine started.

## Images

`images/` holds each disk twice, with their SHA-256 in `images/SHA256SUMS`:
- `.d88.bin`: the D88 form emulators load;
- `.imd`: ImageDisk, the form a Greaseweazle or a similar tool writes to a real double-sided double-density
  5.25-inch disk.

`sh build.sh` builds both disks from this repository and checks every image byte for byte (Node.js 22.18 or newer;
nothing to install: the assembler is in `../tools/asm80`).

## Documents

- `the-machine-and-its-story/NOTES.md`: the Tour in full, version by version.
- `the-machine-and-its-story/REAL-HARDWARE.md`: every hardware behaviour the disks rely on, its source, and what is
  verified on the emulator or still to be checked on a real machine.
- `the-machine-and-its-story/TESTER.md`: the sheet for a test on a real machine.
- `the-machine-and-its-story/ASSEMBLER.md`: how the assembler is pinned and tested.

## Licence

The programs are MIT; the documents CC BY 4.0. T100 Sings Christmas Carols carries the note events of Handel's
chorus after Nicolas Sceaux's edition (CC BY-SA 4.0). The Tour carries the font k8x12 by Num Kadoma under its own
free licence. No ROM and nothing of Toshiba's is in this repository: the disks run on the machine's own IPL.
