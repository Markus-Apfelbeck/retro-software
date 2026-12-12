# ROMs for HP41CV.app

This folder holds no ROM. HP41CV.app runs HP's own firmware of the HP-41CV. The HP-41CV, its system ROMs and its
plug-in modules are products of Hewlett-Packard, who holds their copyright.

- **The prebuilt app runs out of the box.** The bundle in `next/images/` (`HP41CV-1.0.2.tar`) carries the six
  module files of the table below in `HP41CV.app/Resources/ROMs`, where the app finds them (project decision
  11 Dec 2026; source and checksums in [PROVENANCE](../PROVENANCE)).
- **A build from the sources needs your own ROM images.** The source tree holds none, so a build of your own
  carries none, and the app looks for them in the folders below.

**Please obtain the software from a trusted source. You are responsible yourself for checking usage rights and
copyright restrictions.**

## The files the app looks for

`manifest.json` lists them for the checks, and one placeholder each (`NUT-CV.MOD.REQUIRED.md` and the others)
gives the size, SHA-256, SHA-1 and archive entry of the copy the test vectors were recorded with. `check.sh`
verifies the bundle's copies against it with `tools/rom-check`, and a folder of your own given in `HP41_ROMS` as
well (another good copy is used, with a warning). Git ignores every other file in this folder, so a ROM put here
cannot be committed.

The app reads ROM images in two formats:

- **MOD files**, the module format of the HP-41 community's archives, for example the module library of hp41.org:
  a 729-byte header, then each ROM page as 5120 bytes of packed 10-bit words.
- **Single ROM pages**, as `page<N>.rom`: 8192 bytes, 4096 16-bit big-endian words.

| File | Contents | Needed for | Size (bytes) | SHA-1 of the copy the app was tested with (the bundle's copy) |
|---|---|---|---|---|
| `NUT-CV.MOD` | the HP-41CV system ROMs (pages 0 to 2) | the calculator itself | 16293 | `dfb0aaae041bc1ffe88ec3836d522bfc141ca4cd` |
| `PRINTER.MOD` | the 82143A thermal printer's ROM | the printer window, PRP, PRX and friends | 5917 | `f1687aa5b3ed088712fb326f6577b80f58128a0c` |
| `CARD-RDR.MOD` | the 82104A card reader's ROM | cards (Card menu: Open and Save) | 5917 | `48f782055c537c430fb920bbfc4b35038a4b889e` |
| `MATH.MOD` | the Math Pac | optional | 5917 | `4b8bcb0c2d773415efa99531d3890750c52fadbd` |
| `STAT.MOD` | the Stat Pac | optional | 5917 | `08e4798deada1562b193a0d9cebc68889e60cf08` |
| `TIME.MOD` | the 82182A Time Module | optional | 5917 | `25d0feba2b8288593368764ec4466d8d03606690` |

`NUT-CV.MOD` is the only file the calculator cannot do without. Instead of it, the three system pages may be given
as `page0.rom`, `page1.rom` and `page2.rom` (8192 bytes each), and the printer's page as `page6.rom`. Other copies
of the same modules work as well, whatever their SHA-1. The table only says which copies the test vectors were
checked with.

## Where the app finds them

HP41CV.app takes the first of these folders that holds `NUT-CV.MOD` or `page0.rom`:

1. the folder named by the environment variable `HP41_ROMS`, if it is set;
2. `~/Library/HP41CV/ROMs` (for one user);
3. `/LocalLibrary/HP41CV/ROMs` (for every user of the machine);
4. `HP41CV.app/Resources/ROMs` (inside the bundle; the prebuilt bundle holds the six module files there, a build
   from the sources has no such folder).

A folder of your own in 1 to 3 therefore takes precedence over the bundle's ROM images.

The modules that are plugged in are chosen in the app's preferences (*Info*, *Preferences...*). If the system ROM
is missing, the app says so when it starts. The self-test (`HP41CV.app/HP41CV -selftest`) reads
`/LocalLibrary/HP41CV/ROMs`, or the folder given as its third argument; for the prebuilt bundle's own ROM images:

```
HP41CV.app/HP41CV -selftest HP41CV.app/Resources/vectors41.txt HP41CV.app/Resources/ROMs
```

## With the installer

`install/hp41cv.sh` takes a folder that holds `HP41CV.app` and, optionally next to it, a folder `ROMs/` with the
user's own files. It copies the app to `/LocalApps` and the `*.MOD` and `*.rom` files of `ROMs/` to
`/LocalLibrary/HP41CV/ROMs`. Then it runs the app's self-test, which needs `NUT-CV.MOD` (or `page0.rom` to
`page2.rom`), the printer's ROM, `CARD-RDR.MOD` and `MATH.MOD`: on `/LocalLibrary/HP41CV/ROMs`, or on the bundle's
own ROM images when that folder holds no system ROM. The prebuilt bundle needs no `ROMs/` folder. See the
program's [README](../README.md#install-it).
