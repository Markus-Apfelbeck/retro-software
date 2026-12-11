#!/bin/sh
# Installs HP41CV.app into an OPENSTEP 4.2 system (run as root):
#   sh hp41cv.sh <dir>
# <dir> holds HP41CV.app (built with "make", or unpacked from next/images) and, optionally, a
# folder ROMs/ with the user's own HP-41CV ROM images (see ROMs/README.md); they are copied to
# /LocalLibrary/HP41CV/ROMs, where every user's HP41CV.app finds them. The prebuilt bundle carries
# HP's ROM images in HP41CV.app/Resources/ROMs and needs no ROMs/ folder; a build from the sources
# has none and needs the user's own. 4.3BSD sh: no functions, no mkdir -p.
src=${1:-.}
echo "=== HP41CV (`date`)"
[ -d /LocalApps ] || mkdir /LocalApps
rm -rf /LocalApps/HP41CV.app
cp -r $src/HP41CV.app /LocalApps/ || exit 1
for d in /LocalLibrary /LocalLibrary/HP41CV /LocalLibrary/HP41CV/ROMs; do [ -d $d ] || mkdir $d; done
if [ -d $src/ROMs ]; then for f in $src/ROMs/*.MOD $src/ROMs/*.rom; do [ -f $f ] && cp $f /LocalLibrary/HP41CV/ROMs/; done; fi
chmod -R a+rX /LocalApps/HP41CV.app /LocalLibrary/HP41CV
# the self-test: the test vectors on the installed app, without a window server (needs the ROMs);
# it reads /LocalLibrary/HP41CV/ROMs, or the bundle's own ROMs when that folder holds no system ROM
app=/LocalApps/HP41CV.app
roms=/LocalLibrary/HP41CV/ROMs
[ -f $roms/NUT-CV.MOD ] || [ -f $roms/page0.rom ] || roms=$app/Resources/ROMs
$app/HP41CV -selftest $app/Resources/vectors41.txt $roms > /usr/adm/hp41cv-selftest.log 2>&1
echo "selftest rc=$? `tail -1 /usr/adm/hp41cv-selftest.log`"
echo "=== HP41CV done (`date`)"
