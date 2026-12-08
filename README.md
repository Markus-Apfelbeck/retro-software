# retro-software

Programs written for old machines, by the calcsim project. Every program here also runs on the real hardware.

## Layout

One folder per machine (`altair/`, `poly88/`, `t100/`, `c64/`, ...), one folder per program inside it. A program's folder holds its source, its documentation, its build command and a provenance line. Each machine folder always holds a ready-to-run version of its programs: a disk image, a tape or a punch tape, with the sha256 of every image.

## Rules

- Only our own work. No ROMs, no third-party code, no manufacturer software, no scans.
- Every program builds from this repository alone, and the build reproduces the published image byte for byte.
- A release is a tag. Consumers pin a release by sha256.
- Changes arrive as pull requests.

## Free third-party data in our programs (project decision of 8 Dec 2026)

A program may include third-party **data** (score data, type, pictures, texts) under a free licence that permits
redistribution, such as CC BY, CC BY-SA or the SIL Open Font Licence:
- the licence's text is included next to the data, and the program's `NOTICE` names the files, the owner, the
  source and the licence (the attribution);
- where the licence asks for it (CC BY-SA), what is made from the data carries the same licence, as the `NOTICE`
  says;
- data whose licence does not permit redistribution is linked, never copied.

The rules for code are unchanged.

## Licence

Code is MIT (see `LICENSE`). Documentation and write-ups are CC BY 4.0. Recorded test vectors and traces are CC0.
