# ZX0 (third party)

The compressor and the Z80 decoder of the Interface 2 cartridge (`../../src/cart.asm`, `../../build.sh`).

- **Source:** https://github.com/einar-saukas/ZX0, commit `ecde3a2ae05061fe06469ed46df81a33b7de7d86` (17 Dec 2021),
  fetched on 19 Dec 2026.
- **Licence:** BSD 3-Clause, Copyright (c) 2021 Einar Saukas (`LICENSE`, unchanged), compatible with this program's MIT
  licence.
- **Files, unchanged:** `src/zx0.c`, `src/optimize.c`, `src/compress.c`, `src/memory.c`, `src/zx0.h` (the optimal
  compressor; `build.sh` builds it with the C compiler) and `dzx0_standard.asm` (the "standard" decoder, 68 bytes, by
  Einar Saukas and Urusergi).
- **Why the standard decoder:** it runs from ROM. The faster decoders in the same repository ("turbo", "mega") keep
  their state in their own code, which a cartridge's ROM cannot hold. The standard decoder unpacks the 22,272-byte
  image in 0.60 s on the 48K.
