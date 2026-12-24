#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Markus Apfelbeck
#
# pack.sh DIRECTORY - puts the ESP32 component together in a new directory.
#
# Arduino wants sources and headers side by side in src/, the repository keeps
# them apart; so the component is assembled and never edited.
#
# DEFS="-DNAME=value ..." builds the component with these switches, and the check
# sums of the bench with them.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
to=$1
if [ -e "$to" ]; then echo "$to exists already" >&2; exit 1; fi
version=$(sed -n 's/^#define SIMON_NAME *"[^0-9]*\([0-9.]*\).*/\1/p' "$root/src/simon_api.c")
case $version in *.*.*) ;; *) version=$version.0 ;; esac

mkdir -p "$to/src" "$to/examples"
cp "$root"/src/*.c "$root"/src/*.h "$root"/include/*.h "$root"/port/component/*.h "$to/src/"
cp "$root/LICENSE" "$root/port/component/README.md" "$root/port/component/CMakeLists.txt" "$to/"
sed "s/@VERSION@/$version/" "$root/port/component/library.properties" > "$to/library.properties"
cp -R "$root/port/examples/." "$to/examples/"
# The opening book as an array; the linker leaves it out if nothing refers to it.
make -s -C "$root/book"
cp "$root"/build/simon_book_data.[ch] "$to/src/"
# The bench brings the conformity test and the workload along.
cp "$root"/tests/abi/abi_test.c "$root"/tests/abi/abi_port.h "$root"/tests/abi/rules.c \
   "$root"/tests/abi/rules.h "$root"/tests/abi/port/esp32.c "$root"/tests/abi/port/xtensa_stack.h \
   "$root"/sim/workload.c "$root"/sim/workload.h "$to/examples/board_bench/"
# The check sums of the bench belong to this engine: a desktop build supplies them.
# The name ends in .h because Arduino copies no other files of a sketch.
work=$(mktemp -d)
${CC:-cc} -O2 ${DEFS:-} -I"$root/include" -I"$root/sim" -DSIM_MAIN -DSIM_NODES=20000u \
    "$root"/src/*.c "$root/sim/workload.c" -o "$work/workload"
"$work/workload" 2>&1 | sed -n 's/.* sum \([0-9a-f]*\)$/    0x\1u,/p' > "$to/examples/board_bench/expected.h"
rm "$work/workload"
rmdir "$work"
if [ -n "${DEFS:-}" ]; then
    echo "target_compile_options(\${COMPONENT_LIB} PUBLIC $DEFS)" >> "$to/CMakeLists.txt"
fi
echo "$to: Simon $version"
