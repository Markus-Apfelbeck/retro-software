# Drivers for ReactOS

Two drivers for [ReactOS](https://reactos.org) 0.4.16 on a PC of the middle 1990s:

| Driver | Hardware | What it does | Guide |
|---|---|---|---|
| [OpenGL on the Matrox Millennium](millennium-opengl/INSTALL.md) | Matrox Millennium for PCI (MGA-2064W) with 8 MB | OpenGL 1.1 in which the card draws the plain shaded triangles and the processor everything else | [INSTALL.md](millennium-opengl/INSTALL.md) |
| [Sound on the CS4232](cs4232/INSTALL.md) | the Crystal CS4232 of a plug and play sound card or main board | wave playback for all programs | [INSTALL.md](cs4232/INSTALL.md) |

Each works without the other. `images/reactos-drivers.iso` is a CD image with both, for a PC without a network.

## State

**Written and tested only on an emulated PC, never on a real card.** That PC has a Pentium Pro, Intel's 440FX chip set, a
Matrox Millennium with 8 MB and a CS4232. Reports from real hardware are welcome, above all the bad ones. The drivers
run inside the system's kernel, and ReactOS itself is alpha software: use them at your own risk, on a disk with
nothing dear on it.

Both guides were followed word for word on a freshly installed ReactOS 0.4.16: each driver alone, both together, taking them out again,
and the way back after a driver that stops the system (a faulty one was put in its place on purpose).
After the last change of `cscinst` two of these steps were not repeated: the sound driver alone on a fresh system, and its removal while
the chip is out.

Two things belong to that emulated PC and not to the steps:

- Its BIOS lists the memory in a way that ReactOS's loader stumbles over. A small boot sector, added to the test copies
  of the ReactOS CD and of the driver CD, puts that right before ReactOS starts.
- It has no ACPI. There ReactOS 0.4.16 loses keyboard and mouse from the second start after its installation. Their entries in the registry
  were completed once on the test disk, from outside.

### Limits of the OpenGL driver

- One window at a time is drawn by the card: the first one of the first OpenGL program. The program's other windows are drawn by the
  processor until that window is closed, other programs until that program ends.
- The desktop must have 32 bits of colour and at most 1,048,576 pixels (1024 by 768 fits, 1152 by 864 too). With other settings OpenGL
  programs get the system's own renderer.
- The card draws triangles with one colour or shaded, with a depth test. A picture with textures, blending, fog, lines or points is
  finished by the processor.
- The depth has 16 bits.
- While it draws, a program waits for the card in the kernel. How sound or other devices fare beside that on a real PC is not known.
- Each finished picture still goes through the processor on its way to the window. The driver is a beginning, and nothing is
  claimed here about its speed.
- A Millennium with 2 or 4 MB, the Millennium II and the Mystique are not supported; the driver refuses to start on them.

### Limits of the sound driver

- Playback only: no recording, no MIDI, no FM synthesis, no joystick port.
- One program at a time. A second one is told that the device is in use.
- No volume control yet.
- The chip's own rates only: 8, 11.025, 16, 18.9, 22.05, 32, 33.075, 37.8, 44.1 and 48 kHz, in 8 or 16 bits, mono or stereo. There
  is no conversion of other rates.
- Pause and stop come up to a tenth of a second late, because the driver plays its buffer to the end; without that the end of every
  sound would be missing in ReactOS 0.4.16.

## Build

`sh reactos/build.sh` builds everything from the sources in this folder and compares it with the published files. It needs mingw-w64 for
i686; the script names the exact versions.

## Licence

GNU General Public License, version 2 or later ([COPYING](COPYING)), unlike the rest of this repository. The files of Mesa 2.6 in
`millennium-opengl/mesa`, by Brian Paul and the ReactOS project, are under the GNU Library General Public License, version 2 or later
([COPYING.LIB](millennium-opengl/COPYING.LIB)). [NOTICE](NOTICE) names all parts, [PROVENANCE](PROVENANCE) the documents the drivers were
written from. The code was written with the help of AI.

The pictures in the guides show ReactOS 0.4.16, by the ReactOS project. The small ReactOS logo in one title bar is by Krzysztof
Blaszczyk, CC BY-SA 3.0.
