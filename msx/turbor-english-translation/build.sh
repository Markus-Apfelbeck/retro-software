#!/bin/sh
# Builds the English system ROMs of the Panasonic FS-A1ST and FS-A1GT from the user's Japanese firmware images:
#   1. tools/rom-check verifies both images against roms/manifest.json (size and SHA-256), and names the file it
#      expected when one is missing or different (roms/*.REQUIRED.md says where each is catalogued);
#   2. the project's byte patches in patches/ are applied to them.
# The patches are not written yet (README, "Status"): until they are, the script checks the ROMs and stops.
#   sh msx/turbor-english-translation/build.sh            (from anywhere; Python 3)
#   FSA1ST_FIRMWARE=<path> FSA1GT_FIRMWARE=<path> sh ...   (the images elsewhere than in roms/)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
python3 -I -B "$ROOT/tools/rom-check/rom_check.py" check "$HERE/roms"
for patch in "$HERE"/patches/*; do
  [ -e "$patch" ] || { echo "turbo R English translation: both ROMs are as expected; patches/ holds no patch yet"; exit 0; }
  echo "build.sh: $patch: the patch format is settled with the first patch, and this script with it (README)" >&2
  exit 1
done
