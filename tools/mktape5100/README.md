# mktape5100: BASIC source files onto an IBM 5100 data cartridge

```
python3 tools/mktape5100/mktape5100.py OUT.tape [--records OUT.txt] PROGRAM.BAS:ID[:KB] ... [IMAGE.bin:DUMP[:KB]] ... [FILE.rec:RECORDS] ...
```

Each program becomes a BASIC source file (type 3), numbered from 1, in a file of KB kilobytes (by default the
smallest that holds it). The records are those the 5100 writes with `MARK k,1,n` and `SAVE n,SOURCE,'ID'`:

- the header, carrying the ID and the line range;
- the lines in the 5100's own listing form and character codes, one stream over 512-byte records;
- the last record once more as the end-of-data record;
- MARK's records for the rest of the file;
- after the last file, the end-of-marked-tape header.

They were compared with a cartridge the 5100 emulator wrote with IBM's ROS: identical, record for record. The
details are in the program's docstring.

Two more kinds of file:

- `IMAGE.bin:DUMP`: a machine-code image as a storage dump file (type X'48'), as IBM's service program DCP1 writes
  one with C CMD 9 and loads it with C CMD 8.
- `FILE.rec:RECORDS`: a file the 5100 wrote itself, copied record for record from a listing with one line a record,
  `KIND SEQ DATAKIND CRC HEX`. An APL workspace saved with `)SAVE` is such a file: its bytes are the APL
  interpreter's own storage image. The CRC is copied as written (APL's `)MARK` leaves the records it marks with the
  CRC X'0000').
