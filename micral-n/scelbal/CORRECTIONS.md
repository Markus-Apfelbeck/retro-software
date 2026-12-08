# Corrections

The transcription (`transcription/`) and the sources generated from it are the listings **as printed**. Every change
to them is a separate file in `src/fixes/`, applied by the build in name order; each file names its source, quotes
its reason and gives the printed bytes it replaces. `build/overlay.txt` lists every byte they change.
`build/scelbal-as-printed.bin` is the build without them.

S = the book; U*nn* = *SCELBAL UPDATE* issue *nn*; scan pages refer to the scans the transcription was made from.

## Applied

| File | Where | What | Source | Reason (from the source) |
|---|---|---|---|---|
| `C01-save-load-names.asm` | 01 272–01 303 | the names SAVE and LOAD in the command table | S, NOTES p. 1 (scan p. 5) | the listing shows these bytes as part of the arithmetic stack; without them the executive does not recognise SAVE and LOAD |
| `C02-patch1-fpop-extension.asm` | 20 341, 30 000 | PATCH NR. 1: SHACOP calls PATCH1, which also clears the FPOP extension byte | S, NOTES p. 1 | "residue left in the FPOP … extension byte" causes errors "in the order of 10 to the minus seventh power" |
| `C03-patch2-square-root.asm` | 32 163, 32 364 | PATCH NR. 2 – Revised: a second convergence test in the square root | S, NOTES p. 2 (scan p. 6); U01 p. 3 on the revision | needed with PATCH NR. 1; the first location printed for PATCH2 was in use |
| `C04-dvexit.asm` | 22 070 | DVEXIT: LLI 143, LEI 123, LBI 004 | S, NOTES p. 2 | "incorrect results … when a number with a negative exponent is divided into the value zero" |
| `C05-patch3-array-flag.asm` | 11 307, 12 354 | PATCH3: reset the ARRAY/VARIABLES flag after an error message | U03 p. 3 (scan p. 11) | the flag (page 27 location 201) stays set after an error, and the next run reports a false error |
| `C06-scr-and-buffer-pointer.asm` | 11 030, 26 364 | two initial values: 000 for 001, 033 for 000 | U04 p. 3 (scan p. 14), a reader's letter ("OOPS!") | SCR loses the first variable location; INSERT takes 000 as the buffer's high address before the first SCR |
| `C07-empty-symbol-table.asm` | 05 065, 10 132, 31 322 | two patches that test for an empty variables symbol table | U06 p. 3 (scan p. 20), a reader's letter with object code | with a FOR-NEXT variable first, the program "skips the first storage cell" |
| `S01-hjlfix.asm` | Strings 50 327, 54 301 (printed) | HJLFIX: the string comparison | U05 p. 3 (scan p. 17), "STRINGS PATCH" | "an anomaly in the string comparison routines" |

Placement: PATCH1, PATCH2 and PATCH3 are where the sources print them, in bytes the listing leaves unused. U06
prints its patches on page 75 "(or suitable loc)"; page 75 holds the Strings Supplement in this build, so they are at
31 322–31 357, unused bytes of the listing. HJLFIX moves with the Strings Supplement.

The object code of C05 reads `056 027` (LHI 027) at 11 311 on the scan; one recognition of the page read `066`.

## Published, not applied

These are modifications and extensions the *UPDATE* issues printed for readers who want them, not corrections of
errors. The build is SCELBAL with its two supplements; none of these is in it.

- U02: S and E (save and execute) commands, with U05's corrections to them; notes from a reader on output details,
  among them a dash after READY.
- U03: an improvement to FOR/NEXT.
- U04: a reader's sort program and an 8080 pointer exchange.
- U05: unlimited variables; a patch that suppresses the decimal point and zero after whole numbers.
- U06: a Baudot output routine and a digits function from a reader; a trace facility.

A correction to one of the book's example programs is also printed in U02: line 130 of the ASCII table program
(S 14-24) should read `130 Q3=INT(N - 64*Q1 - 8*Q2)`.

## Discrepancies in the book

Found while transcribing; the build follows the listing, which the byte check confirms.

- **The Appendix labels list** gives five addresses that are not instruction starts in the listing: FOR1 17 246
  (the listing has 17 252), FOR3 17 304, FOR4 17 317, LET4 15 222 (the listing has 15 122) and EXECSP 31 330.
- **Two names for one address** in the listing: CTRUE and FPONE, INSER3 and INCLIN, MINEXP and FPD10.
- **One label, two spellings**: FSUB is defined, FPSUB referenced; CLRNEX and CLRNX. The transcription keeps one
  name per address.
- **26 360 or 26 364.** U04 p. 3 corrects the end-of-buffer pointer's page byte at 26 364 (the byte INSERT reads,
  S 12-30; END of USER PGM BFR, S 12-66). A note bound into the scans after the NOTES pages (scan p. 7; modern
  typeface, not a Scelbi page) sets 26 360 instead. The build follows U04.
