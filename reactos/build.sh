#!/bin/sh
# Builds both ReactOS drivers and their programs from the sources here and compares them with the published files.
#   sh reactos/build.sh           build and compare
#   sh reactos/build.sh publish   build and replace the published files, their sums and the CD image
# Needs mingw-w64 for i686 (gcc with the win32 thread model, binutils), a C compiler for the host's check and Python 3 for
# the CD image. The published files are Debian 13's: gcc-mingw-w64-i686-win32 14.2.0-19+27+b1,
# binutils-mingw-w64-i686 2.44-3+12+b1, mingw-w64-i686-dev 12.0.0-5. Another compiler writes other code: the build then says so and
# compares nothing. REACTOS_REQUIRE_SAME=1 makes that an error.
set -eu
cd "$(dirname "$0")"
out=$(mktemp -d)
trap 'rm -r "$out"' EXIT
cc=i686-w64-mingw32-gcc-win32
ddk=${DDK:-/usr/share/mingw-w64/include/ddk}
flags="-march=pentium -mtune=pentiumpro -O2 -Wall -Wextra -Werror -std=gnu99 -ffile-prefix-map=$PWD=."
link="-s -Wl,--no-insert-timestamp"
driver="$link -shared -nostdlib -Wl,--subsystem,native:5.0,--major-os-version,5,--entry,_DriverEntry@8,--image-base,0x10000,--dynamicbase"

echo "reactos: Mesa 2.6"
m=millennium-opengl
mkdir "$out/mesa"
for f in $m/mesa/*.c; do
  $cc -march=pentium -mtune=pentiumpro -O2 -fno-strict-aliasing -std=gnu89 -w -DFAST_MATH -DTHREADS -include $m/compat/names.h \
    -I$m/compat -I$m/mesa -c "$f" -o "$out/mesa/$(basename "$f" .c).o"
done
i686-w64-mingw32-ar rcsD "$out/libmesa.a" "$out"/mesa/*.o

echo "reactos: the Millennium's OpenGL driver"
s=$m/src
$cc $flags -isystem "$ddk" $driver -o "$out/mgadraw.sys" $s/mgadraw.c -lntoskrnl -lhal -lgcc
$cc $flags -DFAST_MATH -DTHREADS -include $m/compat/names.h -I$m/compat -I$s -isystem $m/mesa -shared -static-libgcc $link \
  -Wl,--image-base,0x66000000 -Wl,--enable-stdcall-fixup -o "$out/mgagl.dll" $s/mgagl.c $s/cut.c $s/mgagl.def "$out/libmesa.a" -lopengl32 -lgdi32 -luser32
$cc $flags $link -static-libgcc -o "$out/mgainst.exe" $s/mgainst.c -ladvapi32
$cc $flags $link -static-libgcc -o "$out/gears.exe" $s/gears.c -lopengl32 -lgdi32 -luser32
$cc $flags $link -static-libgcc -o "$out/gltest.exe" $s/gltest.c -lopengl32 -lgdi32 -luser32
cc -O2 -I$m/compat/host -o "$out/edges" $s/edges.c $s/cut.c -lm
"$out/edges"

echo "reactos: the CS4232's sound driver"
s=cs4232/src
i686-w64-mingw32-dlltool -k -d $s/portcls.def -l "$out/libportcls.a"
$cc $flags -Wno-missing-braces -fno-aggressive-loop-optimizations -isystem "$ddk" $driver -o "$out/csc4232.sys" $s/csc4232.c -L"$out" \
  -lportcls -lksguid -lntoskrnl -lhal -lgcc
$cc $flags $link -static-libgcc -o "$out/cscinst.exe" $s/cscinst.c -lnewdev -lsetupapi -ladvapi32
$cc $flags $link -static-libgcc -o "$out/play.exe" $s/play.c -lwinmm

# the CD image: what a PC needs that has no network
cd_image() {
  python3 -I -B cd.py "$out/drivers.iso" NOTICE.TXT=NOTICE COPYING.TXT=COPYING \
    $(for f in $gl; do echo "OPENGL/$(echo "$f" | tr a-z A-Z)=$m/files/$f"; done) OPENGL/INSTALL.TXT=$m/INSTALL.md OPENGL/COPYLIB.TXT=$m/COPYING.LIB \
    $(for f in $sound csc4232.inf; do echo "CS4232/$(echo "$f" | tr a-z A-Z)=cs4232/files/$f"; done) CS4232/INSTALL.TXT=cs4232/INSTALL.md
}

gl="mgadraw.sys mgagl.dll mgainst.exe gears.exe gltest.exe"
sound="csc4232.sys cscinst.exe play.exe"
if [ "${1:-}" = publish ]; then
  mkdir -p $m/files cs4232/files
  for f in $gl; do cp "$out/$f" $m/files/; done
  for f in $sound; do cp "$out/$f" cs4232/files/; done
  cp cs4232/src/csc4232.inf cs4232/files/
  (cd $m/files && sha256sum $gl > SHA256SUMS)
  (cd cs4232/files && sha256sum $sound csc4232.inf > SHA256SUMS)
  cd_image
  mkdir -p images
  cp "$out/drivers.iso" images/reactos-drivers.iso
  (cd images && sha256sum reactos-drivers.iso > SHA256SUMS)
  exit
fi
(cd $m/files && sha256sum -c --quiet SHA256SUMS)
(cd cs4232/files && sha256sum -c --quiet SHA256SUMS)
(cd images && sha256sum -c --quiet SHA256SUMS)
cd_image
cmp "$out/drivers.iso" images/reactos-drivers.iso
gcc=$($cc --version | head -1)
ld=$(i686-w64-mingw32-ld --version | head -1)
if [ "$gcc" = 'i686-w64-mingw32-gcc-win32 (GCC) 14-win32' ] && [ "$ld" = 'GNU ld (GNU Binutils) 2.44' ]; then
  for f in $gl; do cmp "$out/$f" $m/files/"$f"; done
  for f in $sound; do cmp "$out/$f" cs4232/files/"$f"; done
  cmp cs4232/src/csc4232.inf cs4232/files/csc4232.inf
  echo "reactos: the files are the published ones, byte for byte"
else
  echo "reactos: built with $gcc, $ld: not compared with the published files" >&2
  [ -z "${REACTOS_REQUIRE_SAME:-}" ] || exit 1
fi
