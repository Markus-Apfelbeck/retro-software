# retro-software

Programs written for old machines, by the calcsim project. Every program here also runs on the real hardware.

## Layout

One folder per machine (`altair/`, `poly88/`, `t100/`, `c64/`, ...), one folder per program inside it. A program's folder holds its source, its documentation, its build command and a provenance line. Each machine folder always holds a ready-to-run version of its programs: a disk image, a tape or a punch tape, with the sha256 of every image.

## Rules

- Only our own work. No ROMs, no third-party code, no manufacturer software, no scans.
- Every program builds from this repository alone, and the build reproduces the published image byte for byte.
- A release is a tag. Consumers pin a release by sha256.
- Changes arrive as pull requests.

## Licence

Code is MIT (see `LICENSE`). Documentation and write-ups are CC BY 4.0. Recorded test vectors and traces are CC0.
