#!/usr/bin/env python3
"""Writes src/kanji_extra.inc: the full-width characters CSTERM draws itself or takes from another
code, beside the kanji ROM (JIS X 0208-1983).
- Its own glyphs, designed here at 12 x 16, the size a full-width character has on screen (stored
  widened to 16 so that the run-time narrowing gives them back exactly): the two kanji
  JIS X 0208-1990 added (凜 7425h, 熙 7426h), and NEC row 13's circled numbers ①-⑳ and Roman
  numerals Ⅰ-Ⅹ (also at their IBM codes).
- JIS X 0208-1983's row-2 additions (∈ … ◯, msg/symbols12.py): the MSX kanji ROM follows the 1978
  set in rows 1-8 and has other glyphs at their places; drawn here too, at their own codes and at
  their NEC row 13 and IBM codes.
- Aliases: an extension character that the kanji ROM has right at its JIS X 0208 code is drawn
  from there.
- kx_rows: the codes the kanji ROM has right outside the kanji rows (rows 1-7 as in 1978, row 47
  to 4F53h, row 84 to 7424h). Every other code there, and of the extensions, shows the geta mark 〓.
Each entry: DB JIS row, JIS column, r2, c2: r2 0 means own glyph c2, else the alias (r2, c2).
Run from tools/csterm: python3 msg/gen_kanji.py"""
import pathlib
import sys
import unicodedata

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from symbols12 import SYMBOLS, grid  # noqa: E402

KANJI12 = {
    "凜": [  # 冫 + 亠, 回, 禾
        ".......#....",
        "#..########.",
        ".#..........",
        "...########.",
        "...#......#.",
        "...#.####.#.",
        "...#.#..#.#.",
        "...#.####.#.",
        "...#......#.",
        ".#.########.",
        ".#......###.",
        "#...####....",
        "#..########.",
        "......###...",
        ".....#.#.#..",
        "...##..#..##",
    ],
    "熙": [  # the box form of 臣 + 巳, 灬 below
        "............",
        "#####..####.",
        "#.#....#..#.",
        "#.#....#..#.",
        "#.###..#..#.",
        "#.#.#..####.",
        "#.###..#....",
        "#.#....#....",
        "#.#....#..#.",
        "#.#....#..#.",
        "#####..####.",
        "............",
        "..#.#..#.#..",
        ".#..#..#..#.",
        "#....#..#..#",
        "............",
    ],
}

D3 = {
    "0": [".#.", "#.#", "#.#", "#.#", "#.#", "#.#", ".#."],
    "1": [".#.", "##.", ".#.", ".#.", ".#.", ".#.", ".#."],
    "2": [".#.", "#.#", "..#", "..#", ".#.", "#..", "###"],
    "3": ["##.", "..#", "..#", ".#.", "..#", "..#", "##."],
    "4": ["..#", ".##", "#.#", "#.#", "###", "..#", "..#"],
    "5": ["###", "#..", "##.", "..#", "..#", "..#", "##."],
    "6": [".##", "#..", "#..", "##.", "#.#", "#.#", ".#."],
    "7": ["###", "..#", "..#", ".#.", ".#.", ".#.", ".#."],
    "8": [".#.", "#.#", "#.#", ".#.", "#.#", "#.#", ".#."],
    "9": [".#.", "#.#", "#.#", ".##", "..#", "..#", "##."],
}
D4 = {
    "1": ["..#.", ".##.", "..#.", "..#.", "..#.", "..#.", ".###"],
    "2": [".##.", "#..#", "...#", "..#.", ".#..", "#...", "####"],
    "3": [".##.", "#..#", "...#", "..#.", "...#", "#..#", ".##."],
    "4": ["..#.", ".##.", "#.#.", "#.#.", "####", "..#.", "..#."],
    "5": ["####", "#...", "###.", "...#", "...#", "#..#", ".##."],
    "6": [".##.", "#...", "#...", "###.", "#..#", "#..#", ".##."],
    "7": ["####", "...#", "..#.", "..#.", ".#..", ".#..", ".#.."],
    "8": [".##.", "#..#", "#..#", ".##.", "#..#", "#..#", ".##."],
    "9": [".##.", "#..#", "#..#", ".###", "...#", "...#", ".##."],
}
CIRCLE = [
    "............",
    "....####....",
    "..##....##..",
    ".#........#.",
    ".#........#.",
    "#..........#",
    "#..........#",
    "#..........#",
    "#..........#",
    "#..........#",
    "#..........#",
    ".#........#.",
    ".#........#.",
    "..##....##..",
    "....####....",
    "............",
]


def blank(w, h=16):
    return [[0] * w for _ in range(h)]


def put(g, x0, y0, rows):
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == "#":
                g[y0 + y][x0 + x] = 1


def circled(n):
    g = blank(12)
    put(g, 0, 0, CIRCLE)
    s = str(n)
    if len(s) == 1:
        put(g, 4, 4, D4[s])
    else:
        put(g, 2, 4, D3[s[0]])
        put(g, 7, 4, D3[s[1]])
    return g


def roman(n):
    units = {1: "I", 2: "II", 3: "III", 4: "IV", 5: "V", 6: "VI", 7: "VII", 8: "VIII", 9: "IX", 10: "X"}[n]
    width = {"I": 1, "V": 5, "X": 5}
    gap = 2 if sum(width[u] for u in units) + 2 * (len(units) - 1) <= 9 else 1
    total = sum(width[u] for u in units) + gap * (len(units) - 1)
    x = (12 - total) // 2
    g = blank(12)
    left = x
    for u in units:
        for y in range(3, 13):
            if u == "I":
                g[y][x] = 1
            elif u == "V":
                k = 0 if y < 6 else (1 if y < 9 else 2)
                g[y][x + k] = g[y][x + 4 - k] = 1
            else:
                k = {3: 0, 4: 0, 5: 1, 6: 1, 7: 2, 8: 2, 9: 1, 10: 1, 11: 0, 12: 0}[y]
                g[y][x + k] = g[y][x + 4 - k] = 1
        x += width[u] + gap
    right = x - gap - 1
    for xx in range(max(0, left - 1), min(12, right + 2)):
        g[2][xx] = g[13][xx] = 1
    return g


def widen(g12):
    """12 px -> 16 px so that the run-time narrowing (pixel columns 2+3 and 6+7 of each byte
    joined) gives the 12 back exactly."""
    out = []
    for row in g12:
        r = []
        for h in (row[:6], row[6:]):
            q = h[:3] + [0] + h[3:] + [0]
            r += q
        out.append(r)
    return out


def rom_order(g16):
    def byte(row, half):
        return sum(row[half * 8 + i] << (7 - i) for i in range(8))
    b = [byte(g16[r], 0) for r in range(8)] + [byte(g16[r], 1) for r in range(8)]
    b += [byte(g16[r], 0) for r in range(8, 16)] + [byte(g16[r], 1) for r in range(8, 16)]
    return b


def narrow(g16):
    """What the screen shows: the run-time narrowing, 12 px."""
    out = []
    for row in g16:
        r = []
        for h in (row[:8], row[8:]):
            r += [h[0], h[1], h[2] | h[3], h[4], h[5], h[6] | h[7]]
        out.append(r)
    return out


def jis_of_sjis(code):
    lead, trail = code >> 8, code & 255
    d = lead - (0x40 if lead >= 0xE0 else 0)
    d = (d - 0x81) * 2 + 0x21
    if trail >= 0x9F:
        return d + 1, trail - 0x9F + 0x21
    return d, trail - (0x40 - 0x21) - (1 if trail >= 0x80 else 0)


# the kanji ROM's right codes outside rows 30h-4Eh and 50h-73h: (row, first column, last column)
ROM_ROWS = [(0x21, 0x21, 0x7E), (0x22, 0x21, 0x2E), (0x23, 0x30, 0x39), (0x23, 0x41, 0x5A),
            (0x23, 0x61, 0x7A), (0x24, 0x21, 0x73), (0x25, 0x21, 0x76), (0x26, 0x21, 0x38),
            (0x26, 0x41, 0x58), (0x27, 0x21, 0x41), (0x27, 0x51, 0x71), (0x4F, 0x21, 0x53),
            (0x74, 0x21, 0x24)]


def rom_has(r, c):
    if 0x30 <= r < 0x74 and r != 0x4F:
        return True
    return any(r == rr and lo <= c <= hi for rr, lo, hi in ROM_ROWS)


def jis0208(ch):
    ch = {"￢": "¬", "＇": "'", "＂": '"'}.get(ch, ch)
    try:
        b = ch.encode("euc_jp")
    except UnicodeEncodeError:
        return None
    if len(b) != 2 or b[0] < 0xA1:
        return None
    r, c = b[0] - 0x80, b[1] - 0x80
    return (r, c) if rom_has(r, c) else None


glyphs = []            # (name, 16 x 16)
own = {}               # char -> glyph index
for ch, rows in KANJI12.items():
    own[ch] = len(glyphs)
    glyphs.append((ch, widen([[1 if c == "#" else 0 for c in r] for r in rows])))
for n in range(1, 21):
    ch = chr(0x2460 + n - 1)
    own[ch] = len(glyphs)
    glyphs.append((ch, widen(circled(n))))
for n in range(1, 11):
    ch = chr(0x2160 + n - 1)
    own[ch] = len(glyphs)
    glyphs.append((ch, widen(roman(n))))
for ch, rows in SYMBOLS.items():
    own[ch] = len(glyphs)
    glyphs.append((ch, widen(grid(rows))))

entries = []
for lo, hi in ((0x819F, 0x81FC), (0x8740, 0x879C), (0xED40, 0xEEFC), (0xFA40, 0xFC4B), (0xEAA3, 0xEAA4)):
    for code in range(lo, hi + 1):
        try:
            ch = bytes([code >> 8, code & 255]).decode("cp932")
        except UnicodeDecodeError:
            continue
        r, c = jis_of_sjis(code)
        ch = {"￢": "¬"}.get(ch, unicodedata.normalize("NFC", ch))
        if ch in own:
            entries.append((r, c, 0, own[ch], "%04X %s own" % (code, ch)))
        else:
            j = jis0208(ch)
            if j and j != (r, c):
                entries.append((r, c, j[0], j[1], "%04X %s = JIS %02X%02X" % (code, ch, *j)))

out = ["; Generated by msg/gen_kanji.py. Do not edit.", "",
       "; JIS row, JIS column -> own glyph (0, n) or the kanji ROM's code (row, column); 0 ends.", "kx_tab:"]
for r, c, a, b, note in entries:
    out.append("        DB      %03Xh,%03Xh,%03Xh,%03Xh   ; %s" % (r, c, a, b, note))
out += ["        DB      0", "", "; the kanji ROM's right codes outside the kanji rows: row, first column, last column; 0 ends",
        "kx_rows:"]
for r, lo, hi in ROM_ROWS:
    out.append("        DB      %03Xh,%03Xh,%03Xh" % (r, lo, hi))
out += ["        DB      0", "", "; own glyphs, 32 bytes each in the kanji ROM's order", "kx_glyphs:"]
for name, g in glyphs:
    b = rom_order(g)
    out.append("        DB      " + ",".join("%03Xh" % x for x in b[:16]) + "   ; %s" % name)
    out.append("        DB      " + ",".join("%03Xh" % x for x in b[16:]))
root = pathlib.Path(__file__).resolve().parent.parent
(root / "src" / "kanji_extra.inc").write_text("\n".join(out) + "\n", encoding="utf-8")
pic = []
for name, g in glyphs:
    pic.append(name)
    pic += ["  " + "".join("#" if p else "." for p in row) for row in narrow(g)]
(root / "msg" / "kanji-extra.txt").write_text("\n".join(pic) + "\n", encoding="utf-8")
print("src/kanji_extra.inc: %d entries, %d glyphs" % (len(entries), len(glyphs)))
