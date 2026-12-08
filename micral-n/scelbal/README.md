# SCELBAL on the Micral N

**SCELBAL** ("SCientific ELEmentary BAsic Language", S Introduction) is a BASIC interpreter for the Intel 8008 and 8080, published
in 1976 as a book of listings:

> Mark Arnold and Nat Wadsworth, *SCELBAL – A Higher Level Language for 8008/8080 Systems*, Scelbi Computer
> Consulting, Inc., Milford, Connecticut, 1976,

followed in 1977 by two supplements, the *SCELBAL Mathematical Functions Supplement (8008/8080)* (SIN, COS, ATN, LOG,
EXP and user functions) and the *SCELBAL Strings Supplement (8008/8080)* by Mark Arnold (string variables, arrays
and substrings; LEN, ASC, VAL, CHR$), and by six issues of *SCELBAL UPDATE* (1976–78) with corrections and reader
contributions. Scelbi sold the program as a book of listings, to be keyed in by its owners; *SCELBAL UPDATE* 01
announced paper tapes as an option.

This folder holds a transcription of the 8008 listings of the book and of both supplements, made from scans of the
printed pages, the sources generated from it, the published corrections, and a build for an emulated R2E Micral N
(1973, Intel 8008, 16 K) with a Teletype on its TTY coupler. The image `build/scelbal.bin` is SCELBAL with both
supplements and all corrections in one 16 K memory; it is loaded at 0000 and started by powering on.

## Provenance, in short

- **The program** is the work of Mark Arnold and Nat Wadsworth (Arnold's site states that Wadsworth wrote the
  floating-point package and Arnold the rest), published by Scelbi Computer Consulting, Inc. Nothing here was
  taken from another electronic copy: every byte comes from the scans of the printed listings (chapter 12 of the
  book, the supplements' "assembled listings").
- **The transcription** (`transcription/*.tsv`) holds one row per printed instruction or data byte, with the
  printed text, the scan page and the readings it rests on. `TRANSCRIPTION.md` describes the method.
- **The sources** (`src/core.asm`, `src/math*.asm`, `src/strings*.asm`) are generated from the transcription by
  `tools/gen_asm.py`; the build regenerates them and stops if they differ. Assembled with the pages as printed
  (`src/layout-printed.asm`), they reproduce every printed byte: 6,733 of the book, 942 of the Math Supplement and
  1,828 of the Strings Supplement. None differs.
- **The corrections** (`src/fixes/`) are those Scelbi published: the NOTES pages of the book, *SCELBAL UPDATE*
  issues 03–06. Each file names its source and reason; `CORRECTIONS.md` lists them, the published modifications
  that are not applied, and the discrepancies found in the book.
- **The glue** (`src/glue-micral-n.asm`) is new: the console, SAVE and LOAD routines the book leaves to its user,
  on page 00, which the book leaves free for them. It is marked as project work and is not part of SCELBAL.

## Layout of this build

| Pages (octal) | Contents |
|---|---|
| 00 | the glue: TTY console, SAVE and LOAD on paper tape (project work) |
| 01–32 | the main program as printed |
| 33–54 | the program buffer (the main program's own limit, 054 at 12 222) |
| 55–56, 57 | the main program's DIM routines as printed; the array values table |
| 60–64 | the Math Supplement, printed for pages 50–54, moved by 10 pages |
| 65–77 | the Strings Supplement, printed for pages 42–54, moved by 23 pages (65 its symbol table, 66–67 string storage, 70 its work page, 71–77 its routines) |

The supplements were printed for addresses that overlap each other and the program buffer; one memory holds all
three only with the supplements moved. Moving a supplement changes exactly the page bytes its listing marks with
`**` or `$$`; the sources write those as symbols (`MSPAGE`, `SSPAGE`, `SSBUFL`), whose values are in
`src/layout-printed.asm` and `src/layout-micral-n.asm`. A supplement's patches to the main program stay where they
are printed (`src/math-patches.asm`, `src/strings-patches.asm`).

## Using it

- **Power on.** The glue enters the work of the SCR command (11 012) and SCELBAL prints `READY`. The book asks for
  SCR first (S 14-1); the Strings Supplement's pointers are set only by it.
- **The console** is the Teletype: 110 baud, upper case. SCELBAL echoes nothing itself; the glue echoes every key.
  The book's up-arrow (exponentiation) is the key `^`. CONTROL/C stops a program waiting for input.
- **SAVE** punches the program buffer from 33 000 to its end pointer (26 364/26 365), then the pointer, as blocks
  of Scelbi's hexadecimal paper-tape format (*SCELBAL UPDATE* 01, pp. 2–3: `:`, count, address, type `00`, data,
  checksum; a count of `00` ends the file). Switch the punch on before SAVE; SCELBAL's own READY message begins
  with DC4, which switches an ASR-33's punch off where the set has that option.
- **LOAD** reads such a tape: start the reader after typing LOAD. The glue stops it with DC3 after the end-of-file
  block. A block whose checksum does not come to zero ends in the message `TE` (tape error, the glue's code).
- **User functions** (UDF, and the Math Supplement's UDF(1)–UDF(4)) have no routines in this build; they end in the
  main program's `FA` error.
- **Strings** use the supplement's syntax: `A$(:N;J)` is J characters from the N-th. The interpreter checks no
  bounds: a malformed string expression can overwrite memory, as on the machines of 1977.

## Build and tests

```
sh micral-n/scelbal/build.sh
```

builds the pinned assembler (`tools/asm8008`), checks the sources against the transcription and every printed byte,
builds the image and compares it, byte for byte, with `build/` and `micral-n/images/`. `build/overlay.txt` lists
every byte a supplement, a correction or the glue changes; `build/scelbal.lst` is the listing of every part.
`build/scelbal-as-printed.bin` is the same build without the corrections: the program as the book printed it.

`tests/` holds teleprinter sessions whose expected output is the book's own printed runs and results (S 2-1, S 14-3,
S 14-21, S 14-22; Strings Supplement pp. 65–67) and two tests of the glue's SAVE and LOAD. `tests/run.py` runs them
on the Micral N harness `micral-run` of the calcsim emulator. On the as-printed image the book's sine run
(S 14-21) comes out digit for digit; on the corrected image it differs in the seventh decimal, which is what
PATCH NR. 1 changes (NOTES page 1: errors "in the order of 10 to the minus seventh power").

## Rights

The book, the supplements and the *SCELBAL UPDATE* issues carry Scelbi Computer Consulting's copyright notice,
quoted in full below. The present holder of Scelbi Computer Consulting's rights is not known; Nat Wadsworth died
in 1998. Mark G. Arnold, a
co-author, publishes SCELBAL on his own site with the notice quoted below. The program files of this folder
(`transcription/`, `src/core.asm`, `src/math*.asm`, `src/strings*.asm`, `src/fixes/`, and the SCELBAL parts of the
images) reproduce that copyrighted work for its history; they are **not** covered by the licences of the project's
parts (see `NOTICE`).

**Takedown.** A holder of rights in SCELBAL who objects to this publication can open an issue in this repository or
write to the repository owner; the program files will be withdrawn.

### The notices, verbatim

The book (*SCELBAL – A Higher Level Language for 8008/8080 Systems*, title page verso):

> © Copyright 1976
> SCELBI COMPUTER CONSULTING, INC.
> 1322 Rear - Boston Post Road
> Milford, CT. 06460
>
> \- ALL RIGHTS RESERVED -
>
> IMPORTANT NOTICE
>
> Other than using the information detailed herein on the purchaser's individual computer system, no part of this
> publication may be reproduced, transmitted, stored in a retrieval system, or otherwise duplicated in any form, or
> by any means, electronic, mechanical, photocopying, recording, or otherwise, without the prior express written
> consent of the copyright owner.
>
> The information in this publication has been carefully reviewed and is believed to be entirely reliable.
> However, no responsibility is assumed for inaccuracies or for the success or failure of various applications to
> which the information herein might be applied.

The *SCELBAL Mathematical Functions Supplement (8008/8080)* (title page verso):

> © COPYRIGHT 1977
> Scelbi Computer Consulting, Inc.
> 1322 Rear - Boston Post Road
> Milford, CT 06460
>
> \- ALL RIGHTS RESERVED -
>
> IMPORTANT NOTICE
>
> Other than using the information detailed herein on the purchaser's individual computer system, no part of this
> publication may be reproduced, transmitted, stored in a retrieval system, or otherwise duplicated in any form, or
> by any means, electronic, mechanical, photocopying, recording, or otherwise, without the prior express written
> consent of the copyright owner.
>
> The information in this publication has been carefully reviewed and is believed to be entirely reliable.
> However, no responsibility is assumed for inaccuracies or for the success or failure of various applications to
> which the information herein might be applied.

The *SCELBAL Strings Supplement (8008/8080)* (title page: "SCELBAL STRINGS SUPPLEMENT (8008/8080) / Author: Mark
Arnold"):

> © COPYRIGHT 1977
> Scelbi Computer Consulting, Inc.
> 1322 Rear - Boston Post Road
> Milford, CT 06460
>
> \- ALL RIGHTS RESERVED -
>
> IMPORTANT NOTICE
>
> Other than using the information detailed herein on the purchaser's individual computer system, no part of this
> publication may be reproduced, transmitted, stored in a retrieval system, or otherwise duplicated in any form, or
> by any means, electronic, mechanical, photocopying, recording, or otherwise, without the prior express written
> consent of the copyright owner.
>
> The information in this publication has been carefully reviewed and is believed to be entirely reliable.
> However, no responsibility is assumed for inaccuracies or for the success or failure of various applications to
> which the information herein might be applied.

The *SCELBAL UPDATE* issues are headed "© Copyright 1976" or "© Copyright 1977", SCELBI C.C., INC.

Mark G. Arnold's notice, from <https://scelbal.github.io/> ("MGA requests the following appear in any derivative
works"):

> SCELBAL, the only open-source, floating-point, high-level language ever implemented on the 8008, was published in
> book form:
> SCELBAL: A Higher-Level Language for 8008/8080 Systems
> by Mark G. Arnold (MGA) and Nat Wadsworth
> (c)1975-78 Scelbi Computer Consulting,Inc. All Rights Reserved
> MGA created this simulator (4/2012) and gives permission to use SCELBAL in it for educational, historical,
> non-commercial purposes, with the understanding no warranty is expressed or implied.
> As stated in the original, 'no responsibility is assumed for inaccuracies or for the success or failure of various
> applications to which the information herein may be applied.'
> This message must appear in any version of SCELBAL downloaded, distributed, posted or disseminated.

The permission in that notice is given for Arnold's own simulator; it is quoted here because it asks to appear with
any version of SCELBAL, not as a licence for this folder.

## Files

| Path | Contents |
|---|---|
| `transcription/core.tsv`, `math.tsv`, `strings.tsv` | the transcription: address, bytes, label, marker, mnemonic, operand, printed text, scan page, readings |
| `transcription/strings.tsv.ext` | names the Strings Supplement gives to unlabelled addresses of the main program |
| `transcription/math-comments.tsv` | the Math Supplement's constant comments, read from the scan by eye |
| `transcription/pagemap-*.tsv` | scan page → printed page (the scans are in lexical page order) |
| `src/core.asm`, `src/math.asm`, `src/math-patches.asm`, `src/strings.asm`, `src/strings-patches.asm` | the sources, generated from the transcription |
| `src/layout-printed.asm`, `src/layout-micral-n.asm` | the two memory layouts |
| `src/fixes/` | the published corrections, one file each (`CORRECTIONS.md`) |
| `src/glue-micral-n.asm` | the project's page-00 glue for the Micral N |
| `tools/gen_asm.py`, `tools/build.py` | the source generator and the build |
| `build/` | the image, the image as printed, the listing, the overlay log |
| `tests/` | the book's runs and the glue tests, with `run.py` |
| `CORRECTIONS.md`, `TRANSCRIPTION.md`, `NOTICE`, `PROVENANCE`, `LICENSE` | |
