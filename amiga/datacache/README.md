# DataCache

A start command for a floppy that boots an Amiga with a 68040 by itself. It switches the processor's data cache on.

On such an Amiga the system starts with the instruction cache alone. AmigaOS switches the data cache on later, with
`SetPatch` and `68040.library` from the Workbench disk. A floppy without those files leaves it off, and so does the free
system ROM AROS. Programs then run more slowly than the machine can.

## Use

Copy `DataCache` to the drawer `C` of the floppy and make it the first line of `S/Startup-Sequence`:

```
DataCache
```

It prints one line that says what it did, and a script always goes on after it.

**To leave the cache off,** hold the left mouse button while the floppy starts.

It changes nothing

- on another processor than the 68040, or on a system before version 37 (Kickstart 2.04);
- when the data cache is on already;
- while Workbench is running, or when it is started by an icon. It is for the start of a floppy only.

## How it works

The command does not write to the processor. It asks the system through exec's own call `CacheControl()` for the data
cache, for copyback and for the instruction cache, and then asks what the system has set. Which memory may be cached stays
the system's decision: its memory map keeps chip memory and the custom chips out of the cache.

**A known risk:** an expansion card or a driver that moves data past the processor without telling the system can show
faults when the data cache is on. The same is true with `SetPatch`. The left mouse button is there for this case.

## Build

`sh amiga/build.sh` (gcc and binutils for `m68k-linux-gnu`, Python 3). The result has to be the published file, byte for
byte.

## Sources

- *Amiga ROM Kernel Reference Manual: Includes and Autodocs*, 3rd ed. (Addison-Wesley, 1991)
- *Amiga Hardware Reference Manual*, 3rd ed. (Addison-Wesley, 1991), appendix F
- *The AmigaDOS Manual*, 3rd ed. (Bantam, 1991), for the format of the program file

MIT licence, see [`LICENSE`](../../LICENSE).
