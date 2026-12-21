#!/usr/bin/env python3
"""check: run a Willi build against the signatures of its version (tests/signatures.json).

  python3 tests/check.py BINARY CONFIG [VERSION [OPTION=VALUE ...]]
      BINARY   the command-line program (build/willi)
      CONFIG   "default" or "dnix": which lines of the version apply (c/config.h)
      VERSION  defaults to the last version in the file
      OPTION=VALUE  UCI options set before each bench line's own: an earlier version searched by
               a later build with the options that make it so (LazyEval=false: Willi II)

Prints one PASS or FAIL line per check and exits non-zero on any FAIL. A node count that moves
is a failure: two builds of one version must search the same tree, node for node.

Our own code, MIT licence.
"""
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def run(binary, *args):
    return subprocess.run([binary] + list(args), cwd=HERE, capture_output=True, text=True,
                          check=True).stdout


def main():
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    binary, config = os.path.abspath(sys.argv[1]), sys.argv[2]
    spec = json.load(open(os.path.join(HERE, "signatures.json")))["versions"]
    version = sys.argv[3] if len(sys.argv) >= 4 else list(spec)[-1]
    pre = sys.argv[4:]
    v = spec[version]
    fails = 0

    def report(ok, label, got, want):
        nonlocal fails
        print("%s %s: %s%s" % ("PASS" if ok else "FAIL", label, got, "" if ok else " (want %s)" % want))
        fails += not ok

    for b in v["bench"]:
        if config not in b["config"]:
            continue
        if "max_nodes" in b:                     # a search stopped by its node limit
            out = run(binary, "benchnodes", str(b["max_nodes"]), *(pre + b["options"]))
            tag = "n%d" % b["max_nodes"]
        else:
            out = run(binary, "bench", str(b["depth"]), *(pre + b["options"]))
            tag = "d%d" % b["depth"]
        total = [l for l in out.splitlines() if l.startswith("bench total")][0].split()
        got = (int(total[4]), total[6])          # "bench total dD|nN nodes N signature S ..."
        want = (b["nodes"], b["signature"])
        report(got == want, "bench %s %s" % (tag, " ".join(pre + b["options"]) or "defaults"),
               "%d nodes, %s" % got, "%d nodes, %s" % want)

    s = v["perft_suite"]
    if config in s["config"]:
        last = run(binary, "suite", s["file"], str(s["depth"])).splitlines()[-1]
        want = "%d checks, 0 failures, combined sum %s" % (s["checks"], s["sum"])
        report(want in last, "perft suite d%d" % s["depth"], last.split(", cpu")[0], want)

    t = v["verify"]
    if config in t["config"]:
        last = run(binary, "verify", str(t["depth"]), t["fen"]).splitlines()[-1]
        want = "verify d%d %d sum %s" % (t["depth"], t["leaves"], t["sum"])
        report(last.startswith(want), "verify d%d" % t["depth"], last.split(" cpu")[0], want)

    a = v["abtest"]
    if config in a["config"]:
        last = run(binary, "abtest", str(a["depth"]), a["file"]).splitlines()[-1]
        want = " %d differ" % a["differ"]
        report(want in last, "abtest d%d" % a["depth"], last.split(";")[0], want.strip())

    print("%s: %s, %s configuration, %s" % (os.path.basename(binary), version, config,
                                             "all checks pass" if not fails else "%d FAILED" % fails))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
