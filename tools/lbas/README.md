# lbas: labelled BASIC to numbered BASIC

5100 BASIC wants a line number on every statement and one statement a line. `lbas.py` lets the source use labels:

- `#SECTION 5000 5`: the following statements are numbered from 5000 in steps of 5;
- `LABEL: statement` defines a label, and `@LABEL` refers to it (as a four-digit line number);
- `;;` starts a comment that is not carried over;
- `%TEST` / `%PLAY` lines belong only to the test or the play build (`--build test`).

It checks that the sections do not overlap, that every label resolves and that no line is longer than 62
characters (the 5100's input line holds 64).

```
python3 tools/lbas/lbas.py [--build test] SOURCE.LBAS OUT.BAS
```
