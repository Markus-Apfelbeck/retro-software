#!/usr/bin/env python3
"""dnix2gas: the 68000 routines in the D-NIX assembler's syntax, rewritten for GNU as.

The two assemblers read the same Motorola operands and the same MIT-style mnemonics (movl,
moveml, dbra); they differ in one spelling: D-NIX writes a register list as #<d2,d3,a2>, GNU as
as d2/d3/a2. This rewrite lets a host with GNU as (binutils for m68k, run with
--register-prefix-optional -m68000) assemble the 68000 set, which is how CI checks that every
routine still assembles; the D-NIX files stay the ones the DIAB DS90 builds from.

  python3 m68k/gen/dnix2gas.py IN.s > OUT.s

Our own code, MIT licence.
"""
import re
import sys


def rewrite(text):
    return re.sub(r"#<([ad][0-7](?:,[ad][0-7])*)>", lambda m: m.group(1).replace(",", "/"), text)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    sys.stdout.write(rewrite(open(sys.argv[1]).read()))
