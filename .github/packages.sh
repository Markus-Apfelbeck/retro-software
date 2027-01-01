#!/bin/sh
# Installs Debian or Ubuntu packages for a job of verify.yml, as root:  packages.sh [apt option ...] package ...
# A slow package server would otherwise hold the step until its own time limit. So the list and the packages are fetched and
# installed in tries of at most two minutes, at most four of them; a server gets 20 seconds to answer. What one try has fetched
# the next one keeps. GitHub's Ubuntu asks a server in Azure first and names Ubuntu's own behind it: after a failed try the
# first is taken off that list. The output is shown only when a try fails. Four failed tries fail the job.
set -u
tries=4
seconds=115 # and 5 more before the try is ended by force
mirrors=${MIRRORS:-/etc/apt/apt-mirrors.txt}
log=$(mktemp)
export DEBIAN_FRONTEND=noninteractive

once='
net="-o Acquire::Retries=2 -o Acquire::http::Timeout=20 -o Acquire::https::Timeout=20"
echo "== finish what an earlier try left half done"; dpkg --configure -a || exit
echo "== the package lists";                         apt-get $net update -q || exit
echo "== the packages";                              apt-get $net install -y -q "$@"'

n=1
while [ "$n" -le "$tries" ]; do
  timeout -k 5 "$seconds" sh -c "$once" packages "$@" > "$log" 2>&1 < /dev/null
  status=$?
  [ "$status" -eq 0 ] && { echo "installed in try $n of $tries: $*"; rm -f "$log"; exit 0; }
  case $status in
    124|137) echo "try $n of $tries: stopped after two minutes; its last lines:" ;;
    *)       echo "try $n of $tries: failed with status $status; its last lines:" ;;
  esac
  tail -n 20 "$log"
  if [ -f "$mirrors" ] && grep -q 'azure\.' "$mirrors" && grep '^http' "$mirrors" | grep -qv 'azure\.'; then
    sed -i '/azure\./d' "$mirrors"
    echo "from now on without the server in Azure; left:"; cat "$mirrors"
  fi
  n=$((n + 1))
  [ "$n" -le "$tries" ] && sleep 5
done
echo "::error::The packages could not be installed in $tries tries: $*"
rm -f "$log"
exit 1
