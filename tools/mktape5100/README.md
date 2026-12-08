# mktape5100: BASIC source files onto an IBM 5100 data cartridge

```
python3 tools/mktape5100/mktape5100.py OUT.tape [--records OUT.txt] PROGRAM.BAS:ID[:KB] ...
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
