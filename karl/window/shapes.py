#!/usr/bin/env python3
"""shapes.py -- writes shapes.def, the outlines of the flat board's pieces, from the paths below.

    python3 -I -B window/shapes.py window/shapes.def

The shapes are SVG paths on a square of 45 units: the body with its edge, and lines inside it. Curves become short straight lines here, at
most a seventh of a dot off on a square of 150 dots, so the program needs no curves.

Origin: pawn, knight, rook and king were drawn for CalcSim on 23 December 2026, bishop and queen on 29 December 2026, all written
directly as paths; compared with two published sets.

Our own code, MIT licence.
"""
import math
import re
import sys

UNIT, EDGE, INNER = 45, 1.7, 1.5
SHAPES = {
    "pawn": ("M22.5 9.5a5.6 5.6 0 0 1 3.7 9.8c3.2 1.6 4.8 4.4 4.8 7.7h-4c.4 3.3 2 5.7 5.5 7.5v4h-20v-4c3.5-1.8 "
              "5.1-4.2 5.5-7.5h-4c0-3.3 1.6-6.1 4.8-7.7a5.6 5.6 0 0 1 3.7-9.8z",
              ""),
    "knight": ("M13.5 38.5V35c0-6 5.5-8 7-13.5-2 1.7-4.3 2.3-6.5 3.7L11 28l-3-3.5 4.5-9.5 3.5-4L17 6l4.5 4C30 10.5 "
              "34 17 34 26v12.5z",
              "M17 15.5l1.5.8"),
    "bishop": ("M22.5 5.9a1.7 1.7 0 0 1 1 3.1c2.3 3.5 6 9.2 6 15 0 1.8-.6 3.3-1.7 4.4h.9V31l3.3 3.2v4.3h-19v-4.3l3.3-3.2v-2.6h.9"
               "c-1.1-1.1-1.7-2.6-1.7-4.4 0-5.8 3.7-11.5 6-15a1.7 1.7 0 0 1 1-3.1z",
               "M25.3 14l-3.9 6.5M17.2 28.4h10.6M16.3 31h12.4"),
    "rook": ("M11.5 8h5.5v4h3V8h5v4h3V8h5.5v9.5l-3.5 3v10l3.5 3.5v4.5h-22V34l3.5-3.5v-10l-3.5-3z",
              "M15 20.5h15M15 30.5h15"),
    "queen": ("M10 12l5 7 1.5-9.5 3.7 8.5 2.3-10.5 2.3 10.5 3.7-8.5 1.5 9.5 5-7c-.8 7.5-3.5 12-4.5 18l3.5 4v4.5h-23v-4.5l3.5-4"
              "c-1-6-3.7-10.5-4.5-18z",
              "M14.5 30h16M13.2 25h18.6"),
    "king": ("M21 5h3v3h3.2v3H24v3.7c2.2-2 5.3-2.7 8-1.5 4.3 1.9 5.3 6.6 3 10.8L31.5 30.5l1 "
              "3.5v4.5h-20V34l1-3.5L10 24c-2.3-4.2-1.3-8.9 3-10.8 2.7-1.2 5.8-.5 8 1.5V11h-3.2V8H21z",
              "M14 30.5c5.5-1.5 11.5-1.5 17 0"),
}


def parse(d):
    """The lines of a path: [points, closed] each."""
    t = re.findall(r"[A-Za-z]|-?(?:\d+\.?\d*|\.\d+)", d)
    i, x, y, command, lines = 0, 0.0, 0.0, None, []

    def take(n):
        nonlocal i
        i += n
        return [float(v) for v in t[i - n:i]]

    while i < len(t):
        if t[i].isalpha():
            command = t[i]
            i += 1
        ox, oy = (x, y) if command.islower() else (0, 0)
        c = command.upper()
        if c == "M":
            (x, y) = (a + b for a, b in zip((ox, oy), take(2)))
            lines.append([[(x, y)], False])
            command = "l" if command == "m" else "L"
            continue
        points = lines[-1][0]
        if c == "Z":
            lines[-1][1] = True
            x, y = points[0]
            continue
        if c == "L":
            dx, dy = take(2)
            x, y = ox + dx, oy + dy
        elif c == "H":
            x = ox + take(1)[0]
        elif c == "V":
            y = oy + take(1)[0]
        elif c == "C":
            v = take(6)
            p = [(x, y)] + [(ox + v[k], oy + v[k + 1]) for k in (0, 2, 4)]
            n = min(14, 2 + int(sum(math.dist(p[k], p[k + 1]) for k in range(3)) / 3.2))
            for k in range(1, n):
                q, s = p, k / n
                while len(q) > 1:
                    q = [((1 - s) * a[0] + s * b[0], (1 - s) * a[1] + s * b[1]) for a, b in zip(q, q[1:])]
                points.append(q[0])
            x, y = p[3]
        elif c == "A":                      # circles only
            r, _, _, large, sweep, dx, dy = take(7)
            ex, ey = ox + dx, oy + dy
            half = math.dist((x, y), (ex, ey)) / 2
            up = math.sqrt(max(0, r * r - half * half)) * (-1 if large == sweep else 1)
            cx, cy = (x + ex) / 2 + up * (y - ey) / (2 * half), (y + ey) / 2 - up * (x - ex) / (2 * half)
            a, b = math.atan2(y - cy, x - cx), math.atan2(ey - cy, ex - cx)
            w = b - a
            if sweep and w < 0:
                w += 2 * math.pi
            if not sweep and w > 0:
                w -= 2 * math.pi
            n = max(3, round(abs(w) / (2 * math.pi) * 24))
            points += [(cx + r * math.cos(a + w * k / n), cy + r * math.sin(a + w * k / n)) for k in range(1, n)]
            x, y = ex, ey
        else:
            raise ValueError("no such command here: " + command)
        points.append((x, y))
    return lines


def main():
    out = ["/* Made by shapes.py. A line: its kind, how many points, and x and y of each in 1/10000 of the square. */",
           "#define EDGE %d" % (EDGE / UNIT * 10000), "#define INNER %d" % (INNER / UNIT * 10000)]
    for name, paths in SHAPES.items():
        rows = []
        for kind, d in zip(("BODY", "LINE"), paths):
            for points, _ in parse(d):
                q = [(round(x / UNIT * 10000), round(y / UNIT * 10000)) for x, y in points]
                q = [p for i, p in enumerate(q) if i == 0 or p != q[i - 1]]
                if kind == "BODY" and q[0] == q[-1]:
                    q.pop()
                numbers = ["%d, %d," % p for p in q]
                rows.append("    %s, %d," % (kind, len(q)))
                rows += ["        " + " ".join(numbers[i:i + 10]) for i in range(0, len(numbers), 10)]
        out += ["static const short %s_lines[] = {" % name] + rows + ["    LAST };"]
    with open(sys.argv[1], "w", newline="\n") as f:
        f.write("\n".join(out) + "\n")


main()
