#!/usr/bin/env python3
"""Map a profile from the NeXT (willi profbench, -DSAMPLE_PROFILE: a profil(2) histogram) to functions.

usage: profmap.py PCS NM [NM-SHLIB] [--nps N] [--mhz 33]
  PCS       pcs-*.txt: "# ..." header, then "ADDR COUNT" lines (hex bucket address of 4 bytes,
            decimal ticks); a bare "ADDR" line counts as one tick
  NM        `nm -n willi` from the same build
  NM-SHLIB  `nm -n` of the shared libraries ("== path" headers), for memset/memcpy & co.
Prints samples, share and cycles a node per function (share x MHz / nodes per second), then
the same summed by the groups of the speed plan. PCs outside every known symbol are counted
as "unmapped" and reported, never dropped.
"""
import argparse
import bisect
import collections
import re

GROUPS = [
    ("move generation", r"^_(generate|gen_|gen_legal|gen_tactical|gen_pseudo|check_info|legal|pseudo_legal|parse_uci)"),
    ("make/unmake", r"^_(make_move|unmake_move|move_piece|remove_piece|restore_piece|put_piece|make_null|unmake_null)"),
    ("attack tests", r"^_(attacked|in_check|gives_check|slider_attacks|en_prise|threatens)"),
    ("SEE", r"^_(see|least_attacker)$"),
    ("evaluation", r"^_(evaluate|pawn_entry|insufficient_material|kpk_probe|centre_distance)"),
    ("TT", r"^_(tt_probe|tt_store|put_entry|to_tt|from_tt)"),
    ("ordering", r"^_(score_moves|pick|pick_stable|next_move|picker_init|playable|capture_score|mvv_lva|update_quiet_stats|is_quiet_move)"),
    ("search control", r"^_(search|qsearch|qsearch_move|think|poll|elapsed_ms|static_threats|answers_threat|has_nonpawn|safe_check|is_repetition)$"),
    ("C library", r"^(SHLIB|_memset|_memcpy|_bcopy|_bzero|_gettimeofday)"),
]


def load_syms(path, shlib=False):
    syms = []
    lib = ""
    for line in open(path, errors="replace"):
        if line.startswith("== "):
            lib = line[3:].strip().split("/")[-1]
            continue
        t = line.split()
        if len(t) == 3 and t[1] in ("T", "t"):
            name = t[2] if not shlib else "%s(%s)" % (t[2], lib)
            syms.append((int(t[0], 16), name))
    syms.sort()
    return syms


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("pcs")
    ap.add_argument("nm")
    ap.add_argument("shlib", nargs="?")
    ap.add_argument("--nps", type=float, required=True)
    ap.add_argument("--mhz", type=float, default=33.0)
    a = ap.parse_args()
    syms = load_syms(a.nm)
    if a.shlib:
        syms += load_syms(a.shlib, shlib=True)
        syms.sort()
    addrs = [s[0] for s in syms]
    count = collections.Counter()
    total = 0
    for line in open(a.pcs):
        t = line.split()
        if not t or t[0].startswith("#"):
            continue
        pc, n = int(t[0], 16), int(t[1]) if len(t) > 1 else 1
        i = bisect.bisect_right(addrs, pc) - 1
        count[syms[i][1] if i >= 0 else "unmapped"] += n
        total += n
    cpn = a.mhz * 1e6 / a.nps
    print("%d samples; %.0f cycles a node (%.1f MHz / %.0f nodes/s)" % (total, cpn, a.mhz, a.nps))
    print("%-34s %8s %7s %8s" % ("function", "samples", "share", "c/node"))
    for name, n in count.most_common(40):
        print("%-34s %8d %6.1f%% %8.0f" % (name, n, 100.0 * n / total, cpn * n / total))
    grp = collections.Counter()
    for name, n in count.items():
        base = name.split("(")[0]
        g = "other"
        for gname, rx in GROUPS:
            if re.match(rx, base) or (gname == "C library" and "(" in name):
                g = gname
                break
        grp[g] += n
    print()
    print("%-34s %8s %7s %8s" % ("group", "samples", "share", "c/node"))
    for g, n in grp.most_common():
        print("%-34s %8d %6.1f%% %8.0f" % (g, n, 100.0 * n / total, cpn * n / total))


if __name__ == "__main__":
    main()
