#!/usr/bin/env python3
"""The drawings of the article on small networks: 768 wide, no letter under 24, one form for screen and phone. The curves come from data/; the other numbers
stand in the article's text. One colour means one thing throughout: green the 48K, amber Willi, blue the positions a network was taught; ink is everything else.
Filled means above zero, awake or ahead; hollow means below zero, silent or not ahead. So the drawings can be read without colour too."""
import csv, json, math, pathlib, pieces
D = pathlib.Path(__file__).resolve().parent.parent
INK, MUTE, CREAM, LINE, SAND, WHITE = "#1C1B18", "#5A5548", "#F4F0E9", "#D5D0C0", "#DDD6C6", "#FFFFFF"
ZX, WI, TAUGHT = "#147A50", "#C27A00", "#2F62B5"; ZX2, WI2 = "#A9CDBB", "#EBCB92"
T = lambda n: f"{n:,}"
mn = lambda v: str(v).replace("-", "−")
sg = lambda v, d=0: f"{v:+.{d}f}".replace("-", "−")

def text(x, y, s, size=25, fill=INK, weight=400, anchor="start"):
    s = str(s).replace("&", "&amp;").replace("<", "&lt;")
    return f'<text x="{x:.1f}" y="{y:.1f}" font-family="IBM Plex Sans, sans-serif" font-size="{size}" font-weight="{weight}" fill="{fill}" text-anchor="{anchor}">{s}</text>'
def rect(x, y, w, h, fill, stroke="none", r=0, sw=2): return f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{r}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>'
def line(x1, y1, x2, y2, c=LINE, w=2, dash=""): return f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{c}" stroke-width="{w}"' + (f' stroke-dasharray="{dash}"' if dash else "") + "/>"
def dot(x, y, r, c, hollow=False): return f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r}" fill="{CREAM if hollow else c}" stroke="{c if hollow else CREAM}" stroke-width="{4 if hollow else 2}"/>'
def poly(p, c, w=4, dash=""): return f'<polyline points="{" ".join(f"{x:.1f},{y:.1f}" for x, y in p)}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linejoin="round"' + (f' stroke-dasharray="{dash}"' if dash else "") + "/>"
def area(p, c): return f'<polygon points="{" ".join(f"{x:.1f},{y:.1f}" for x, y in p)}" fill="{c}"/>'
def arrow(x1, y1, x2, y2, c=INK, w=3):
    a = math.atan2(y2 - y1, x2 - x1); tip = " ".join(f"{x2 - 17 * math.cos(a + d):.1f},{y2 - 17 * math.sin(a + d):.1f}" for d in (-.42, .42))
    return line(x1, y1, x2 - 12 * math.cos(a), y2 - 12 * math.sin(a), c, w) + f'<polygon points="{x2:.1f},{y2:.1f} {tip}" fill="{c}"/>'
def head(a, *b): return [text(24, 50, a, 33, INK, 700)] + [text(24, 88 + 31 * k, s, 24, MUTE) for k, s in enumerate(b)]
def save(n, h, o): (D / f"figures/{n}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="768" height="{h:.0f}" viewBox="0 0 768 {h:.0f}"><rect width="768" height="{h:.0f}" fill="{CREAM}"/>{"".join(o)}</svg>\n')
def margin(f, y, m, a, b, c, hollow=False): return [line(f(a), y, f(b), y, c, 4), line(f(a), y - 11, f(a), y + 11, c, 4), line(f(b), y - 11, f(b), y + 11, c, 4), dot(f(m), y, 10, c, hollow)]
def box(x, y, w, h, a, *b, fill=WHITE, c=INK, edge=INK): return [rect(x, y, w, h, fill, edge, 6), text(x + w / 2, y + 38, a, 27, c, 700, "middle")] + [text(x + w / 2, y + 70 + 30 * k, s, 24, c if fill == INK else MUTE, 400, "middle") for k, s in enumerate(b)]
def sq(name): return ord(name[0]) - 97, int(name[1]) - 1
def board(men, x0, y0, s, mark=(), ghost=()):
    """men: square -> letter; squares in mark get a frame, a man on a square in ghost is drawn pale"""
    o = [rect(x0 + f * s, y0 + (7 - r) * s, s, s, pieces.LIGHT if (f + r) % 2 else pieces.DARK) for f in range(8) for r in range(8)]
    for q, p in men.items():
        f, r = sq(q); g = pieces.piece(p.lower(), p.isupper(), x0 + f * s, y0 + (7 - r) * s, s); o.append(f'<g opacity=".32">{g}</g>' if q in ghost else g)
    for q in mark: f, r = sq(q); o.append(rect(x0 + f * s + 2, y0 + (7 - r) * s + 2, s - 4, s - 4, "none", INK, 0, 5))
    return o + [text(x0 + (k + .5) * s, y0 + 8 * s + 27, "abcdefgh"[k], 24, MUTE, 400, "middle") for k in range(8)] + [text(x0 - 16, y0 + (7.5 - k) * s + 9, k + 1, 24, MUTE, 400, "middle") for k in range(8)]

MEN = {"g1": "K", "g2": "P", "h2": "P", "h5": "R", "a6": "r", "g6": "k", "a7": "p", "g7": "p"}
START = (18, -11, 11, 11, 3, -23, 2, -4, -5, 18, 3, 13, -9, 9, 17, 8)
ROWS = (("king g1", (-10, -1, 2, -1, -4, -10, -6, -2, -4, -2, -4, -2, 6, -1, -3, -1)), ("pawn g2", (9, 1, 1, -1, 1, -3, -1, 1, -15, -1, 1, -1, 13, 1, -2, 3)),
        ("pawn h2", (12, -1, 4, 5, 3, 4, 3, 2, -6, -2, 2, 1, 11, 3, -2, 3)), ("rook h5", (-1, -10, -3, 9, 3, 8, 10, 7, -4, 0, -3, 10, 7, 8, 11, 11)),
        ("rook a6", (-8, 16, 1, -6, -5, -1, 0, -1, -7, 8, -10, -6, -3, -6, -4, -15)), ("king g6", (-6, -5, -1, -3, -4, -8, -6, -2, -6, -5, -2, -1, -12, -3, -2, -3)),
        ("pawn a7", (-3, 5, 3, 4, -2, -1, 2, 5, 1, 0, -1, -6, -3, 6, -6, 1)), ("pawn g7", (-8, 0, 0, 1, 3, -1, -9, 3, -4, -2, 10, -4, -2, -3, -3, -2)))
SUMS = (3, -6, 18, 19, -2, -35, -5, 9, -50, 14, -4, 4, 8, 14, 6, 5); TERM = (0, 0, -10, 11, 0, 0, 0, 2, 0, 6, 0, 0, 2, 6, -1, 1)
PROD = (0, 0, 0, 0, 0, 1, 1, 1, 2, 2, 3, 4, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 17, 18, 19, 21, 22, 25, 26, 28, 30, 32, 33, 35, 37, 39, 41, 43, 46, 48, 52, 51, 55, 56, 60, 62, 63)
assert all(START[k] + sum(r[k] for _, r in ROWS) == SUMS[k] for k in range(16)); assert all(abs(t) == PROD[min(48, max(0, s))] for s, t in zip(SUMS, TERM)) and sum(TERM) == 17
assert [k + 1 for k in range(16) if TERM[k] < 0] == [3, 15]

def leaves():
    o = head("The network speaks only at the ends", "Invented values, in hundredths of a pawn")
    L = [(110, 40), (250, -35), (390, 15), (530, -5), (670, 60)]; M = [(180, 0, 1, -35), (460, 2, 3, -5), (670, 4, 4, 60)]
    o += [rect(300, 118, 168, 56, INK, r=6), text(384, 155, "position", 25, CREAM, 600, "middle"), text(24, 152, "White moves", 24, MUTE), text(24, 352, "Black", 24, MUTE)]
    for k, (x, a, b, v) in enumerate(M):
        o += [arrow(384, 176, x, 256, INK, 6 if k == 2 else 2), rect(x - 40, 258, 80, 50, WHITE, INK, 6, 6 if k == 2 else 2), text(x, 292, mn(v), 26, INK, 600, "middle")]
        for j in sorted({a, b}): o.append(arrow(x, 310, L[j][0], 388, INK, 6 if L[j][1] == v else 2))
    for x, v in L: o += [rect(x - 46, 390, 92, 62, SAND, INK, 6), text(x, 430, mn(v), 28, INK, 700, "middle")]
    o += [text(384, 496, "Here the network is asked.", 27, INK, 700, "middle"), text(384, 532, "Black picks the smaller value, White the largest of those.", 24, MUTE, 400, "middle")]
    save("01-leaves", 560, o)

def views():
    o = head("Each side looks at the board as its own", "White to move. Match 1340, game 343, before move 35"); s = 46; x = 200
    o += board(MEN, x, 116, s, mark=("h5",)) + [text(x + 8 * s + 20, 116 + 3.6 * s, "this rook", 25, INK, 700)]
    y = 604; s = 42
    o += [text(48, y - 60, "as White looks", 27, INK, 700), text(424, y - 60, "as Black looks", 27, INK, 700), text(48, y - 26, "turned left to right", 24, MUTE), text(424, y - 26, "upside down, then", 24, MUTE), text(424, y + 2, "left to right", 24, MUTE)]
    y += 18
    w = {chr(201 - ord(q[0])) + q[1]: p for q, p in MEN.items()}; b = {chr(201 - ord(q[0])) + str(9 - int(q[1])): p for q, p in MEN.items()}
    for x, m, a, z in ((48, w, "h5", "a5"), (424, b, "h4", "a4")):
        m = dict(m); m[a] = "R"; o += board(m, x, y, s, mark=(z,), ghost=(a,)); r = int(z[1]); yy = y + (8.5 - r) * s; o.append(arrow(x + 7 * s, yy, x + 1.15 * s, yy, INK, 6))
    y += 8 * s + 66
    o += [text(48, y, "“my rook on a5”", 26, INK, 700), text(424, y, "“their rook on a4”", 26, INK, 700), text(24, y + 48, "Left to right only when the looking side's king stands on", 24, MUTE), text(24, y + 79, "the files e to h. So that king is always on a to d.", 24, MUTE)]
    save("02-views", y + 104, o)

def pick():
    o = head("One man on one square picks one row", "White's view: “my rook on a5”"); s = 58; x = lambda k: 36 + k * s; k0 = 3; q0 = 32
    for k in range(12): o += [rect(x(k), 146, s, 64, pieces.LIGHT if k % 2 else pieces.DARK), pieces.piece("pnbrqk"[k % 6], k < 6, x(k) + 1, 149, 56)]
    o += [rect(x(k0) + 2, 148, s - 4, 60, "none", INK, 0, 6), text(x(0), 136, "my six kinds of men", 24, INK, 600), text(x(6) + 6, 136, "their six", 24, INK, 600), line(x(6), 118, x(6), 214, INK, 3), text(744, 246, "3 kinds stand before the rook", 24, MUTE, 400, "end")]
    o += [arrow(x(k0) + s / 2, 214, x(k0) + s / 2, 270, INK, 6)] + board({"a5": "R"}, 60, 276, 38, mark=("a5",))
    o += [text(410, 330, "Each kind has 64 rows,", 25), text(410, 362, "one for each square.", 25), text(410, 410, "a5 is square 33,", 25), text(410, 442, "from a1, rank by rank.", 25), text(410, 508, "3 × 64 + 33 = 225", 30, INK, 700)]
    assert k0 * 64 + q0 + 1 == 225; o += [arrow(215, 612, 215, 654, INK, 6), text(24, 690, "row 225 of 768: 16 weights", 27, INK, 700)]
    for k, v in enumerate(ROWS[3][1]): o += [rect(24 + k * 45, 706, 42, 48, ZX if v > 0 else CREAM, "none" if v > 0 else MUTE), text(45 + k * 45, 739, mn(v), 24, WHITE if v > 0 else INK, 600, "middle")]
    o += [text(24, 800, "Eight men stand on the board, so eight rows are picked.", 25)]
    save("03-pick", 826, o)

def rows():
    o = head("Every man brings a row of 16 numbers", "White's view of the position in Fig. 2.", "Added up column by column, they give 16 sums."); x0, w0, w, h = 158, 66, 35.6, 46; X = lambda k: x0 if k == 0 else x0 + w0 + (k - 1) * w
    def strip(y, name, r, total=False):
        big = max(abs(v) for v in SUMS) if total else 18; q = [text(24, y + 32, name, 25, INK, 700 if total else 400)]
        for k, v in enumerate(r):
            t = min(1, abs(v) / big); a = .16 + .84 * t; ww = (w0 if k == 0 else w) - 3
            q += [rect(X(k), y, ww, h - 5, WHITE)]
            if k == 0: q += [rect(X(k), y, ww, h - 5, SAND if not total else INK), text(X(k) + ww / 2, y + 30, mn(v), 25, INK if not total else CREAM, 700, "middle")]; continue
            hh = (h - 9) * max(.1, math.sqrt(t)) if v else 0
            q.append(rect(X(k) + 5, y + h - 7 - hh, ww - 10, hh, ZX) if v > 0 else rect(X(k) + 6.5, y + h - 8.5 - max(hh - 3, 2), ww - 13, max(hh - 3, 2), WHITE, MUTE, 0, 3) if v < 0 else line(X(k) + 8, y + h / 2, X(k) + ww - 8, y + h / 2, LINE, 3))
        return q
    y = 156; o += strip(y, "start", START); y += h + 10
    for i, (n, r) in enumerate(ROWS): o += strip(y, n, r); y += h
    o += [line(24, y + 6, 755, y + 6, INK, 3)]; y += 16; o += strip(y, "16 sums", SUMS, True); y += h + 40
    o += [text(24, y, "First column: 18 − 10 + 9 + 12 − 1 − 8 − 6 − 3 − 8 = 3", 25, INK, 700), rect(24, y + 24, 16, 26, ZX), text(52, y + 46, "above zero", 24), rect(213.5, y + 25.5, 13, 23, WHITE, MUTE, 0, 3), text(240, y + 46, "below zero; the taller, the larger", 24), text(24, y + 82, "The bars of the 16 sums are drawn to a smaller scale.", 24, MUTE)]
    save("04-rows", y + 108, o)

def clip():
    o = head("A sum counts only between 0 and 48", "One table: the sum goes in, what it is worth comes out"); X = lambda v: 100 + (v + 30) * 6.1; Y = lambda p: 480 - p * 5.1
    o += [rect(X(-30), Y(68), X(0) - X(-30), Y(0) - Y(68), SAND), text(X(-15), Y(36), "silent:", 25, INK, 700, "middle"), text(X(-15), Y(36) + 32, "below 0", 24, MUTE, 400, "middle")]
    for p in (0, 20, 40, 60): o += [line(X(0), Y(p), X(75), Y(p)), text(90, Y(p) + 8, p, 24, MUTE, 400, "end")]
    for v in (-30, 0, 24, 48, 72): o += [text(X(v), Y(0) + 34, mn(v), 24, MUTE, 400, "middle"), line(X(v), Y(0), X(v), Y(0) + 8, INK)]
    o += [line(X(-30), Y(0), X(75), Y(0), INK, 2), poly([(X(-30), Y(0)), (X(0), Y(0))] + [(X(v), Y(p)) for v, p in enumerate(PROD)] + [(X(75), Y(63))], ZX, 6)]
    for v, dx, dy, an in ((5, -10, -18, "end"), (14, 20, 12, "start"), (24, 20, 14, "start"), (48, -10, -18, "end")): o += [dot(X(v), Y(PROD[v]), 10, ZX), text(X(v) + dx, Y(PROD[v]) + dy, f"{v} → {PROD[v]}", 26, INK, 700, an)]
    o += [text(X(62), Y(63) + 36, "never more", 24, MUTE, 400, "middle"), text(X(22), Y(0) + 74, "the sum", 25, INK, 600, "middle"), text(24, 612, "Small sums count for little, large ones for much.", 25)]
    save("05-clip", 640, o)

def number():
    o = head("Sixteen sums become one number", "White's view of the position in Fig. 2"); X = lambda k: 32 + k * 45; y1 = 262; f = lambda v: y1 - v * 2.5
    o += [rect(24, f(48), 724, 48 * 2.5, SAND), text(740, f(48) + 26, "between 0 and 48 a sum speaks", 24, MUTE, 400, "end")]
    for k, v in enumerate(SUMS):
        h = abs(v) * 2.5; o += [rect(X(k), f(v), 32, h, ZX) if v > 0 else rect(X(k) + 1.5, y1, 29, h, CREAM, MUTE, 0, 3), text(X(k) + 16, f(v) - 8 if v > 0 else f(v) + 27, mn(v), 24, INK if v > 0 else MUTE, 600, "middle")]
    o += [line(24, y1, 748, y1, INK, 3), text(24, 460, "after the clip and the table", 25, INK, 700), text(24, 570, "Bar below: this sum counts against the side that looks.", 24, MUTE)]
    for k, v in enumerate(TERM): o += [rect(X(k) - 5.5, 476, 43, 44, ZX if v > 0 else CREAM, "none" if v > 0 else INK if v < 0 else LINE), text(X(k) + 16, 507, mn(v), 24, WHITE if v > 0 else INK if v < 0 else MUTE, 700 if v else 400, "middle")]
    for k in (2, 5, 8, 11, 14): o.append(rect(X(k) + 6, 530, 20, 5, INK))
    o += box(24, 606, 210, 88, "17", "White's view") + box(276, 606, 210, 88, "35", "Black's view") + box(538, 606, 206, 88, "−18", "difference") + [text(255, 662, "−", 34, INK, 700, "middle"), text(512, 662, "=", 34, INK, 700, "middle")]
    o += [arrow(641, 696, 641, 740)] + box(538, 742, 206, 88, "−33.75", "× 30 / 16") + [arrow(536, 786, 490, 786)] + box(276, 742, 210, 88, "−34", "rounded down") + [arrow(274, 786, 238, 786)] + box(24, 742, 210, 88, "−26", "+ 8 for the move", fill=INK, c=CREAM)
    o += [text(24, 874, "White stands a quarter of a pawn worse.", 27, INK, 700)]
    save("06-number", 902, o)

def move():
    o = head("One move changes only two rows", "The rook goes from h5 to c5: the first eight of White's sums")
    R = (("before", SUMS[:8], SAND, "", 400), ("rook h5", ROWS[3][1][:8], WHITE, "−", 400), ("rook c5", (0, -9, -8, 8, 5, 3, 6, 5), WHITE, "+", 400), ("after", (4, -5, 13, 18, 0, -40, -9, 7), SAND, "=", 700))
    for a, b, c, d in zip(*(r[1] for r in R)): assert a - b + c == d
    for k, (n, row, fill, s, wt) in enumerate(R):
        y = 116 + 64 * k; o += [text(24, y + 34, n, 25, INK, 600), text(150, y + 36, s, 32, INK, 700, "middle")]
        for i, v in enumerate(row): o += [rect(172 + i * 72, y, 66, 50, fill, LINE), text(205 + i * 72, y + 34, mn(v), 26, INK, wt, "middle")]
    o += [text(24, 418, "The other seven men cost nothing.", 27, INK, 700)]
    save("07-move", 446, o)

def networks():
    o = head("One plan, two widths", "Each dot is a sum, each sum is one byte")
    for x, name, n, out, c in ((24, "ZX Spectrum 48K", 16, "one shared table", ZX), (396, "Willi V, Amiga 500", 96, "a table for each sum", WI)):
        w = 348; o += [text(x + w / 2, 136, name, 28, INK, 700, "middle"), rect(x, 152, w, 62, SAND, r=6), text(x + w / 2, 191, "768 questions: man, square", 25, INK, 600, "middle")]
        for v, lab in ((0, "White's view"), (1, "Black's view")):
            y = 244 + v * 196; o += [rect(x, y, w, 176, WHITE, LINE, 6), text(x + 14, y + 32, f"{lab}: {n} sums", 24, INK, 600)] + [dot(x + 24 + (i % 16) * 20, y + 58 + (i // 16) * 20, 8, c) for i in range(n)]
        o += [arrow(x + w / 2, 216, x + w / 2, 242), arrow(x + w / 2, 618, x + w / 2, 650), rect(x, 652, w, 62, SAND, r=6), text(x + w / 2, 691, "clip, " + out, 24, INK, 600, "middle"),
              arrow(x + w / 2, 716, x + w / 2, 748), rect(x, 750, w, 56, INK, r=6), text(x + w / 2, 787, "one number", 26, CREAM, 600, "middle"), text(x + w / 2, 844, f"{T(768 * n)} weights", 27, INK, 700, "middle")]
    save("08-networks", 870, o)

def clocks():
    o = head("The Amiga needs 38 cycles, not 73", "Clock cycles for one sum of one view, on average"); y = 116
    for n, tot, c, c2, ps in (("Spectrum", 73, ZX, ZX2, (40, 33)), ("Amiga", 38, WI, WI2, (13, 25))):
        x = 168; o.append(text(24, y + 38, n, 27, INK, 700))
        for v, cc, lab in ((ps[0], c, "add"), (ps[1], c2, "look up")): o += [rect(x, y, v * 6.8 - 3, 56, cc), text(x + v * 3.4, y + 37, f"{lab} {v}", 25, INK if cc in (c2, WI) else WHITE, 700, "middle")]; x += v * 6.8
        o.append(text(x + 14, y + 38, tot, 29, INK, 700)); y += 78
    y += 50; o += [text(24, y, "On the 48K the network takes a fifth", 33, INK, 700), text(24, y + 38, "14,284 cycles for each position of the search", 24, MUTE)]; y += 64; a = 2829 * 720 / 14284
    o += [rect(24, y, a - 3, 74, ZX), text(24 + a / 2, y + 47, "2,829", 27, WHITE, 700, "middle"), rect(24 + a, y, 720 - a, 74, SAND), text(24 + a + (720 - a) / 2, y + 47, "moves, captures, checks, memory", 25, INK, 600, "middle"), text(24, y + 108, "the network", 25, INK, 600)]
    save("09-clocks", y + 134, o)

def width():
    o = head("Each widening of Willi brings less", "Elo gained at equal time, self-play; bars: what chance leaves open"); f = lambda v: 210 + v * 4.6; R = (("16 to 32", 88, 74, 103, 1216), ("32 to 64", 50, 38, 63, 2432), ("64 to 96", 22, 15, 29, 2432))
    for t in (0, 25, 50, 75, 100): o += [line(f(t), 112, f(t), 366, INK if t == 0 else LINE, 3 if t == 0 else 2), text(f(t), 398, sg(t) if t else "0", 24, MUTE, 400, "middle")]
    for k, (n, m, a, b, c) in enumerate(R): o += [text(24, 160 + 80 * k, n + " sums", 26, INK, 600)] + margin(f, 152 + 80 * k, m, a, b, WI) + [text(f(m), 193 + 80 * k, sg(m), 26, INK, 700, "middle")]
    o += [text(24, 470, "Elo for each 1,000 clock cycles", 33, INK, 700), text(24, 508, "at the right: extra cycles each time the network is asked, at most", 24, MUTE)]
    for k, (n, m, a, b, c) in enumerate(R): v = m / c * 1000; o += [text(24, 566 + 62 * k, n, 26, INK, 600), rect(170, 536 + 62 * k, v * 5, 44, WI), text(182 + v * 5, 567 + 62 * k, f"{v:.0f}", 27, INK, 700), text(744, 567 + 62 * k, f"{T(c)} cycles", 24, MUTE, 400, "end")]
    save("10-width", 734, o)

def target():
    o = head("Every lesson has a position and an answer", "Where the lessons of the two networks come from")
    for x, n, c, g, num, t1, t2, a, b in ((24, "Spectrum 48K", ZX, ("83.2 % own programs' games", "7.6 % games with others", "7.2 % 1 or 2 moves off a game", "2.1 % the 128K's search"), "8,281,646", "Stockfish 19 and", "Rebel 17", "0.9", "0.1"), (396, "Willi V", WI, ("all from games of", "Simon and Willi, each", "against itself"), "12,451,976", "Stockfish 19", "", "0.8", "0.2")):
        m = x + 174; o += [text(m, 136, n, 28, INK, 700, "middle"), line(x, 150, x + 348, 150, c, 6)] + box(x, 166, 348, 178, "Positions", *g)
        o += [arrow(m, 346, m, 376)] + box(x, 378, 348, 118, "Quiet ones", "no capture due, no check", num + " taught") + [arrow(x + 114, 498, x + 114, 534), arrow(x + 293, 498, x + 293, 534)]
        o += [rect(x, 536, 228, 118, WHITE, INK, 6), text(x + 114, 572, "Teacher", 27, INK, 700, "middle"), text(x + 114, 606, t1, 24, MUTE, 400, "middle"), text(x + 114, 636, t2, 24, MUTE, 400, "middle"), rect(x + 238, 536, 110, 118, WHITE, INK, 6), text(x + 293, 572, "Result", 27, INK, 700, "middle"), text(x + 293, 606, "of the", 24, MUTE, 400, "middle"), text(x + 293, 636, "game", 24, MUTE, 400, "middle")]
        o += [arrow(x + 114, 656, x + 114, 730), arrow(x + 293, 656, x + 293, 730), text(x + 132, 702, "× " + a, 26, INK, 700), text(x + 276, 702, "× " + b, 26, INK, 700, "end")]
        o += box(x, 732, 348, 88, "The answer", "a target, 0 to 1", fill=INK, c=CREAM)
    save("11-target", 844, o)

def chance():
    S = 159.6; g = lambda v: 1 / (1 + math.exp(-v / S)); assert round(g(-34), 3) == .447
    o = head("The gap on this curve is the error", "From hundredths of a pawn to a predicted score, S = 159.6")
    X = lambda v: 384 + v * .52; Y = lambda p: 400 - p * 270
    for p, l in ((0, "0"), (.5, "½"), (1, "1")): o += [line(72, Y(p), 696, Y(p)), text(58, Y(p) + 8, l, 24, MUTE, 400, "end")]
    for v in (-600, 0, 600): o.append(text(X(v), 434, sg(v) if v else "0", 24, MUTE, 400, "middle"))
    o += [poly([(X(v), Y(g(v))) for v in range(-600, 601, 10)], INK, 5), text(X(330), Y(.70), "a pawn more", 24, MUTE), text(X(330), Y(.60), "matters little here", 24, MUTE), rect(X(-80), Y(.62), 120 * .52, Y(.36) - Y(.62), "none", INK, 0, 4)]
    x = lambda v: 420 + (v + 17) * 5.4; y = lambda p: 660 - (p - .475) * 2300
    o += [line(X(-80), Y(.36), 90, 520, MUTE, 2, "6 6"), line(X(40), Y(.36), 726, 520, MUTE, 2, "6 6"), rect(90, 520, 636, 250, WHITE, INK, 0, 3)]
    o += [poly([(x(v), y(g(v))) for v in range(-46, 23, 2)], INK, 5), line(x(-34), y(g(-34)), x(-34), y(.5), INK, 6, "4 5"), line(x(-34), y(.5), x(0), y(.5), LINE, 3), dot(x(-34), y(g(-34)), 11, ZX), dot(x(0), y(.5), 11, INK, True),
          text(x(-34) + 22, y(g(-34)) + 26, "network: −34 → 0.447", 25, INK, 700), text(x(0) + 18, y(.5) + 34, "teacher:", 25, INK, 700), text(x(0) + 18, y(.5) + 64, "0 → 0.5", 25, INK, 700), text(x(-34) - 16, (y(.5) + y(.447)) / 2 + 9, "gap 0.053", 26, INK, 700, "end"),
          text(24, 818, "The error is the gap times itself: 0.0028. The training", 25), text(24, 850, "makes the mean of all these errors small.", 25)]
    save("12-chance", 876, o)

def loop():
    o = head("Training is one small round, repeated", "For the 48K's network about 97,000 rounds, in 16 minutes")
    o += box(24, 124, 330, 122, "1. Take", "16,384 positions", "with known targets") + box(414, 124, 330, 122, "2. Ask", "the network says", "a score for each") + box(414, 330, 330, 122, "3. Compare", "how large is the error,", "which weight made it?") + box(24, 330, 330, 122, "4. Nudge", "every weight goes a tiny", "step the better way", fill=INK, c=CREAM)
    o += [arrow(356, 185, 412, 185, INK, 6), arrow(579, 248, 579, 328, INK, 6), arrow(412, 391, 356, 391, INK, 6), arrow(189, 328, 189, 248, INK, 6)]
    save("13-loop", 480, o)

def curve():
    o = head("The error falls, then hardly moves", "Error in thousandths, after each pass"); y0 = 132
    def panel(title, tr, va, y0, lo, hi, ticks, xt, xs, la, lb, marks=()):
        n = len(tr); X = lambda e: 104 + (e - 1) * 600 / (n - 1); Y = lambda v: y0 + 40 + (hi - v) * 260 / (hi - lo); q = [text(24, y0 + 8, title, 27, INK, 700)]
        for t in ticks: q += [line(104, Y(t), 704, Y(t)), text(94, Y(t) + 8, f"{t * 1000:g}", 24, MUTE, 400, "end")]
        for e in xs: q.append(text(X(e), y0 + 334, e, 24, MUTE, 400, "middle"))
        cl = lambda s: [(X(i + 1), Y(v)) for i, v in enumerate(s) if v <= hi]
        for at, lab in marks: q += [line(X(at + .5), y0 + 40, X(at + .5), y0 + 300, INK, 2, "7 6"), text(X(at + .5) - 10, y0 + 66, lab, 24, INK, 400, "end")]
        return q + [poly(cl(tr), TAUGHT, 4, "12 5"), poly(cl(va), INK, 4), text(la[0], y0 + la[1], "kept apart", 25, INK, 700, "end"), text(lb[0], y0 + lb[1], "taught", 25, TAUGHT, 700, "end"), text(404, y0 + 366, xt, 24, MUTE, 400, "middle")]
    k = [l.split() for l in open(D / "data/curve-first.txt")]; tr = [float(l[5]) for l in k]; va = [float(l[7]) for l in k]; lo, hi = min(tr) - .0006, .0265
    o += panel("The example of part 11, 16 sums", tr, va, y0, lo, hi, [t / 1000 for t in range(0, 200, 3) if lo < t / 1000 < hi], "passes over all taught positions", [1] + list(range(10, len(tr) + 1, 10)), (704, 222), (400, 305))
    r = list(csv.DictReader(open(D / "data/curve-willi-v.tsv"), delimiter="\t")); tr = [float(x["error_taught"]) for x in r]; va = [float(x["error_kept_apart"]) for x in r]
    o += panel("Willi, 96 sums", tr, va, y0 + 412, .0122, .0162, (.0125, .0135, .0145, .0155), "passes", (1, 40, 80, 120, 160, 192), (500, 200), (330, 304), ((160, "rounding costs a little"),))
    save("14-curves", y0 + 412 + 392, o)

def ring():
    cx, cy, r = 384, 320, 160; at = lambda v, q=r: (cx + q * math.sin(math.pi * v / 128), cy - q * math.cos(math.pi * v / 128))
    o = head("One step too far, and a win looks lost", "A byte is a ring of 256 values") + [f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="{SAND}" stroke-width="26"/>']
    for v in range(-128, 128, 8): (a, b), (c, d) = at(v, r - 13), at(v, r + 13); o.append(line(a, b, c, d, CREAM, 3))
    (a, b), (c, d) = at(119), at(-119)
    o += [text(cx, cy - r - 24, "0", 26, INK, 600, "middle"), text(cx + r + 26, cy + 9, "64", 26, INK, 600), text(cx - r - 26, cy + 9, "−64", 26, INK, 600, "end"), dot(a, b, 14, INK), dot(c, d, 13, INK, True), text(a + 24, b + 40, "127", 29, INK, 700), text(c - 24, d + 40, "−128", 29, INK, 700, "end"),
          arrow(a - 16, b + 4, c + 18, d + 4, INK, 5), text(cx, cy - 8, "127 + 1", 34, INK, 700, "middle"), text(cx, cy + 34, "becomes −128", 28, INK, 400, "middle")]
    f = lambda v: 500 + v * 1.75; y = 612; o += [text(24, y - 40, "How far the 48K's sums reach", 28, INK, 700)]
    o += [line(f(-128), y - 22, f(-128), y + 278, INK, 5), line(f(127), y - 22, f(127), y + 278, INK, 5), line(f(0), y - 22, f(0), y + 278, LINE, 3)]
    for n, a, b in (("from games", -84, 74), ("2 queens, one side", -115, 102), ("3 queens, one side", -117, 106), ("2 queens each", -115, 104), ("5 queens, one side", -105, 116), ("a whole army", -112, 116)): o += [text(24, y + 9, n, 25, INK, 600), rect(f(a), y - 14, f(b) - f(a), 28, ZX)]; y += 50
    o += [text(f(-128), y + 14, "−128", 24, INK, 700, "middle"), text(f(127), y + 14, "127", 24, INK, 700, "middle"), text(f(0), y + 14, "0", 24, MUTE, 400, "middle")]
    o += [text(24, y + 72, "This network stays inside on these boards. An earlier one,", 24), text(24, y + 103, "for the Amiga, left its byte on 2,884 of 3,000 boards with", 24), text(24, y + 134, "five queens on one side.", 24)]
    save("15-ring", y + 158, o)

def vanish():
    o = head("Rounding can swallow a small change", "Every weight of the 48K's network is to grow by 3 per cent."); f = lambda v: 24 + v * 6.4
    for k, (n, v, s) in enumerate((("each weight to the nearest whole number", 29, "253 of 12,288 weights move"), ("what rounding cuts off is passed on to the next weight", 102, "2,044 weights move"))):
        y = 146 + k * 150; o += [text(24, y, n, 26, INK, 700), rect(24, y + 16, 640, 54, SAND), rect(24, y + 16, v * 6.4, 54, ZX), text(24 + min(v, 98) * 6.4 - 14, y + 53, f"{v} %", 28, WHITE, 700, "end"), text(24, y + 102, s, 24, MUTE)]
    o += [line(f(100), 152, f(100), 224, INK, 4, "9 6"), line(f(100), 302, f(100), 374, INK, 4, "9 6"), text(744, 418, "the 3 per cent asked for", 25, INK, 700, "end")]
    save("16-vanish", 442, o)

def bells():
    o = head("1,000 games can hardly show 5 Elo", "Where the results of many such matches would fall"); X = lambda e: 356 + e * 10.6; s1 = 18 / 1.96
    for k, (n, s, share, w) in enumerate(((1000, s1, "8 of 100", ""), (26000, s1 / math.sqrt(26), "8 of 10", ""))):
        y = 366 + k * 330; H = 190; g = lambda e, m: math.exp(-((e - m) / s) ** 2 / 2); E = [e / 10 for e in range(-300, 351)]; m = 1.96 * s; Yy = lambda v: y - v * H
        o += [text(24, y - 226, f"{T(n)} games", 28, INK, 700), area([(X(m), y)] + [(X(e), Yy(g(e, 5))) for e in E if e >= m and g(e, 5) > .002] + [(X(max(m, 5 + 3.5 * s)), y)], INK), poly([(X(e), Yy(g(e, 0))) for e in E], MUTE, 4, "9 6"), poly([(X(e), Yy(g(e, 5))) for e in E], INK, 5), line(24, y, 744, y, INK, 2)]
        for t in (-20, -10, 0, 10, 20): o.append(text(X(t), y + 32, sg(t) if t else "0", 24, MUTE, 400, "middle"))
        o += [line(X(m), y - H - 12, X(m), y, INK, 2, "4 5")]
        o += ([text(X(-9), Yy(.86), "no gain", 25, MUTE, 700, "end"), text(X(18.5), Yy(.86), "5 Elo better", 25, INK, 700)] if k == 0 else [text(X(-4), Yy(.86), "no gain", 25, MUTE, 700, "end"), text(X(10), Yy(.86), "5 Elo better", 25, INK, 700)])
        o += [text(744, y - 92, "gain shown in", 24, INK, 600, "end"), text(744, y - 62, share, 24, INK, 600, "end")]
    o.append(text(384, 366 + 330 + 70, "measured Elo", 25, INK, 600, "middle"))
    save("17-bells", 366 + 330 + 94, o)

def error():
    o = head("Four times the games, half the margin", "How far chance can move a match in self-play, in Elo"); X = lambda n: 90 + (math.log10(n) - 2) * 190; Y = lambda v: 130 + (math.log10(80) - math.log10(v)) * 330
    for n in (100, 1000, 10000, 100000): o += [line(X(n), 130, X(n), Y(1.2)), text(X(n), Y(1.2) + 34, T(n), 24, MUTE, 400, "middle")]
    for v in (2, 5, 10, 20, 50): o += [line(90, Y(v), 720, Y(v)), text(80, Y(v) + 8, v, 24, MUTE, 400, "end")]
    k = 18 * math.sqrt(1000); o += [poly([(X(n), Y(k / math.sqrt(n))) for n in (100, 200000)], INK, 5)]
    for n, v, l in ((1000, 18, "1,000 games: 18"), (4000, 9, "4,000: 9"), (16000, 4.6, "16,000: 4.6")): o += [dot(X(n), Y(v), 11, INK), text(X(n) + (20 if n < 9999 else -18), Y(v) + (-8 if n < 9999 else 38), l, 26, INK, 700, "start" if n < 9999 else "end")]
    o += [line(90, Y(5), 720, Y(5), INK, 4, "9 7"), text(100, Y(5) - 14, "a gain of 5 Elo", 25, INK, 600), text(405, Y(1.2) + 72, "games", 25, INK, 600, "middle"), text(24, Y(1.2) + 116, "Where the lines cross, a gain of 5 Elo is shown in half of", 25), text(24, Y(1.2) + 148, "the matches. For 8 in 10 it takes 26,000 games.", 25)]
    save("18-games", Y(1.2) + 172, o)

def twins():
    """how one could compare what arrives outside: the question only, no result"""
    o = head("How to ask whether a network's") + [text(24, 90, "gain travels less well", 33, INK, 700), text(24, 128, "What one fair comparison looks like", 24, MUTE)]
    o += [rect(234, 152, 300, 58, SAND, INK, 6), text(384, 190, "one parent program", 26, INK, 700, "middle"), arrow(300, 212, 210, 258), arrow(468, 212, 558, 258)]
    o += box(24, 262, 320, 88, "Version A", "with a new network") + box(424, 262, 320, 88, "Version B", "with more thinking time") + [text(384, 318, "=", 40, INK, 700, "middle"), text(384, 384, "The time is chosen so that both gain", 25, INK, 700, "middle"), text(384, 414, "the same against the parent.", 25, INK, 700, "middle")]
    o += [arrow(110, 354, 110, 444), arrow(658, 354, 658, 444)] + box(24, 448, 720, 88, "The same outside programs", "from the same openings, both with both colours", fill=INK, c=CREAM)
    o.append(text(24, 588, "What arrives outside? Two possible outcomes", 28, INK, 700)); o.append(text(24, 620, "Invented heights", 24, MUTE)); base = 796
    for x, hA, a, b in ((24, 120, "Alike:", "no sign that networks|lose more"), (404, 62, "The network less:", "networks lose|something more")):
        o += [rect(x, 638, 340, 306, WHITE, LINE, 6), line(x + 60, base, x + 280, base, INK, 3), rect(x + 90, base - hA, 60, hA, INK), rect(x + 191.5, base - 118.5, 57, 117, WHITE, INK, 0, 3)]
        o += [text(x + 120, base + 30, "A", 26, INK, 700, "middle"), text(x + 220, base + 30, "B", 26, INK, 700, "middle"), text(x + 170, base + 70, a, 25, INK, 700, "middle"), *[text(x + 170, base + 102 + 30 * k, w, 25, INK, 400, "middle") for k, w in enumerate(b.split("|"))]]
    o.append(text(24, 982, "If the margin allows both, the question stays open.", 25, INK))
    save("19-twins", 1006, o)

def result():
    """the counted match, told twice: without and with the openings that had been seen before. data/result.json holds title and both rows once both readers agree; without it all stays empty."""
    p = D / "data/result.json"; R = json.loads(p.read_text()) if p.exists() else None; f = lambda v: 60 + (v - 40) * 32.4
    rows = R["rows"][1:] if R else [None]; o = head("RC3 took 56.8 of every 100 points", "Against Quirkafleeg ZX 48K v3.3, 3,000 games"); assert not R or f'{rows[0]["score"]:.1f}' == "56.8"
    o += [text(24, 146, "Points of RC3, per cent", 27, INK, 700), text(f(50) - 16, 184, "behind", 24, MUTE, 400, "end"), text(f(50) + 16, 184, "ahead", 24, MUTE), line(f(50), 164, f(50), 316, INK, 5), line(f(40), 304, f(60), 304, INK, 2)]
    for v in (40, 45, 50, 55, 60): o += [line(f(v), 296, f(v), 312, INK, 2), text(f(v), 344, v, 26, INK, 700 if v == 50 else 400, "middle")]
    o.append(text(24, 408, "The games: won, drawn, lost", 27, INK, 700))
    for k, r in enumerate(rows):
        y, b = 224 + 88 * k, 412 + 112 * k
        if not r: o += [f'<rect x="24" y="{b + 12}" width="720" height="56" fill="{WHITE}" stroke="{INK}" stroke-width="2" stroke-dasharray="10 8"/>', text(24, b, ("without the openings seen before", "with them")[k], 24)]; continue
        N = r["won"] + r["drawn"] + r["lost"]; assert abs((r["won"] + r["drawn"] / 2) / N * 100 - r["score"]) < .051 and r["low"] < r["score"] < r["high"] and r["low"] > 40 and r["high"] < 60
        o += [text(f(r["high"]) + 12, y + 41, f'{r["score"]:.1f}', 27, INK, 700)] + margin(f, y + 32, r["score"], r["low"], r["high"], ZX, not r["low"] > 50)
        x = 24.
        for n, c, t in (("won", ZX, CREAM), ("drawn", SAND, INK), ("lost", WHITE, INK)): w = r[n] / N * 720; o += [rect(x, b + 12, w, 56, c, INK), text(x + w / 2, b + 50, T(r[n]), 28, t, 700, "middle")]; x += w
    save("20-result", 506, o)

def chain():
    o = head("Five forms, and a check due on every step", "The same network from the trainer to the test games"); y = 122
    S = (("Fractions", "in the trainer", ("on real boards the sums hardly change",)), ("Whole numbers", "rounded", ("read back from the file: the same numbers", "many queens: no sum leaves its byte")), ("A file", "bytes", ("1,000 positions: the same value in both",)), ("The old machine", "assembler code", ("fixed depth: same moves, values and counts",)), ("The model", "a copy on a fast computer", ()))
    for a, b, c in S:
        dark = a == "The old machine"; o += [rect(24, y, 720, 66, INK if dark else WHITE, INK, 6), text(44, y + 43, a, 28, CREAM if dark else INK, 700), text(724, y + 42, b, 24, CREAM if dark else MUTE, 400, "end")]; h = 30 + 40 * len(c)
        if c: o.append(arrow(70, y + 68, 70, y + 64 + h, INK, 6))
        for k, l in enumerate(c): z = y + 102 + 40 * k; o += [f'<path d="M104 {z}l10 10l20 -24" fill="none" stroke="{INK}" stroke-width="5"/>', text(150, z + 8, l, 25, INK, 600)]
        y += 66 + (h if c else 0)
    o += [text(24, y + 40, "The model plays the many test games.", 25), text(24, y + 73, "Each check is first given a planted fault to find.", 25, INK, 700)]
    save("21-chain", y + 98, o)

def teach():
    o = head("A network learns from its own questions", "The second lesson of the 48K")
    o += box(24, 116, 340, 116, "Old positions", "mostly from games, scored:", "8,238,049") + box(404, 116, 340, 116, "Own search", "what it asks about while", "it plays itself", edge=ZX) + [arrow(574, 234, 574, 266, ZX, 6)] + box(404, 268, 340, 86, "Scores", "Stockfish 19: 1,588,697", edge=ZX)
    o += box(24, 422, 340, 116, "The twin", "old positions only,", "for comparison") + box(404, 422, 340, 116, "The pupil", "half new, half old", "2,021 small steps", edge=ZX) + [arrow(170, 234, 170, 420), arrow(574, 356, 574, 420, ZX, 6), arrow(270, 234, 450, 420)]
    o += [arrow(574, 540, 574, 574, ZX, 6)] + box(404, 576, 340, 86, "Three lengths", "rounded and finished", edge=ZX) + [arrow(170, 540, 170, 700), arrow(574, 664, 574, 700, ZX, 6)] + box(24, 702, 720, 116, "Trial on used openings", "The twin ends here. It is a control, no candidate.", "No length leads clearly? The present network stays.")
    o += [arrow(574, 820, 574, 854, ZX, 6)] + box(24, 856, 720, 86, "Final on fresh openings, once: one length", "+31.0 Elo [29.5, 32.5], self-play; now in RC3", fill=INK, c=CREAM)
    save("22-teach-on", 966, o)

def balance():
    f = lambda v: 442 + v * 7.9; o = head("Seven of these nine won, two did not", "Self-play, Elo; bars: what chance leaves open. * not released")
    R = [("second lesson, 48K", 31.0, 29.5, 32.5), ("second lesson, 128K *", 21.9, 20.4, 23.4), ("96 for 64 sums, Willi", 21.8, 14.9, 28.8), ("board turned, 48K *", 19.6, 14.8, 24.5), ("first lesson, 128K *", 14.2, 12.7, 15.7), ("first lesson, 48K *", 11.7, 10.2, 13.2),
         ("fitted again, Willi IV.4 *", 4.1, 1.1, 7.2), ("fitted again, C64 *", -2.8, -5.0, -.7), ("48 for 32 sums, 128K *", -5.1, -14.9, 4.7)]; end = 112 + 58 * len(R)
    for t in (-10, 0, 10, 20, 30): o += [line(f(t), 112, f(t), end, INK if t == 0 else LINE, 3 if t == 0 else 2), text(f(t), end + 32, sg(t) if t else "0", 24, MUTE, 400, "middle")]
    for k, (n, m, a, b) in enumerate(R): y = 142 + 58 * k; o += [rect(16, y - 20, 298, 40, CREAM), text(24, y + 9, n, 24, INK, 600)] + margin(f, y, m, a, b, INK, a <= 0)
    y = end + 74; o += [dot(36, y - 8, 10, INK), text(58, y, "whole margin above zero", 24), dot(396, y - 8, 10, INK, True), text(418, y, "not above zero", 24)]; y += 66; o.append(text(24, y, "Told by the sign only", 33, INK, 700))
    for n, w in (("128 for 96 sums, 68040 *", "nothing shown"), ("newer recipe, Karl *", "nothing shown"), ("far fewer positions, 48K *", "behind"), ("old positions once more, 48K *", "behind"), ("C64's positions, C128, first trial *", "behind")): y += 46; o += [text(24, y, n, 25, INK, 600), text(744, y, w, 25, INK, 700 if w == "behind" else 400, "end")]
    save("23-balance", y + 34, o)

def effort():
    o = head("Two thirds of the work is test games", "One lesson for the 48K, in hours of one processor core"); f = lambda v: 24 + v * 118; y = 140
    for n, s, v, c in (("Playing for positions", "14,000 games", .67, ZX2), ("Scoring", "2.9 million positions, 5,000 searched for each", 2.9, ZX2), ("Teaching", "2,021 steps, several lengths", .05, ZX2), ("Trial on used openings", "320,000 games", 5.2, ZX), ("Final on fresh openings", "160,000 games", 2.6, ZX)):
        o += [text(24, y, n, 27, INK, 700), text(24, y + 32, s, 24, MUTE), rect(24, y + 46, f(v) - 24, 40, c), text(f(v) + 14, y + 75, "a few minutes" if v < .1 else f"{v:.1f} h", 27, INK, 700)]; y += 124
    save("24-effort", y - 14, o)

def hero():
    """the card of the News page: the 32 sums of the 48K beside the 192 of Willi V"""
    w, h, pale, bg = 1200, 630, "#C9D8CC", "#1F4A38"; o = [f'<rect width="{w}" height="{h}" fill="{bg}"/>', text(70, 96, "32 numbers or 192", 58, CREAM, 700), text(70, 142, "How a small neural network plays chess on an old computer", 30, pale)]
    for x, n, cols, a, b in ((70, 32, 8, "ZX Spectrum 48K", "16 sums for each side"), (560, 192, 24, "Amiga 500", "96 sums for each side")):
        o += [f'<circle cx="{x + 12 + (i % cols) * 24.5:.1f}" cy="{232 + (i // cols) * 34}" r="9.5" fill="{"#E9B872" if i < n // 2 else CREAM}"/>' for i in range(n)] + [text(x, 542, a, 34, CREAM, 700), text(x, 582, b, 27, pale)]
    (D / "figures/hero.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{"".join(o)}</svg>\n')

if __name__ == "__main__":
    for g in (leaves, views, pick, rows, clip, number, move, networks, clocks, width, target, chance, loop, curve, ring, vanish, bells, error, twins, result, chain, teach, balance, effort, hero): g()
