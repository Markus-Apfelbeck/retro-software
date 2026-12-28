#!/bin/sh
# Installs CalcSim Chess NeXT.app into an OPENSTEP 4.2 system, as root, after "cd app && make":
#   sh install/chess040.sh <the folder that holds "app" and "willi">
# An older copy is replaced, also one under the program's first name, Chess040.app.
# Then the engine is tested on this machine, in two parts: the perft suite to depth 3 must give its recorded
# sum dc6c9155 (all published leaf counts of the six standard positions; the move generator, no search), and
# "bench 6" must search 73,549 nodes with the signature e9983e4d: Willi III.3, the full profile (its null-move
# cut-offs verified where needed) with its 8 MB table and the 18 routines, node for node as
# willi/tests/signatures.json records it. Both lines go to
# /private/adm/chess040-selftest.log; "SELFTEST PASS" is printed only when both hold. 4.3BSD sh: no mkdir -p, no $(...).
src=${1:-.}
name="CalcSim Chess NeXT.app"
echo "=== CalcSim Chess NeXT install (`date`)"
[ -d /LocalApps ] || mkdir /LocalApps
rm -rf /LocalApps/Chess040.app "/LocalApps/$name"
cp -r "$src/app/$name" /LocalApps/ || exit 1
chmod -R a+rX "/LocalApps/$name"
log=/private/adm/chess040-selftest.log
"/LocalApps/$name/chess040" suite $src/willi/tests/perftsuite.epd 3 > $log 2>&1
echo "suite rc=$?"
"/LocalApps/$name/chess040" bench 6 >> $log 2>&1
echo "bench rc=$?"
grep "^suite:" $log
grep "^bench total" $log
if grep "^suite: 18 checks, 0 failures, combined sum dc6c9155," $log > /dev/null && grep "^bench total d6 nodes 73549 signature e9983e4d " $log > /dev/null; then
  echo "SELFTEST PASS"
else
  echo "SELFTEST FAIL"
fi
ls -l /LocalApps "/LocalApps/$name"
echo "=== CalcSim Chess NeXT done (`date`)"
