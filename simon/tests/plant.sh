# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Markus Apfelbeck
#
# plant.sh - the test tested: does it notice an error?  Read by the faults.sh of
# each test, which sets
#   source   the file into which errors are planted, one at a time, in a copy
#   build    a directory for the copies
#   with     test and other sources to compile it with
#   run      arguments of the test
# The test must fail with every one of them, or it does not test what it seems to.
set -eu
n=0
mkdir -p "$build"

plant() {      # what, sed expression
    n=$((n + 1))
    sed "$2" "$source" > "$build/$n.c"
    if cmp -s "$source" "$build/$n.c"; then echo "fault $n ($1): nothing to change"; exit 1; fi
    # shellcheck disable=SC2086
    ${CC:-cc} -std=c11 -O1 -w -Iinclude -Isrc -o "$build/$n" "$build/$n.c" $with
    if timeout 60 "$build/$n" $run > "$build/$n.log" 2>&1; then
        echo "fault $n ($1) goes unnoticed"; exit 1
    fi
    echo "fault $n, $1: $(grep -m 1 -a . "$build/$n.log" | cut -c 1-150)"
}
