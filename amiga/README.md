# Commodore Amiga: files for a start floppy

Four small files for a floppy that boots an Amiga and starts a program by itself, without a Workbench disk.

| File | Goes to | What it does | Needs |
|---|---|---|---|
| [DataCache](datacache/README.md) | `C/` | switches the data cache of a 68040 on | does nothing where it does not apply |
| [EnvInRam](envinram/README.md) | `C/` | gives the system its place for settings, `ENV:`, in the RAM disk | Kickstart 2.04 or AROS |
| [CopyDrawer](copydrawer/README.md) | `C/` | copies a whole disk into the RAM disk, so that a program from a write-protected disk can save | Kickstart 2.04 or AROS |
| [mathtrans.library](mathtrans/README.md) | `Libs/` | sines, logarithms and the like, for programs that use the Amiga's own number format | 68020 or better |

They were tested in emulation only, on an Amiga 4000 with a 68040: DataCache, CopyDrawer and
mathtrans.library under AROS and Kickstart 3.1, EnvInRam under AROS. DataCache was also started on an Amiga 500, where it leaves the machine as it is.

A `S/Startup-Sequence` that uses the first two commands and starts a program from the second drive:

```
DataCache
EnvInRam
CD DF1:
ProgramName
```

The Amiga chess program is in another folder: [`../willi/`](../willi/README.md#calcsim-chess-amiga-500).

## Build

`sh amiga/build.sh` builds the four files and compares them with the published ones; `SHA256SUMS` holds their sums. It
needs Python 3, a C compiler with libquadmath, and gcc and binutils for `m68k-linux-gnu`.

The published files are the work of GCC 14.2.0-19 and binutils 2.44 as Debian 13 has them. Another version of the
compiler writes other code; the build then says so and does not compare. `hunk.py` turns the compiler's output into an
AmigaDOS program file.

## Licence

MIT, see [`LICENSE`](../LICENSE). Everything here is the project's own work. No file of Commodore's or of AROS is
included or was used as source.
