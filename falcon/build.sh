#!/bin/sh
# Builds every program of this folder; each program's build.sh says what it needs.
set -eu
sh "$(dirname "$0")/bustime/build.sh"
