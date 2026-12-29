# BUSTIME 1 for the Atari Falcon030

BUSTIME measures how much time the video and the sound of a Falcon030 take from its processor. All of them share one
memory. How long each of them holds it on the machine as sold is in no document known to this project.

**No Falcon030 has run it yet.** It has been tested in emulation only. Reports from real machines are wanted: they are
what the program was written for.

## Run it

You need a Falcon030 with TOS 4 and a VGA monitor, a colour monitor or a television.

1. Copy [`BUSTIME.PRG`](images/BUSTIME.PRG) to a disk of the Falcon, or write the floppy image
   [`bustime.st`](images/bustime.st) (720 KB) to a floppy. The disk must not be write-protected.
2. Start the machine without a multitasking system and without accessories, and turn the sound down.
3. Start `BUSTIME.PRG` and press a key. It measures for about two minutes. The screen changes and flickers.
4. The result is in `BUSTIME.TXT`, beside the program.

### Send the result

Open an [issue with the form *Report from a real machine*](https://github.com/Markus-Apfelbeck/retro-software/issues/new?template=real-machine.yml)
and attach `BUSTIME.TXT` or paste its text. Useful with it: the revision of the board, an accelerator or a memory card, and
the kind of monitor. A report from a changed machine is welcome too, if it says what was changed. So is a report that the
program does not work.

### What it writes, and what it leaves alone

- It writes one file, `BUSTIME.TXT`, in the directory it was started from. An older file of that name is replaced.
- It opens no other file, and it does not use the disk controllers' registers.
- It does not change the settings that the machine keeps when it is switched off.
- It changes the video mode, the sound registers and two timers. At the end it sets the modes back, but not the addresses
  of the last sound.
- The system's clock stands still while a loop is timed, so it is slow afterwards. A restart puts everything back.

## How it measures

Interrupts and the processor's data cache are off. Six loops of 16 equal instructions are timed with the timers A and B of
the MFP, in steps of 1.6 microseconds:

| Loop | Instruction | What it shows |
|---|---|---|
| `register` | `add.l d1,d1`, from the instruction cache | whether the processor itself is stopped |
| `read.w`, `read.l` | reads of a word and a long word in the memory | how long they wait |
| `write.l` | writes of a long word | how long they wait |
| `rom.l` | reads of a long word in the ROM | whether the ROM waits as well |
| `fetch` | `nop` with the instruction cache off | how long the fetching of instructions waits |

Each loop runs for about a millisecond, at 20 places spread evenly over the picture. The report has the mean cost of one
instruction in clocks of 16 MHz, and the 20 single times. Their differences show the lines with a picture and the border.

There are ten video modes on a colour monitor and eight on VGA, from 40 to 768 words a line. The mode of 320 pixels in 16
bits is measured three times: without sound, with one stereo track and with four, at 49,170 Hz from the memory.

`python3 evaluate.py BUSTIME.TXT` works out how long the processor waited and what one burst of the video cost it.

Not measured: the transfers of floppy and hard disks, and the place of the bursts within a line.

## How it was checked

In emulation, under TOS 4.04 and EmuTOS 1.4, on VGA and on a colour monitor:

- With a memory that never makes the processor wait, no mode and no sound changes any loop.
- With a memory that is taken for 17 clocks by every burst, only the three loops on the memory become slower.
  `evaluate.py` finds between 16.1 and 17.3 clocks a burst in all modes.

## Build it

`sh falcon/bustime/build.sh` builds the program and the floppy image and compares both with the published ones. It needs
Python 3, and gcc and binutils for `m68k-linux-gnu`. The published files are the work of GCC 14.2.0-19 and binutils 2.44 as
Debian 13 has them; with another version the build says so and does not compare.

| File | What it is |
|---|---|
| `bustime.c` | the measurement and the report |
| `start.s` | the start, the system calls and the timed loops |
| `evaluate.py` | the evaluation of a report |
| `link.ld`, `build.sh` | the build; the program file and the floppy are written by two tools in [`../../willi/tools/`](../../willi/tools/) |
| `README.TXT` | the text on the floppy |

## Licence and sources

MIT, see [`LICENSE`](../../LICENSE). The program is the project's own work. The registers and system calls are used as *The
Atari Compendium* (S. Sanders, 1994) and Motorola's manuals of the MC68030 and MC68901 describe them.
