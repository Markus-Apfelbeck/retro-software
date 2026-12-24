#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Markus Apfelbeck
"""Does the engine ever lose on time?  Games against itself under a chess clock.

    clock.py --match build/match --engine build/simon-now.so --openings FILE
             [--pairs N] [--jobs N] [--speed N] [--only BASE+INC,...]

Time is computed from the positions searched (tools/player.h), so a game of ten minutes takes a
few seconds and a result can be repeated exactly. Every time control is played three ways:

    ideal    the engine's clock is the chess clock
    lag      each move costs half a millisecond the engine does not see
    board    besides, the processor is now and then away for up to 20 ms, as when the
             firmware writes to flash or serves the network

`least` is the smallest rest on the clock over a game: its median, its hundredth part, and the
smallest of all games, in milliseconds.
"""
import argparse, json, os, subprocess, sys, tempfile

CONTROLS = ["600000+0", "60000+0", "60000+1000", "10000+0", "10000+100", "3000+0", "1000+10", "1000+0"]
WAYS = {"ideal": "lag=0,pause=0", "lag": "lag=500,pause=0", "board": "lag=500,pause=20000"}


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--match", required=True)
    p.add_argument("--engine", required=True)
    p.add_argument("--openings", required=True)
    p.add_argument("--pairs", type=int, default=50)
    p.add_argument("--jobs", type=int, default=1)
    p.add_argument("--speed", type=int, default=30, help="positions a millisecond")
    p.add_argument("--only", default="")
    p.add_argument("--ways", default="ideal,lag,board")
    a = p.parse_args()
    print(f"{'control':12}{'way':7}{'games':>6}{'on time':>8}{'least: median':>15}{'1 %':>7}{'min':>6}{'longest':>9}")
    lost_all = 0
    for control in a.only.split(",") if a.only else CONTROLS:
        for way in a.ways.split(","):
            player = f"lib:{a.engine},level=20,clock={control},speed={a.speed},{WAYS[way]}"
            with tempfile.TemporaryDirectory() as d:
                games = os.path.join(d, "games.jsonl")
                subprocess.run([a.match, "-a", player, "-b", player, "-o", a.openings, "-n", str(a.pairs),
                                "-j", str(a.jobs), "-g", games], check=True, stdout=subprocess.DEVNULL)
                rows = [r for r in map(json.loads, open(games)) if "game" in r]
            least = sorted(x for r in rows for x in r["least_ms"])
            lost = sum(r["end"] == "time" for r in rows)
            lost_all += lost
            print(f"{control:12}{way:7}{len(rows):6}{lost:8}{least[len(least) // 2]:15}{least[len(least) // 100]:7}"
                  f"{least[0]:6}{max(r['plies'] for r in rows):9}", flush=True)
    return 1 if lost_all else 0


if __name__ == "__main__":
    sys.exit(main())
