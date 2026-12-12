#!/bin/sh
# Builds the English firmware of the Panasonic FS-A1ST and FS-A1GT from the user's own ROMs:
#   1. tools/rom-check verifies all three against roms/manifest.json (size and SHA-256): the two Japanese firmware
#      images the patch changes and the Toshiba HX-10 ROM it reads the international character set from. It names
#      the file it expected when one is missing or different (roms/*.REQUIRED.md says where each is catalogued);
#   2. rompatch.py applies patches/turbor-english.rompatch to each firmware image. It checks every input again, the
#      bytes each line overwrites and the result's SHA-256, and writes out/a1stfirm-en.rom and out/a1gtfirm-en.rom.
# The English images exist only in out/, which git ignores: they hold Panasonic's, Microsoft's and Toshiba's bytes.
#   sh msx/turbor-english-translation/build.sh                (from anywhere; Python 3, standard library)
#   FSA1ST_FIRMWARE=<path> FSA1GT_FIRMWARE=<path> HX10_MAIN_ROM=<path> sh ...   (the ROMs elsewhere than in roms/)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
CHECK="$ROOT/tools/rom-check/rom_check.py"
python3 -I -B "$CHECK" check "$HERE/roms"
st=$(python3 -I -B "$CHECK" path "$HERE/roms" fs-a1st-firmware)
gt=$(python3 -I -B "$CHECK" path "$HERE/roms" fs-a1gt-firmware)
intl=$(python3 -I -B "$CHECK" path "$HERE/roms" hx10-main-rom)
mkdir -p "$HERE/out"
python3 -I -B "$HERE/rompatch.py" apply "$HERE/patches/turbor-english.rompatch" "$HERE/out/a1stfirm-en.rom" firmware="$st" intl="$intl"
python3 -I -B "$HERE/rompatch.py" apply "$HERE/patches/turbor-english.rompatch" "$HERE/out/a1gtfirm-en.rom" firmware="$gt" intl="$intl"
echo "turbo R English translation: out/a1stfirm-en.rom and out/a1gtfirm-en.rom, each the image the patch pins"
