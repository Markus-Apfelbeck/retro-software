#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Markus Apfelbeck
#
# estimate.sh [NODES] - the engine's speed on an ESP32, estimated three times.
#
# XTENSA is the toolchain's prefix, QEMU Espressif's emulator, OPT the
# optimisation.  SETS=likely runs one set only, LIST=function adds the cycles of
# each of its instructions, MISS=cycles sets the price of a line from flash, FLUSH=cycles the
# time between two losses of the cache.  Results go to build/sim/; docs/SPEED.md tells what the three sets of
# costs stand for and where they come from.  With DEFS=-DSIMON_NET=0 the hand-set evaluation is
# counted, with COSTS=weights=0 the network with its weights in internal memory.
set -eu
cd "$(dirname "$0")/.."
nodes=${1:-3000}
XTENSA=${XTENSA:-xtensa-esp32-elf}
QEMU=${QEMU:-qemu-system-xtensa}
OPT=${OPT:--O2}
DEFS=${DEFS:-}
COSTS=${COSTS:-}
out=${OUT:-build/sim}
mkdir -p $out
# A row of the network's weights has a byte for each of its sums.
row=$(sed -n 's/^#define NET_H \([0-9]*\).*/\1/p' src/simon_net_weights.h)
${CC:-cc} -O2 -Wall -Wextra -o $out/lx6cost sim/lx6cost.c
${CC:-cc} -O2 $DEFS -DSIMON_PORT_FILE='"sim_port.h"' -Iinclude -Isim -DSIM_MAIN -DSIM_NODES="$nodes" src/*.c sim/workload.c -o $out/workload
$XTENSA-gcc $OPT -g -mlongcalls -std=gnu11 $DEFS -DSIMON_PORT_FILE='"sim_port.h"' -Iinclude -Isim -DSIM_MAIN -DSIM_NODES="$nodes" \
    src/*.c sim/workload.c -specs=sim.elf.specs -specs=sys.qemu.specs \
    -Wl,--defsym=entire_dram_seg=1 -o $out/workload.elf
$XTENSA-objdump -d $out/workload.elf > $out/workload.dis
$out/workload 2> $out/desktop.txt > $out/rows.bin

estimate() {    # name costs...
    name=$1; shift
    $QEMU -M esp32 -d exec,nochain -D /dev/stdout -nographic -monitor none -serial none \
        -semihosting -kernel $out/workload.elf 2> $out/chip.err |
        grep '^Trace' | $out/lx6cost $out/workload.dis $((nodes * 6)) rows=$out/rows.bin row=$row "$@" $COSTS > $out/$name.txt
    grep sum $out/chip.err > $out/chip.txt
    cmp -s $out/chip.txt $out/desktop.txt || { echo "the chip searched something else than the desktop"; exit 1; }
    echo "$name: $(grep 'per position' $out/$name.txt)"
}
# flush_every: cycles between two moments at which other tasks have used up the
# cache: never, at every slice of 2 ms, and as fast as 32 KB can be loaded at 960
# cycles a line, which is every 4 ms.
case ${SETS:-all} in all|favourable) estimate favourable   load=1 taken=2 miss=${MISS:-260} ;; esac
case ${SETS:-all} in all|likely) estimate likely       load=2 taken=3 miss=${MISS:-300} flush_every=${FLUSH:-480000} ${LIST:+list=$LIST} ;; esac
case ${SETS:-all} in all|unfavourable) estimate unfavourable load=2 taken=4 miss=${MISS:-960} flush_every=983000 hot_in_ram=0 ;; esac
