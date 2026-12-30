#!/bin/sh
# test-fqck128.sh: the engine of the 128K tape 2027 RC1 (zx128z) is built without the quiet checks at the last ply (FQCK), and a build that asks for them stops.
# After build.sh. The profile's own line is taken from build.sh, so a switch turned on there is seen here.
cd "$(dirname "$0")/engine" || exit 2
line=$(grep '^profile zx128z.bin ' ../build.sh)
[ "$(printf '%s\n' "$line" | grep -c -- '-DFQCK=0 ')" = 1 ] || { echo "FQCK128: FAIL, build.sh does not say -DFQCK=0 for zx128z"; exit 1; }
keep=build/core.bin.keep; cp build/core.bin "$keep" || exit 2           # every build writes build/core.bin; the engine's own comes back at the end
trap 'mv "$keep" build/core.bin' EXIT
for v in 1 2; do
    log=$(cd src && sjasmplus --nologo --raw=/dev/null -DMACH=2 -DXV=5 -DFQCK=$v core.asm 2>&1)
    printf '%s\n' "$log" | grep -q 'FQCK stays off on the ZX Spectrum 128K' && ! printf '%s\n' "$log" | grep -q '^Errors: 0,' || { echo "FQCK128: FAIL, FQCK $v is not refused"; exit 1; }
done
echo "FQCK128: PASS, off in zx128z; 1 and 2 are refused"
