# How the transcription was made

## The pages

- **The book**, chapter 12, "SCELBAL Assembled for Operation on an 8008 System": the object listing, pages 12-1 to
  12-81 (address, octal bytes, label, mnemonic and operand, comment). Appendix I, the labels reference list, served
  as a check on the labels.
- **The Mathematical Functions Supplement**, the "assembled listings" (pp. 16–25), 8008 and 8080 side by side; only
  the 8008 column is used.
- **The Strings Supplement**, the "assembled listings" (pp. 45–65), 8008 and 8080 side by side; only the 8008 column
  is used.

The scans available are in lexical page order (1-1, 1-10, 1-11, …); `transcription/pagemap-*.tsv` gives each scan
page its printed page, and every row of the transcription its scan page.

## Three readings, then a vote

Each listing page was read three times, independently:

- **A**: a recognition of the whole page (layout-aware OCR of the scan);
- **B**: the text layer of the scan as distributed;
- **C**: a second OCR engine at 300 dpi on the page, and on the 8008 column alone where two columns are printed.

The readings were split into rows (address, bytes, label, mnemonic, operand) and lined up by address. A row's bytes
are those most readings agree on, under two checks that come from the listing itself:

- **contiguity**: each row starts where the previous one ends, unless the listing prints a gap;
- **encoding**: the printed mnemonic must encode to the printed first byte, and its operand to the following
  bytes (an 8008 disassembler in old Intel mnemonics, MCS-8).

Where the readings disagree, the row's mnemonic decides between them; where none is usable, the scan was read by
eye and the row says so (`override: scan …`). The `source` column of each row names the readings that agree:

| Listing | Rows | All usable readings agree | Settled by the encoding check or one reading | Read by eye |
|---|---|---|---|---|
| Book, ch. 12 | 4,079 | 4,065 (A and B) | 12 | 2 |
| Math Supplement | 500 | 111 (ABC), 205 (two of three) | 177 | 7 |
| Strings Supplement | 1,067 | 661 (ABC), 327 (two of three) | 75 | 4 |

**Labels** come from the definitions and the references in the listing; for the book, the Appendix labels list
outvotes a single reading. Where the listing spells a label two ways (a definition FSUB, references FPSUB; CLRNEX and
CLRNX), one name per address is kept, the one most lines use.

## The check that settles it

The sources are generated from the transcription and assembled with the pages as printed. Every byte the listing
prints is compared with the assembled byte:

- book: 6,733 bytes, none differs;
- Math Supplement: 942 bytes, none differs;
- Strings Supplement: 1,828 bytes, none differs.

So the mnemonics, the operands, the labels and the bytes of the transcription agree with each other on every row:
a misread byte would have to be misread in its mnemonic too, in the same way, to pass.

The book's own printed runs are a second check: on the image built as printed, the sine program of S 14-21 prints
the book's three values digit for digit, and the other printed runs in `tests/` come out as printed.

## What the listings mark

- `**`: a page byte that changes if the program is moved (the book's mark);
- `$$`: the same, in the Strings Supplement, for its work page;
- `@@`: an instruction of the optional DIM capability;
- `tt` (the book's double cross, ††): a value the user supplies, such as the address of an I/O routine.
  Bytes printed blank or as `XXX` are not assembled; user addresses become symbols (`USROUT`, `USRIN`, `SAVE`,
  `LOAD`, `UDEFX`, `UDF1`–`UDF4`).

## Format of the transcription files

Tab-separated, one row per printed instruction or data byte:

| Column | Contents |
|---|---|
| `addr` | the printed address, page and location in octal (`22 070`) |
| `bytes` | the printed bytes in octal; `XXX` for a byte printed blank |
| `label` | the label(s) defined there, comma-separated |
| `marker` | `**`, `$$`, `@@`, `tt` as printed |
| `mnemonic`, `operand` | the instruction, or `DATA`; a user address as `@NAME` |
| `printed_text` | the text of the printed line as read (data comments come from here) |
| `pdf_page` | the scan page |
| `source` | the readings the row rests on, or the note of a reading by eye |
