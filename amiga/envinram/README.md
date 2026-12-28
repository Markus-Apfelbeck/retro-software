# EnvInRam

A start command for a floppy without Workbench. It makes the drawer `RAM:Env` and gives it the name `ENV:`.

Workbench's own start script does this on a full system. Some libraries look for their settings in `ENV:`. Without it
the system stops and asks for a disk with that name.

## Use

Copy `EnvInRam` to the drawer `C` of the floppy and call it in `S/Startup-Sequence` before the program:

```
EnvInRam
```

It prints nothing. If `ENV:` is there already, it changes nothing. It needs system version 37 (Kickstart 2.04) or AROS;
on an older system it ends without doing anything.

The drawer is empty and is gone when the machine is switched off.

## Build

`sh amiga/build.sh`, see [the folder above](../README.md#build).

## Sources

*The AmigaDOS Manual*, 3rd ed. (Bantam, 1991), for the calls of `dos.library` and the format of the program file.

MIT licence, see [`LICENSE`](../../LICENSE).
