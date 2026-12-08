# Poly-88 cassettes: how they are read, restored and written

How the project reads recordings of PolyMorphic Poly-88 cassettes, how CHESS51 and the other programs of the
contributed and archived tapes were recovered from them, and how the tapes in this repository are written. The
reader itself belongs to the project's emulator and tape service and is not part of this repository; the writer
is (`shared/poly88-tape`, `tools/p88tape`).

## The two recording methods

PolyMorphic's cassette interface records in two methods (*Byte/Biphase Cassette Interface*, 1977):

- **Polyphase**, 2400 bit/s, "phase encoded (P.E.), or Biphase, or Manchester", one clock cycle per bit: "a one
  bit is a cycle in phase with the clock, a zero is a cycle 180 degrees out of phase".
- **Byte Standard**, the Kansas City standard, 300 bit/s: "a logical one is defined as eight cycles of 2400 Hz and
  a logical zero as four cycles of 1200 Hz", in asynchronous characters (a start bit, eight data bits least
  significant first, two or more stop bits).

Both carry **POLYFORMAT** records (*POLY-88 System Volume II*, 1976, Appendix D): sync characters E6H, SOH, an
8-byte name, a 2-byte record number, a length (0 meaning 256), a load address, a type, the header's checksum, then
the data and the data's checksum. Each checksum is the byte that brings the sum to 0 modulo 256. The types used
here: 0 absolute binary, 1 comment (the Monitor's loader echoes it), 2 end, 3 auto-execute ("the address in the
ADDR field is jumped to"), 4 text (an assembler source, as ASM G03 writes it). The Monitor loads the records whose
name is the one typed after `P` (Polyphase) or `B` (Byte Standard): `PCH8080` loads the file `CH8080`.

## Reading a recording

The interface reads both methods with one circuit: a retriggerable one-shot fired at every zero crossing, "nominal
312 µs". At 2400 Hz the crossings are 208 µs apart, at 1200 Hz 416 µs; the one-shot tells them apart, and for
Polyphase the same 312 µs is three quarters of a bit period. The reader does the same in software:

1. The recording becomes a list of intervals between zero crossings, and each interval is short or long against the
   312 µs line. The manual has the real one-shot trimmed by hand per recorder; the reader takes a band of 20 µs
   around the line as its own assumption.
2. **Polyphase:** two short half-cycles keep the bit, a long one flips it. The stream's phase is unknown until the
   first framed character; characters are found by hunting for E6H, as the 8251 USART does in sync mode, least
   significant bit first. **Byte Standard:** asynchronous characters from runs of 2400 and 1200 Hz; where a tone
   has faded the reader takes the bit cells it can still see.
3. A record is found by its sync run, SOH and a 15-byte header that sums to zero; its data follow by the length
   byte, and the data's checksum closes it. **A record is accepted only when both checksums hold**: nothing else
   confirms a restored Poly-88 tape. A record whose check fails is reported with what the signal shows (the
   header's sum failing, the signal breaking inside the data, or every byte read but the sum not holding) and kept
   as found.
4. A file is the records of one name: its load address and memory segments from the absolute records, its entry
   from the auto-execute record.

## What the tapes taught

- The manual says a record is preceded by 16 sync characters. Real tapes carry 63 to 576. The reader needs 8, and
  accepts as few as 3 where the header's sum holds and the name is text. PolyMorphic's own dump program writes 64,
  and 63 were read: the first sync character's cells come before the stream's phase is known, which is how the rule
  for counting it whole was found.
- Leaders hold damaged sync characters, pauses of silence inside a sync run, and 2400 Hz tones that fade to
  nothing; each became a test case. Noise too short to be a bit is not taken into a leader, and a bad record ends
  where the next record begins.
- A stereo recording of a mono tape gives two readings: records that fail in one channel often hold in the other,
  so each record is taken from the channel where both its sums hold.
- On the first eight sides of an archive measured this way, 303 of 322 records were read with both sums good; one
  side was Byte Standard, the others Polyphase.

## Restoring what does not read at once

For the records that fail on a first reading, the restoration tries, in order and each step logged:

- filters against hum and the treble loss of old tape, and a correction of wow and flutter, before the intervals
  are measured again;
- the other channel and other recordings of the same tape, combined record by record at the signal level;
- for a record still failing, a search over the few bits the signal leaves in doubt, accepted only when both
  checksums then hold and the bytes fit what the file around them shows.

Nothing is invented: a byte that no reading supports stays missing, and every repair is marked in the findings of
its tape. CHESS51 needed none of this: all 31 records of its side read with both checksums holding.

## Writing a tape

The writer lays a record anew in its method: square half-cycles of exactly 208 µs (2400 Hz) or 416 µs (1200 Hz),
the sync run, SOH, the bytes. In this repository:

- **`.cas`** is the records' bytes one after another, sync characters included: the form of the Poly-88 tape
  images published on deramp.com, which emulators and the project's library read. `tools/p88tape/mktape.py` writes
  the chess tapes (64 sync characters a record; an end or auto-execute record with one data byte 00H, as on the
  tapes); `../poly-88-sings-christmas-carols/src/tape.ts` writes the music and speech tapes (32 sync characters).
- **`.wav`** is the same records in Polyphase as a 44.1 kHz, 16-bit mono square wave, 64 sync characters a record
  and one second of silence before, between and after the records (`shared/poly88-tape`, and
  `shared/poly88-tape/cas2wav.ts` for any `.cas`). Played from a recorder into the cassette interface, it loads
  like a cassette. Every WAV in `../images/` was read back with the reader above, every record with both checksums
  holding.
- Program tapes hold a comment or the program's absolute records, then an auto-execute record, so the Monitor
  starts the program when the last record is in.

## Sources

- PolyMorphic Systems, *Byte/Biphase Cassette Interface* (1977), pp. 6, 16, 18-20, 26-28, 34.
- PolyMorphic Systems, *POLY-88 Microcomputer System Volume II* (1976), Appendix D, pp. 82-85.
- BYTE, February 1976: the audio cassette standards symposium (the Kansas City standard), as the interface manual
  quotes it.

*This document is licensed CC BY 4.0.*
