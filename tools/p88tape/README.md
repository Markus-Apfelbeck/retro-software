# p88tape: Poly-88 tape images

- `p88cas.py`: POLYFORMAT records (*POLY-88 System Volume II*, Appendix D) to and from a `.cas` image: per record
  the sync characters (E6H), SOH, the header with its checksum, the data with its checksum. An end or auto-execute
  record is written with one data byte 00H, as such records are on PolyMorphic's tapes.
- `mktape.py`: tape images from programs and sources:

      python3 tools/p88tape/mktape.py bin NAME PROG.bin LOAD ENTRY OUT.cas   machine code at LOAD, auto-execute ENTRY
      python3 tools/p88tape/mktape.py text NAME SOURCE.ASM OUT.cas            an assembler source for ASM G03
      python3 tools/p88tape/mktape.py cat OUT.cas IN1.cas IN2.cas ...         several files on one tape

A `.cas` becomes a Polyphase WAV with `shared/poly88-tape/cas2wav.ts`. How the formats were read from the manuals
and real tapes: `poly88/docs/poly88-cassettes.md`.

Python 3, standard library only. MIT (the repository's `LICENSE`), the project's own work of 2026.
