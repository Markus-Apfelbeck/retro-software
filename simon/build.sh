#!/bin/sh
# Builds Simon for the desktop and tests it: the opening book, the move counts, the interface, the referee.
# Needs make and a C and C++ compiler with the 32-bit C library (gcc-multilib).
set -eu
cd "$(dirname "$0")"
make -s test
make -s -C tests/abi
make -s -C tools
make -s -C tools check
cc -std=c11 -O2 -Wall -Wextra -Iinclude -Iport/examples/board_loop -o build/board_loop \
  port/examples/board_loop/desktop.c port/examples/board_loop/game_task.c src/*.c
build/board_loop
echo "simon: built and tested"
