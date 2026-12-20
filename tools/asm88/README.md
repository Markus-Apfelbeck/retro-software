# asm88: a host assembler for the Poly-88 assembler's source dialect

`asm88.py` assembles 8080 source in the dialect of PolyMorphic's assembler (the ASM G03 tape; *PolyMorphic
Assembler System V4*): a label in column one (first 8 characters significant), fields separated by tabs or spaces,
`;` comment lines, decimal numbers by default with `H` and `D` suffixes, `'c'` and `'cc'` constants, `+` and `-`
expressions, `$`, and the pseudo-ops ORG END ENDS LON LOFF EQU DS DB DW.

    python3 tools/asm88/asm88.py SOURCE ORIGIN-HEX OUT.bin [--sym OUT.sym] [--lst OUT.lst] [--ds-fill HEX]

The binary covers ORIGIN to the highest byte assembled. Its output equals ASM G03's, byte for byte, on CHESS51 and
on MicroChess for the Poly-88 (both assembled by ASM G03 on the emulated Poly-88 and compared); unlike ASM G03 it
has no symbol-table limit, which CalcSim Chess Poly-88 (531 symbols) needs.

Python 3, standard library only. MIT (the repository's `LICENSE`), the project's own work of December 2026.
