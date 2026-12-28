# CopyDrawer

A command for a start floppy. It copies a whole disk, or a drawer, with everything in it into a new drawer.

Some programs save their settings and games beside themselves. On a write-protected disk the system then asks for another
disk, and the program waits. Started from a copy in the RAM disk, it can save, and the disk stays as it is.

## Use

Copy `CopyDrawer` to the drawer `C` of the floppy and call it in `S/Startup-Sequence`:

```
CopyDrawer DF1: RAM:Name
CD RAM:Name
ProgramName
```

It prints nothing when all is copied. The drawer it copies to must not exist yet. The drawer around it must.

The first fault ends the command: it names the file and returns 10, so that a script stops there. The copy is then not complete.

- **Copied:** the files, the drawers in them and the protection bits.
- **Not copied:** dates and comments. Disks with links were not tried.
- **Names** with spaces are not possible in the two arguments. In the drawers that are copied they are.
- **Space:** what is in the RAM disk is gone when the machine is switched off, and it takes memory from the program.

It needs system version 37 (Kickstart 2.04) or AROS.

## Tested

In emulation, on an Amiga 4000 with a 68040, under AROS and Kickstart 3.1: files of 0, 1, 487, 488, 32,768, 32,769 and
200,000 bytes, three drawers deep, from a write-protected floppy. Contents, sizes and protection bits were compared.

## Build

`sh amiga/build.sh`, see [the folder above](../README.md#build).

## Sources

*The AmigaDOS Manual*, 3rd ed. (Bantam, 1991), for the calls of `dos.library`, `struct FileInfoBlock` and the format of the
program file.

MIT licence, see [`LICENSE`](../../LICENSE).
