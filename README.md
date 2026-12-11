# retro-software

Programs written for old machines, by the calcsim project. Every program here also runs on the real hardware, or on the documented machine with a documented replica part (see *Reconstructions and analyses*).

## Layout

One folder per machine (`altair/`, `poly88/`, `t100/`, `c64/`, ...), one folder per program inside it. A program's folder holds its source, its documentation, its build command and a provenance line. Each machine folder always holds a ready-to-run version of its programs: a disk image, a tape or a punch tape, with the sha256 of every image.

## Rules

- Only our own work. No ROMs, no third-party code, no manufacturer software, no scans. The exceptions are set out under *Reconstructions and analyses* and *ROM images in a prebuilt bundle*.
- Every program builds from this repository alone, and the build reproduces the published image byte for byte.
- A release is a tag. Consumers pin a release by sha256.
- Changes arrive as pull requests.

## Reconstructions and analyses

Some programs here reconstruct historic software, and some folders analyse it.

**Historic third-party code** may appear only:
- as a labelled scientific analysis of a historic work, or as a component of a reconstruction;
- credited to its owner, and under its owner's copyright, not the MIT licence.

Where it appears:
- a `NOTICE` file in its folder names the files, the owner, the source it was recovered from and its status;
- the reconstruction that uses it names it in its README.

The project's annotations to such code are CC BY 4.0.

**Historic programs printed as listings**: a program its publisher printed in full
as an object or source listing may be transcribed from the printed pages and published for its history, under its
owner's copyright, when its folder:
- quotes every copyright notice of the publications verbatim and states the rights situation neutrally;
- marks every change to the printed program with its source and reason;
- offers withdrawal to any rights holder who objects.

The first is SCELBAL (Scelbi, 1976–77) in `micral-n/scelbal/`.

**A replica part** (a card or device designed by the project where no original survives or was documented) is allowed
when two conditions hold:
- the program runs on the documented machine fitted with that part, and on the emulator;
- the part is documented in the program's folder and labelled as a replica wherever it appears.

## ROM images in a prebuilt bundle

One prebuilt bundle carries a manufacturer's ROM images, so that it runs out of the box (project decision
11 Dec 2026): `next/images/HP41CV-1.0.2.tar` holds the HP-41CV ROM images, Hewlett-Packard's copyright, in
`HP41CV.app/Resources/ROMs`. The rules for it:
- the ROM images are only in the prebuilt bundle, never in the source tree; a build from the sources needs the
  user's own;
- the executable in the bundle builds from this repository alone, byte for byte; the bundle adds the ROM images,
  each pinned by its sha256 (`next/hp41cv/GENERATED.sha256`);
- the program's `NOTICE` credits the copyright holder, says the files are not under the MIT licence and offers
  withdrawal to any rights holder who objects; its `PROVENANCE` names the source and the checksums of every file.

## Free third-party data in our programs

A program may include third-party **data** (score data, type, pictures, texts) under a free licence that permits
redistribution, such as CC BY, CC BY-SA or the SIL Open Font Licence:
- the licence's text is included next to the data, and the program's `NOTICE` names the files, the owner, the
  source and the licence (the attribution);
- where the licence asks for it (CC BY-SA), what is made from the data carries the same licence, as the `NOTICE`
  says;
- data whose licence does not permit redistribution is linked, never copied.

The rules for code are unchanged.

## Licence

Code is MIT (see `LICENSE`). Documentation and write-ups are CC BY 4.0. Recorded test vectors and traces are CC0. Historic third-party code keeps its owner's copyright, as its folder's `NOTICE` says, and so do the HP-41CV ROM images in `next/images/HP41CV-1.0.2.tar`.
