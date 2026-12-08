# retro-software

Programs written for old machines, by the calcsim project. Every program here also runs on the real hardware.

## Layout

One folder per machine (`altair/`, `poly88/`, `t100/`, `c64/`, ...), one folder per program inside it. A program's folder holds its source, its documentation, its build command and a provenance line. Each machine folder always holds a ready-to-run version of its programs: a disk image, a tape or a punch tape, with the sha256 of every image.

## Rules

- Only our own work. No ROMs, no third-party code, no manufacturer software, no scans.
- Every program builds from this repository alone, and the build reproduces the published image byte for byte.
- A release is a tag. Consumers pin a release by sha256.
- Changes arrive as pull requests.

## Free third-party material in our programs (proposed with the Messiah import, 8 Dec 2026)

A program may carry third-party material that is not code (score data, type) when its licence allows
redistribution:
- the files are named in a `NOTICE` in the program's folder, with the owner, the source and the licence;
- where the licence asks for it (CC BY-SA), what is made from them carries the same licence, as the `NOTICE` says;
- material whose licence does not allow it is linked, never copied.

## Licence

Code is MIT (see `LICENSE`). Documentation and write-ups are CC BY 4.0. Recorded test vectors and traces are CC0.
