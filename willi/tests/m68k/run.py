#!/usr/bin/env python3
"""run: the engine on the 68000, 68010, 68020, 68030 and 68040, node for node the same as on the host.

Builds Willi freestanding with a cross compiler (identity.c, libc.c, crt0.s, link.ld) and runs it
on tools/m68k-run's processor models:

  68000, 68010   the DIAB DS90's configuration (-DDNIX) and the 68000 routine set
                 (m68k/68000, read by GNU as through m68k/gen/dnix2gas.py); one program for both
                 processors, as the DS90-10's 68010 runs 68000 code
  68020, 68030   the default configuration and the 68020-030 routine set (the 68020-040 set in
                 the forms the 68020 and 68030 run faster), compiled for each
  68040          the default configuration and the 68020-040 routine set

Each processor runs three builds of the same sources:
  c      the C alone                                           bench d4
  check  the routines with their C beside them on every call   bench d4 (a difference stops it)
         (-DASM68K -DASM68K_CHECK)
  asm    the routines alone (-DASM68K)                         bench d4 and d5, verify d2
Every bench must give the version's signatures for a 1 MB table (tests/signatures.json), every
verify the host build's leaf counts and checksums. The clocks a node of the searches alone
(the table clears between the bench positions left out) are printed for every model: the 68000
and 68010 count exactly; the 68020 and 68030 count by their cost model (the manuals' timing
tables, the instruction cache on), the 68040 by its cost model without its caches. They are
reported, not checked.

  python3 tests/m68k/run.py --cc m68k-linux-gnu-gcc --runner PATH --host build/willi [--out DIR]

Our own code, MIT licence.
"""
import argparse
import concurrent.futures
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
WILLI = os.path.dirname(os.path.dirname(HERE))
CORE = ["board", "movegen", "see", "eval", "eval_tuned", "kpk_data", "tt", "search", "perft"]
VERIFY_FENS = [
    "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
    "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
    "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
    "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8",
]
# GCC 14 merges neighbouring byte stores into one word store even at an odd offset when it
# compiles for the 68000 (the pawn table's npass[] at offset 19), which the 68000 answers with an
# address error; -fno-store-merging keeps the stores as written.
TARGETS = {
    "68000": {"flags": ["-m68000", "-fno-store-merging", "-DDNIX"], "set": "68000"},
    "68020": {"flags": ["-m68020"], "set": "68020-030"},
    "68030": {"flags": ["-m68030"], "set": "68020-030"},
    "68040": {"flags": ["-m68040"], "set": "68020-040"},
}
RUNS = [("68000", "68000"), ("68010", "68000"), ("68020", "68020"), ("68030", "68030"), ("68040", "68040")]
COMMON = ["-O2", "-ffreestanding", "-nostdinc", "-isystem", os.path.join(HERE, "inc"),
          "-fleading-underscore", "-fno-pic", "-fno-pie", "-Wall", "-Wno-unused-function"]
VARIANTS = {"c": [], "check": ["-DASM68K", "-DASM68K_CHECK"], "asm": ["-DASM68K"]}


def sh(cmd, **kw):
    r = subprocess.run(cmd, capture_output=True, text=True, **kw)
    if r.returncode != 0:
        raise SystemExit("run.py: %s\n%s%s" % (" ".join(cmd), r.stdout, r.stderr))
    return r.stdout


def build(cc, out, target, variant):
    """One program: the target's core in this variant, its routine set, the test library."""
    t = TARGETS[target]
    d = os.path.join(out, "%s-%s" % (target, variant))
    os.makedirs(d, exist_ok=True)
    cflags = [cc] + t["flags"] + COMMON + ["-std=gnu89", "-I" + os.path.join(WILLI, "c"), "-I" + WILLI,
                                         "-DWILLI_TT_MB=1"] + VARIANTS[variant]
    objs = [os.path.join(d, "crt0.o")]
    sh([cc] + t["flags"][:1] + ["-c", "-Wa,--register-prefix-optional", os.path.join(HERE, "crt0.s"), "-o", objs[0]])
    lib = os.path.join(d, "libc.o")
    sh([cc] + t["flags"] + COMMON + ["-fno-builtin", "-fno-tree-loop-distribute-patterns", "-c",
                                     os.path.join(HERE, "libc.c"), "-o", lib])
    objs.append(lib)
    for name in CORE:
        o = os.path.join(d, name + ".o")
        sh(cflags + ["-c", os.path.join(WILLI, "c", name + ".c"), "-o", o])
        objs.append(o)
    o = os.path.join(d, "identity.o")
    sh(cflags + ["-c", os.path.join(HERE, "identity.c"), "-o", o])
    objs.append(o)
    if variant != "c":
        sdir = os.path.join(WILLI, "m68k", t["set"])
        for s in sorted(os.listdir(sdir)):
            src = os.path.join(sdir, s)
            if t["set"] == "68000":       # D-NIX syntax: the register lists rewritten for GNU as
                text = sh([sys.executable, "-I", "-B", os.path.join(WILLI, "m68k", "gen", "dnix2gas.py"), src])
                src = os.path.join(d, s)
                with open(src, "w") as f:
                    f.write(text)
            o = os.path.join(d, "asm_" + s[:-2] + ".o")
            sh([cc] + t["flags"][:1] + ["-c", "-Wa,--register-prefix-optional", src, "-o", o])
            objs.append(o)
    elf = d + ".elf"
    sh([cc] + t["flags"][:1] + ["-nostdlib", "-static", "-no-pie", "-T", os.path.join(HERE, "link.ld"),
                                "-Wl,-N,--build-id=none,--no-warn-rwx-segments", "-o", elf] + objs)
    return elf


def run(runner, cpu, elf, args):
    r = subprocess.run([runner, "--stats", "--cpu", cpu, elf] + args, capture_output=True, text=True)
    stats = re.search(r"(\d+) instructions, (\d+) clocks", r.stderr)
    return r.returncode, r.stdout, r.stderr, (int(stats.group(1)), int(stats.group(2))) if stats else None


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--cc", default="m68k-linux-gnu-gcc")
    ap.add_argument("--runner", required=True)
    ap.add_argument("--host", required=True, help="the host build of the same tree (build/willi)")
    ap.add_argument("--out", default=os.path.join(WILLI, "build", "m68k"))
    ap.add_argument("--jobs", type=int, default=os.cpu_count() or 2)
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)

    spec = json.load(open(os.path.join(WILLI, "tests", "signatures.json")))["versions"]
    version = list(spec)[-1]
    want_bench = {b["depth"]: (b["nodes"], b["signature"]) for b in spec[version]["bench"]
                  if b["options"] == ["Hash=1"] and b["depth"] in (4, 5)}
    want_verify = []
    for fen in VERIFY_FENS:
        line = sh([a.host, "verify", "2", fen]).splitlines()[-1]
        want_verify.append(" ".join(line.split()[:5]))      # "verify d2 N sum S"

    with concurrent.futures.ThreadPoolExecutor(a.jobs) as pool:
        elfs = {(t, v): pool.submit(build, a.cc, a.out, t, v) for t in TARGETS for v in VARIANTS}
        elfs = {k: f.result() for k, f in elfs.items()}

        jobs = []
        for cpu, target in RUNS:
            jobs.append((cpu, "c", ["bench", "4"]))
            jobs.append((cpu, "check", ["bench", "4"]))
            jobs.append((cpu, "asm", ["bench", "4"]))
            jobs.append((cpu, "asm", ["bench", "5"]))
            jobs.append((cpu, "asm", ["verify", "2"]))
        target_of = dict(RUNS)
        futures = [(j, pool.submit(run, a.runner, j[0], elfs[(target_of[j[0]], j[1])], j[2])) for j in jobs]
        results = [(j, f.result()) for j, f in futures]

    fails = 0
    clocks = {}
    for (cpu, variant, args), (code, out, err, stats) in results:
        label = "%s %-5s %s" % (cpu, variant, " ".join(args))
        if args[0] == "bench":
            m = re.search(r"bench total d(\d+) nodes (\d+) signature ([0-9a-f]{8})", out)
            got = (int(m.group(2)), m.group(3)) if m else None
            want = want_bench[int(args[1])]
            ok = code == 0 and got == want
            print("%s %s: %s" % ("PASS" if ok else "FAIL", label,
                                 "%d nodes, %s" % got if got else (err.strip() or "no result")))
            sc = re.search(r"bench search clocks ([0-9a-f]{16})", out)
            if ok and sc:
                clocks[(cpu, variant, args[1])] = int(sc.group(1), 16) / got[0]
        else:
            got = [" ".join(l.split()[:5]) for l in out.splitlines() if l.startswith("verify")]
            ok = code == 0 and got == want_verify
            print("%s %s: %s" % ("PASS" if ok else "FAIL", label, "; ".join(got) or err.strip()))
        if not ok:
            fails += 1
            if err.strip():
                print("    " + err.strip().replace("\n", "\n    "))

    print("clocks a node of the searches, bench d4 (reported, not checked):")
    for cpu, model in (("68000", "exact"), ("68010", "exact"), ("68020", "cost model, instruction cache"),
                       ("68030", "cost model, instruction cache"), ("68040", "cost model, no caches")):
        c, s = clocks.get((cpu, "c", "4")), clocks.get((cpu, "asm", "4"))
        if c and s:
            n = len(os.listdir(os.path.join(WILLI, "m68k", TARGETS[dict(RUNS)[cpu]]["set"])))
            print("  %s (%s): C %.0f, with the %d routines %.0f (%+.0f %% nodes a second)"
                  % (cpu, model, c, n, s, (c / s - 1) * 100))
    print("m68k: %s on the 68000, 68010, 68020, 68030 and 68040: %s" %
          (version, "every build node for node the host's" if not fails else "%d FAILED" % fails))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
