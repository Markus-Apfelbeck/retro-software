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

Each processor runs three builds of the same sources, in the profile c/config.h gives it (the
68000 and 68010 Willi II.1 light, the 68020 to 68040 Willi III.3, the full profile):
  c      the C alone                                           bench d4
  check  the routines with their C beside them on every call   bench d4 (a difference stops it)
         (-DASM68K -DASM68K_CHECK)
  asm    the routines alone (-DASM68K)                         bench d4 and d5, verify d2
and two more kinds of run:
  512k   the light profile as a 512 KB machine would run it: the 68000 with 512 KB of RAM in all,
         a 64 KB table (-DWILLI_TT_KB=64), the routines alone, bench d4; it also reports the
         memory the run took (the program's image, the heap, the stack's deepest reach)
  willi1 Willi I (-DWILLI_PROFILE=0), every routine beside its C, bench d4, on the 68000, 68030
         and 68040: with Willi II's options off, the evaluation and the quiescence run in the
         routines, so this is where those two are compared with their C
Every bench must give its version's signatures for its table (tests/signatures.json), every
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
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import options  # noqa: E402

WILLI = os.path.dirname(os.path.dirname(HERE))
CORE = ["board", "movegen", "see", "eval", "eval_tuned", "net", "kpk_data", "tt", "search", "perft"]
VERIFY_FENS = [
    "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
    "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
    "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
    "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8",
]
# GCC 14 merges neighbouring byte stores into one word store even at an odd offset when it
# compiles for the 68000 (the pawn table's npass[] at offset 19), which the 68000 answers with an
# address error; -fno-store-merging keeps the stores as written.
# The options of the A500 program (amiga/a500.c), as identity.c sets them with -DWILLI_A500_OPTIONS. A target that names
# them under "host" is compared with the host's bench under the same options.
A500 = ["Profile=light", "HashKB=256"] + options.uci_options()
TARGETS = {
    "68000": {"flags": ["-m68000", "-fno-store-merging", "-DDNIX"], "set": "68000", "version": "Willi II.1 light"},
    "68020": {"flags": ["-m68020"], "set": "68020-030", "version": "Willi III.3"},
    "68030": {"flags": ["-m68030"], "set": "68020-030", "version": "Willi III.3"},
    "68040": {"flags": ["-m68040"], "set": "68020-040", "version": "Willi III.3"},
    "68000-512k": {"flags": ["-m68000", "-fno-store-merging", "-DWILLI_TT_KB=64", "-DWILLI_NET=0", "-ffunction-sections",
                             "-fdata-sections"], "set": "68000", "gc": True,
                   "version": "Willi II.1 light", "table": "HashKB=64", "variants": ["asm"]},
    "68000-a500": {"flags": ["-m68000", "-fno-store-merging", *options.table(), "-DWILLI_A500_OPTIONS",
                             "-DWILLI_LATE_SUMS=1"],
                   "set": "68000", "host": A500, "version": "the A500 program's engine", "variants": ["check"]},
    # the same with its options as constants, as the program is built (amiga/build.py): m68k/68000-late/search.s runs only here
    "68000-a500-fixed": {"flags": ["-m68000", "-fno-store-merging", *options.table(), "-DWILLI_A500_OPTIONS",
                                   "-DWILLI_LATE_SUMS=1", "-DWILLI_FIXED_OPTIONS="
                                   ".qs_tt=1,.tt_eval=1,.graded_threats=1,.razoring=1,.net_margins=1"], "set": "68000",
                         "host": A500, "version": "the A500 program's engine, its options constants", "variants": ["asm"]},
    "68020-a500": {"flags": ["-m68020", "-DWILLI_PROFILE=1", "-DWILLI_TT_KB=256", "-DWILLI_A500_OPTIONS",
                             "-DWILLI_LATE_SUMS=1"],
                   "set": "68020-030", "host": A500, "version": "the A500 program's engine", "variants": ["check"]},
    "68030-a500": {"flags": ["-m68030", "-DWILLI_PROFILE=1", "-DWILLI_TT_KB=256", "-DWILLI_A500_OPTIONS",
                             "-DWILLI_LATE_SUMS=1"],
                   "set": "68020-030", "host": A500, "version": "the A500 program's engine", "variants": ["check"]},
    "68040-a500": {"flags": ["-m68040", "-DWILLI_PROFILE=1", "-DWILLI_TT_KB=256", "-DWILLI_A500_OPTIONS",
                             "-DWILLI_LATE_SUMS=1"],
                   "set": "68020-040", "host": A500, "version": "the A500 program's engine", "variants": ["check"]},
    "68000-willi1": {"flags": ["-m68000", "-fno-store-merging", "-DDNIX", "-DWILLI_PROFILE=0"], "set": "68000",
                     "version": "Willi I", "variants": ["check"]},
    "68030-willi1": {"flags": ["-m68030", "-DWILLI_PROFILE=0"], "set": "68020-030", "version": "Willi I",
                     "variants": ["check"]},
    "68040-willi1": {"flags": ["-m68040", "-DWILLI_PROFILE=0"], "set": "68020-040", "version": "Willi I",
                     "variants": ["check"]},
}
RUNS = [("68000", "68000"), ("68010", "68000"), ("68020", "68020"), ("68030", "68030"), ("68040", "68040")]
EXTRA = [("68000", "68000-512k", "asm", ["bench", "4", "mem"], "512k"),
         ("68000", "68000-a500", "check", ["bench", "4"], None),
         ("68000", "68000-a500-fixed", "asm", ["bench", "4"], None),
         ("68020", "68020-a500", "check", ["bench", "4"], None),
         ("68030", "68030-a500", "check", ["bench", "4"], None),
         ("68040", "68040-a500", "check", ["bench", "4"], None),
         ("68000", "68000-willi1", "check", ["bench", "4"], None),
         ("68030", "68030-willi1", "check", ["bench", "4"], None),
         ("68040", "68040-willi1", "check", ["bench", "4"], None)]
EVALTEST = ["68000", "68030", "68040"]     # evaltest.c: the evaluation routine beside its C on random boards; en_prise.c
DIRTY, DIRTY_GAMES = "68000-a500-fixed", ["3"]     # dirty.c: the routines of the 68000 called with every register dirty
NET_EVALTEST = ["68000-a500"]              # and evaltest.c with the network, for the positions that it leaves to the hand-set one
EN_PRISE = ["100", "8000"]                 # en_prise.c on the same three: random games, random boards
EVAL_POSITIONS = "250"                     # a class (four) and fit (two), each under four option settings
COMMON = ["-O2", "-ffreestanding", "-nostdinc", "-isystem", os.path.join(HERE, "inc"),
          "-fleading-underscore", "-fno-pic", "-fno-pie", "-Wall", "-Wno-unused-function"]
VARIANTS = {"c": [], "check": ["-DASM68K", "-DASM68K_CHECK"], "asm": ["-DASM68K"]}


def sh(cmd, **kw):
    r = subprocess.run(cmd, capture_output=True, text=True, **kw)
    if r.returncode != 0:
        raise SystemExit("run.py: %s\n%s%s" % (" ".join(cmd), r.stdout, r.stderr))
    return r.stdout


def routine_files(which, flags):
    """The files of a routine set. A program with WILLI_LATE_SUMS (c/config.h) takes those of the directory
    <set>-late in the place of the set's own, and those that only it has; one without the network leaves the network's out."""
    d, late = os.path.join(WILLI, "m68k", which), os.path.join(WILLI, "m68k", which + "-late")
    own = os.listdir(late) if "-DWILLI_LATE_SUMS=1" in flags else []
    return [os.path.join(late if s in own else d, s) for s in sorted(set(os.listdir(d) + own))
            if not (s == "net.s" and "-DWILLI_NET=0" in flags)]


def build(cc, out, target, variant, mains=None, extra=(), name=None, flags=None, tt_mb=1):
    """One program: the target's core in this variant, its routine set, the test library, and
    identity.c (or the sources `mains`: build_uci.py's UCI program, with its `extra` flags)."""
    t = TARGETS[target]
    flags = t["flags"] if flags is None else flags
    d = os.path.join(out, name or "%s-%s" % (target, variant))
    os.makedirs(d, exist_ok=True)
    options.write(d)                    # a500_options.h, from amiga/a500.c
    cflags = [cc] + flags + COMMON + ["-std=gnu89", "-I" + os.path.join(WILLI, "c"), "-I" + WILLI,
                                      "-I" + os.path.join(WILLI, "uci"), "-I" + d, "-DWILLI_TT_MB=%d" % tt_mb] \
        + VARIANTS[variant] + list(extra)
    objs = [os.path.join(d, "crt0.o")]
    sh([cc] + flags[:1] + ["-c", "-Wa,--register-prefix-optional", os.path.join(HERE, "crt0.s"), "-o", objs[0]])
    lib = os.path.join(d, "libc.o")
    sh([cc] + flags + COMMON + list(extra) + ["-fno-builtin", "-fno-tree-loop-distribute-patterns", "-c",
                                              os.path.join(HERE, "libc.c"), "-o", lib])
    objs.append(lib)
    for name in CORE:
        o = os.path.join(d, name + ".o")
        sh(cflags + ["-c", os.path.join(WILLI, "c", name + ".c"), "-o", o])
        objs.append(o)
    for src in mains or [os.path.join(HERE, "identity.c")]:
        o = os.path.join(d, os.path.basename(src)[:-2] + ".o")
        sh(cflags + ["-c", src, "-o", o])
        objs.append(o)
    if variant != "c":
        for src in routine_files(t["set"], flags + list(extra)):
            s = os.path.basename(src)
            if t["set"] == "68000":       # D-NIX syntax: the register lists rewritten for GNU as
                text = sh([sys.executable, "-I", "-B", os.path.join(WILLI, "m68k", "gen", "dnix2gas.py"), src])
                src = os.path.join(d, s)
                with open(src, "w") as f:
                    f.write(text)
            o = os.path.join(d, "asm_" + s[:-2] + ".o")
            sh([cc] + flags[:1] + ["-c", "-Wa,--register-prefix-optional", src, "-o", o])
            objs.append(o)
    elf = d + ".elf"
    sh([cc] + flags[:1] + ["-nostdlib", "-static", "-no-pie", "-T", os.path.join(HERE, "link.ld"),
                                "-Wl,%s-N,--build-id=none,--no-warn-rwx-segments"
                                % ("--gc-sections," if t.get("gc") else ""), "-o", elf] + objs)
    return elf


def run(runner, cpu, elf, args, ram=None):
    r = subprocess.run([runner, "--stats", "--cpu", cpu] + (["--ram", ram] if ram else []) + [elf] + args,
                       capture_output=True, text=True)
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

    def want_bench(target, depth):
        t = TARGETS[target]
        if "host" in t:
            w = sh([a.host, "bench", str(depth)] + t["host"]).split("bench total")[1].split()
            return int(w[2]), w[4]
        for b in spec[t["version"]]["bench"]:
            if b["options"] == [t.get("table", "Hash=1")] and b.get("depth") == depth:
                return b["nodes"], b["signature"]
        raise SystemExit("run.py: %s has no bench d%d line for %s" % (t["version"], depth, target))
    want_verify = []
    for fen in VERIFY_FENS:
        line = sh([a.host, "verify", "2", fen]).splitlines()[-1]
        want_verify.append(" ".join(line.split()[:5]))      # "verify d2 N sum S"

    with concurrent.futures.ThreadPoolExecutor(a.jobs) as pool:
        elfs = {(t, v): pool.submit(build, a.cc, a.out, t, v) for t in TARGETS
                for v in TARGETS[t].get("variants", VARIANTS)}
        evals = {t: pool.submit(build, a.cc, a.out, t, "asm", mains=[os.path.join(HERE, "evaltest.c")],
                                name=t + "-evaltest") for t in EVALTEST + NET_EVALTEST}
        prise = {t: pool.submit(build, a.cc, a.out, t, "check", mains=[os.path.join(WILLI, "tests", "en_prise.c")],
                                name=t + "-en-prise") for t in EVALTEST}
        dirty = pool.submit(build, a.cc, a.out, DIRTY, "asm", mains=[os.path.join(HERE, "dirty.c")], name=DIRTY + "-dirty")
        elfs = {k: f.result() for k, f in elfs.items()}

        jobs = []                        # (cpu, target, variant, args, ram)
        for cpu, target in RUNS:
            jobs.append((cpu, target, "c", ["bench", "4"], None))
            jobs.append((cpu, target, "check", ["bench", "4"], None))
            jobs.append((cpu, target, "asm", ["bench", "4"], None))
            jobs.append((cpu, target, "asm", ["bench", "5"], None))
            jobs.append((cpu, target, "asm", ["verify", "2"], None))
        jobs += EXTRA
        futures = [(j, pool.submit(run, a.runner, j[0], elfs[(j[1], j[2])], j[3], j[4])) for j in jobs]
        evals = {t: pool.submit(run, a.runner, t.split("-")[0], f.result(), [EVAL_POSITIONS]) for t, f in evals.items()}
        prise = {t: pool.submit(run, a.runner, t, f.result(), EN_PRISE) for t, f in prise.items()}
        dirty = pool.submit(run, a.runner, "68000", dirty.result(), DIRTY_GAMES)
        results = [(j, f.result()) for j, f in futures]
        prise = {t: f.result() for t, f in prise.items()}
        evals = {t: f.result() for t, f in evals.items()}
        dirty = dirty.result()

    fails = 0
    clocks = {}
    memory = None
    for (cpu, target, variant, args, ram), (code, out, err, stats) in results:
        label = "%s %-5s %s" % (cpu, variant, " ".join(args))
        if target != dict(RUNS).get(cpu):
            label = "%s %-5s %s (%s%s)" % (cpu, variant, " ".join(args), TARGETS[target]["version"],
                                            ", %s RAM, %s" % (ram, TARGETS[target]["table"]) if ram else "")
        if args[0] == "bench":
            m = re.search(r"bench total d(\d+) nodes (\d+) signature ([0-9a-f]{8})", out)
            got = (int(m.group(2)), m.group(3)) if m else None
            want = want_bench(target, int(args[1]))
            ok = code == 0 and got == want
            print("%s %s: %s" % ("PASS" if ok else "FAIL", label,
                                 "%d nodes, %s" % got if got else (err.strip() or "no result")))
            sc = re.search(r"bench search clocks ([0-9a-f]{16})", out)
            if ok and sc and target == dict(RUNS).get(cpu):
                clocks[(cpu, variant, args[1])] = int(sc.group(1), 16) / got[0]
            mem = re.search(r"memory image (\d+) heap (\d+) stack (\d+)", out)
            if ok and mem:
                memory = (ram, [int(x) for x in mem.groups()], int(sc.group(1), 16) / got[0] if sc else 0)
        else:
            got = [" ".join(l.split()[:5]) for l in out.splitlines() if l.startswith("verify")]
            ok = code == 0 and got == want_verify
            print("%s %s: %s" % ("PASS" if ok else "FAIL", label, "; ".join(got) or err.strip()))
        if not ok:
            fails += 1
            if err.strip():
                print("    " + err.strip().replace("\n", "\n    "))

    for t, (code, out, err, stats) in evals.items():
        ok = code == 0 and out.endswith("evaltest: all equal\n")
        print("%s %s evaluate on random boards, %s a class: %s"
              % ("PASS" if ok else "FAIL", t, EVAL_POSITIONS, "equal to the C" if ok else (out + err).strip()))
        fails += not ok

    for t, (code, out, err, stats) in prise.items():
        ok = code == 0 and out.startswith("en_prise: ") and "all equal" in out
        print("%s %s pieces en prise beside the C: %s" % ("PASS" if ok else "FAIL", t, (out if ok else out + err).strip()))
        fails += not ok

    code, out, err, stats = dirty
    ok = code == 0 and "all equal" in out
    print("%s 68000 the routines with dirty registers: %s" % ("PASS" if ok else "FAIL", (out if ok else out + err).strip()))
    fails += not ok

    print("clocks a node of the searches, bench d4 (reported, not checked):")
    for cpu, model in (("68000", "exact"), ("68010", "exact"), ("68020", "cost model, instruction cache"),
                       ("68030", "cost model, instruction cache"), ("68040", "cost model, no caches")):
        c, s = clocks.get((cpu, "c", "4")), clocks.get((cpu, "asm", "4"))
        if c and s:
            n = len(os.listdir(os.path.join(WILLI, "m68k", TARGETS[dict(RUNS)[cpu]]["set"])))
            print("  %s (%s): C %.0f, with the %d routines %.0f (%+.0f %% nodes a second)"
                  % (cpu, model, c, n, s, (c / s - 1) * 100))
    if memory:
        ram, (image, heap, stack), cn = memory
        total = int(ram[:-1]) * 1024
        print("  68000 (exact), Willi II.1 light in a %s machine, 64 KB table: %.0f; the program %d bytes, the heap"
              " (the table) %d, the stack at most %d, %d of %d bytes unused" % (ram, cn, image, heap, stack,
                                                                               total - image - heap - stack, total))
    print("m68k: Willi II.1 light on the 68000 and 68010, Willi III.3 on the 68020, 68030 and 68040, Willi I beside"
          " its C: %s" % ("every build node for node the host's" if not fails else "%d FAILED" % fails))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
