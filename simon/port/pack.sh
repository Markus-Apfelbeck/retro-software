#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Markus Apfelbeck
#
# pack.sh DIRECTORY - puts the ESP32 component together in a new directory.
#
# Arduino wants sources and headers side by side in src/, the repository keeps
# them apart; so the component is assembled and never edited.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
to=$1
if [ -e "$to" ]; then echo "$to exists already" >&2; exit 1; fi
version=$(sed -n 's/^#define SIMON_NAME *"[^0-9]*\([0-9.]*\).*/\1/p' "$root/src/simon_api.c")
case $version in *.*.*) ;; *) version=$version.0 ;; esac

mkdir -p "$to/src" "$to/examples"
cp "$root"/src/*.c "$root"/src/*.h "$root"/include/*.h "$root/port/component/simon_port_esp32.h" "$to/src/"
cp "$root/LICENSE" "$root/port/component/README.md" "$root/port/component/CMakeLists.txt" "$to/"
sed "s/@VERSION@/$version/" "$root/port/component/library.properties" > "$to/library.properties"
cp -R "$root/port/examples/." "$to/examples/"
# The bench, once it is there, brings the conformity test along.
if [ -d "$to/examples/board_bench" ]; then
  cp "$root"/tests/abi/abi_test.c "$root"/tests/abi/abi_port.h "$root"/tests/abi/rules.c \
     "$root"/tests/abi/rules.h "$to/examples/board_bench/"
fi
echo "$to: Simon $version"
