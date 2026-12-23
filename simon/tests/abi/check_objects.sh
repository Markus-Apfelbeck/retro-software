#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Markus Apfelbeck
#
# check_objects.sh NM SIZE object... - what do the engine's objects ask for?
#
# A call to malloc, printf, a file or a floating point routine appears as an
# undefined symbol.  The list below is all an engine may leave undefined: the
# four memory functions a compiler calls by itself, and the integer helpers of
# libgcc.  Everything else is an error, including __adddf3 and its kin, which
# is how arithmetic in `double` shows on the ESP32.
#
# Usage on the chip's objects:
#   check_objects.sh xtensa-esp32-elf-nm xtensa-esp32-elf-size build/*.o
set -eu
nm=$1; size=$2; shift 2
allowed='^(memcpy|memset|memmove|memcmp|__(u?div|u?mod|mul|ashl|ashr|lshr|clz|ctz|popcount|bswap)[sd]i[234]|_GLOBAL_OFFSET_TABLE_)$'
defined=$("$nm" -g --defined-only "$@" | awk 'NF == 3 { print $3 }' | sort -u)
missing=$("$nm" -u "$@" | awk '$1 == "U" { print $2 }' | sort -u)
bad=0
for symbol in $missing; do
    echo "$defined" | grep -qxF -- "$symbol" && continue
    echo "$symbol" | grep -qE "$allowed" && { echo "  uses $symbol"; continue; }
    echo "  FORBIDDEN: $symbol"
    bad=1
done
# Constant tables in .rodata lie in flash and count as code; .data and .bss are
# memory beside the arena and should be next to nothing.
"$size" -A "$@" | awk '
    $1 ~ /^\.(text|literal|iram)/ { code += $2 }
    $1 ~ /^\.rodata/              { constant += $2 }
    $1 ~ /^\.(data|bss|dram)/     { ram += $2; if ($2) print "  " $1, $2 }
    END { printf "  code %d, constants %d, memory beside the arena %d bytes\n", code, constant, ram
          if (code + constant > 262144) { print "  FORBIDDEN: more than 256 KB"; bad = 1 }
          if (ram > 64) { print "  FORBIDDEN: more than 64 bytes outside the arena"; bad = 1 }
          exit bad }' || bad=1
exit $bad
