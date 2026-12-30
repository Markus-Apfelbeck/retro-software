#!/bin/sh
# Builds BUSTIME.PRG and its floppy image from the sources and compares both with the published ones. Needs Python 3, and
# gcc and binutils for m68k-linux-gnu. The published files are Debian 13's GCC 14.2.0-19 and binutils 2.44. Another
# compiler writes other code: the build then says so and compares nothing. FALCON_REQUIRE_SAME=1 (as in CI) makes that an error.
set -eu
cd "$(dirname "$0")"
tools=../../willi/tools
shift=74560                             # where the second link stands, for elf2prg's check of the relocations
out=$(mktemp -d)
trap 'rm -r "$out"' EXIT
CC=${CC:-m68k-linux-gnu-gcc}
flags="-m68030 -msoft-float -O2 -Wall -Wextra -Werror -std=gnu99 -ffreestanding -fno-builtin -fno-tree-loop-distribute-patterns
 -fno-pic -fno-pie -fomit-frame-pointer -fno-strict-aliasing --param=min-pagesize=0"
$CC $flags -c bustime.c -o "$out/bustime.o"
$CC -m68030 -Wa,--register-prefix-optional -c start.s -o "$out/start.o"
for base in 0 $shift; do
  $CC -m68030 -nostdlib -static -no-pie -T link.ld -Wl,--emit-relocs,-N,--build-id=none,--no-warn-rwx-segments,--defsym=LINK_BASE=$base \
    -o "$out/$base.elf" "$out/start.o" "$out/bustime.o"
done
python3 -I -B $tools/elf2prg.py "$out/0.elf" "$out/BUSTIME.PRG" --check "$out/$shift.elf" $shift
python3 -I -c 'import sys; t = open(sys.argv[1], "rb").read(); open(sys.argv[2], "wb").write(t.replace(b"\n", b"\r\n"))' README.TXT "$out/README.TXT"
python3 -I -B $tools/mkst.py "$out/bustime.st" BUSTIME "BUSTIME.PRG=$out/BUSTIME.PRG" "README.TXT=$out/README.TXT"
# The system tells two floppies apart by the serial number in bytes 8 to 10 of the boot sector, and mkst.py gives every disk the
# same one. BUSTIME writes to its disk, so it has a number of its own: the first bytes of the program's SHA-256.
python3 -I - "$out/bustime.st" "$out/BUSTIME.PRG" <<'EOF'
import hashlib, struct, sys
with open(sys.argv[1], "r+b") as disk, open(sys.argv[2], "rb") as program:
    disk.seek(8)
    disk.write(hashlib.sha256(program.read()).digest()[:3])
    disk.seek(0)
    if sum(struct.unpack(">256H", disk.read(512))) & 0xFFFF == 0x1234:
        raise SystemExit("the boot sector would be started")
EOF
gcc=$($CC --version | head -1)
as=$(m68k-linux-gnu-as --version | head -1)
if [ "${1:-}" = --publish ]; then
  cp "$out/BUSTIME.PRG" "$out/bustime.st" images/
  (cd images && sha256sum BUSTIME.PRG bustime.st > SHA256SUMS)
fi
(cd images && sha256sum -c SHA256SUMS)
case $gcc in *'(Debian 14.2.0-19) 14.2.0') same=1 ;; *) same= ;; esac
if [ -n "$same" ] && [ "$as" = 'GNU assembler (GNU Binutils for Debian) 2.44' ]; then
  cmp "$out/BUSTIME.PRG" images/BUSTIME.PRG
  cmp "$out/bustime.st" images/bustime.st
  echo "bustime: the program and the floppy are the published ones, byte for byte"
else
  echo "bustime: built with $gcc, $as; the published files are GCC 14.2.0-19 and binutils 2.44 of Debian 13: not compared" >&2
  [ -z "${FALCON_REQUIRE_SAME:-}" ] || exit 1
fi
