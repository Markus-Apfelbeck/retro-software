#!/bin/sh
# Cross-check: the Rust z80asm and the project's first, TypeScript z80asm give the same
# bytes and the same symbol table for every file in corpus/ (base-language files only; *.ext.asm
# use the extensions and are checked against expected.sha256 alone).
#   Z80ASM_RS  the Rust binary (default: cargo run)
#   Z80ASM_TS  the TS cli.ts (optional; without it only expected.sha256 is checked)
#   UPDATE=1   rewrite expected.sha256 from the Rust output
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=$(mktemp -d "${TMPDIR:-/tmp}/z80x.XXXXXX")
trap 'rm -rf -- "$out"' EXIT
rs=${Z80ASM_RS:-}
fail=0
: > "$out/sums"
for f in $(cd "$here/corpus" && ls *.asm | sort); do
  b=${f%.asm}
  "$rs" "$here/corpus/$f" -o "$out/$b.rs.bin" -s "$out/$b.rs.sym" > /dev/null
  (cd "$out" && sha256sum "$b.rs.bin" "$b.rs.sym") >> "$out/sums"
  case "$f" in *.ext.asm) continue ;; esac
  if [ -n "${Z80ASM_TS:-}" ]; then
    node "$Z80ASM_TS" "$here/corpus/$f" -o "$out/$b.ts.bin" -s "$out/$b.ts.sym" > /dev/null
    if cmp -s "$out/$b.rs.bin" "$out/$b.ts.bin" && cmp -s "$out/$b.rs.sym" "$out/$b.ts.sym"; then
      echo "same: $f"
    else
      echo "DIFFERENT: $f"; fail=1
    fi
  fi
done
if [ "${UPDATE:-0}" = 1 ]; then
  cp "$out/sums" "$here/expected.sha256"; echo "expected.sha256 updated"
elif ! diff -u "$here/expected.sha256" "$out/sums"; then
  echo "DIFFERENT from expected.sha256"; fail=1
else
  echo "expected.sha256: same"
fi
exit $fail
