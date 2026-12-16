# cbmtap

A Commodore PRG as a tape image in VICE's TAP format, version 1, written as the machine's own KERNAL SAVEs it: the
leader, the header and the program, each twice, with the pulse lengths and pauses of the PET's or the VC 20's SAVE.

    python3 tools/cbmtap/cbmtap.py pet|vc20 NAME FILE.prg OUT.tap

The pulse lengths were measured on the project's emulators running Commodore's KERNALs as black boxes; the source's
docstring gives the format and the figures. The same PRG always gives the same bytes: no date or path enters the
image. The project's own work, MIT. Used by `pet/` and `vc20/`.
