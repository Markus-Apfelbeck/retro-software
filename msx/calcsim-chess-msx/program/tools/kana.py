#!/usr/bin/env python3
"""kana: CalcSim Chess MSX's own half-width katakana (clean-room design for this project, 11 Dec 2026).

Japanese on machines without a Kanji ROM (the Philips NMS 8245, for one). The 63 characters of JIS X 0201's katakana half (A1h-DFh: punctuation, the katakana, the long
vowel mark and the two voicing marks, which follow their base character as characters of their own), drawn in the
Latin font's cell (font.py): 11 rows, the kana in rows 2-8 like the Latin capitals, small kana in rows 4-8. One art
column is one physical pixel, doubled by the program (2-pixel stems); most kana are 5 art columns wide, so a kana
takes 11 SCREEN 7 pixels with the gap, about half a widened kanji (24 pixels, text.asm).

Stored like the Latin font (width, then 11 row bytes, bit 7 = the leftmost column), 12 bytes per character, but in
VRAM: the language file (CHESSSTR.BIN / CHESSSTK.BIN) carries it, and the program copies one
character at a time into RAM when it draws it (text.asm KGLYPH).

The shapes are drawn by the project from the characters' stroke order as printed in ordinary kana charts; no
other font, ROM or program was looked at or copied.
"""

FIRST, LAST = 0xA1, 0xDF
HEIGHT = 11
G = {}


def k(code, art):
    rows = art.strip('\n').split('\n')
    w = max(len(r) for r in rows)
    rows = [r.ljust(w, '.') for r in rows]
    assert len(rows) == 7, (hex(code), len(rows))
    G[code] = ['.' * w] * 2 + rows + ['.' * w] * 2


k(0xA1, """
...
...
...
...
###
#.#
###""")   # ｡
k(0xA2, """
###
#..
#..
#..
...
...
...""")   # ｢
k(0xA3, """
...
...
...
..#
..#
..#
###""")   # ｣
k(0xA4, """
..
..
..
..
..
#.
.#""")    # ､
k(0xA5, """
..
..
..
##
##
..
..""")    # ･
k(0xA6, """
#####
....#
#####
....#
...#.
..#..
##...""")  # ｦ
k(0xA7, """
....
....
####
...#
.##.
.#..
#...""")   # ｧ
k(0xA8, """
....
....
...#
..#.
.##.
#.#.
..#.""")   # ｨ
k(0xA9, """
....
....
..#.
####
#..#
...#
.##.""")   # ｩ
k(0xAA, """
....
....
....
###.
.#..
.#..
####""")   # ｪ
k(0xAB, """
....
....
..#.
####
.##.
#.#.
.##.""")   # ｫ
k(0xAC, """
....
....
.#..
####
.#.#
.#..
.#..""")   # ｬ
k(0xAD, """
....
....
....
###.
..#.
..#.
####""")   # ｭ
k(0xAE, """
....
....
####
...#
####
...#
####""")   # ｮ
k(0xAF, """
.....
.....
#.#.#
#.#.#
....#
...#.
.##..""")  # ｯ
k(0xB0, """
.....
.....
.....
#####
.....
.....
.....""")  # ｰ
k(0xB1, """
#####
....#
..##.
..#..
..#..
.#...
#....""")  # ｱ
k(0xB2, """
....#
...#.
..#..
.##..
#.#..
..#..
..#..""")  # ｲ
k(0xB3, """
..#..
#####
#...#
....#
...#.
..#..
.#...""")  # ｳ
k(0xB4, """
.....
#####
..#..
..#..
..#..
..#..
#####""")  # ｴ
k(0xB5, """
...#.
#####
...#.
..##.
.#.#.
#..#.
..##.""")  # ｵ
k(0xB6, """
..#..
#####
..#.#
..#.#
.#..#
.#..#
#..#.""")  # ｶ
k(0xB7, """
..#..
#####
..#..
#####
..#..
..#..
..#..""")  # ｷ
k(0xB8, """
.####
.#..#
#...#
...#.
..#..
.#...
#....""")  # ｸ
k(0xB9, """
.#...
.####
#..#.
...#.
...#.
..#..
.#...""")  # ｹ
k(0xBA, """
#####
....#
....#
....#
....#
....#
#####""")  # ｺ
k(0xBB, """
.#.#.
#####
.#.#.
.#.#.
...#.
..#..
.#...""")  # ｻ
k(0xBC, """
##...
....#
##..#
....#
...#.
..#..
##...""")  # ｼ
k(0xBD, """
.....
#####
....#
...#.
..#..
.#.#.
#...#""")  # ｽ
k(0xBE, """
.#...
#####
.#..#
.#.#.
.#...
.#...
..###""")  # ｾ
k(0xBF, """
#...#
#...#
....#
....#
...#.
..#..
##...""")  # ｿ
k(0xC0, """
.####
.#..#
#.#.#
...#.
..#..
.#...
#....""")  # ﾀ
k(0xC1, """
...##
###..
..#..
#####
..#..
..#..
.#...""")  # ﾁ
k(0xC2, """
#.#.#
#.#.#
#.#.#
....#
...#.
..#..
##...""")  # ﾂ
k(0xC3, """
####.
.....
#####
..#..
..#..
..#..
.#...""")  # ﾃ
k(0xC4, """
.#...
.#...
.##..
.#.#.
.#..#
.#...
.#...""")  # ﾄ
k(0xC5, """
..#..
..#..
#####
..#..
..#..
.#...
#....""")  # ﾅ
k(0xC6, """
.....
.###.
.....
.....
.....
#####
.....""")  # ﾆ
k(0xC7, """
#####
....#
..#.#
...#.
..#.#
.#...
#....""")  # ﾇ
k(0xC8, """
..#..
#####
...#.
..#..
.###.
#.#.#
..#..""")  # ﾈ
k(0xC9, """
....#
....#
...#.
...#.
..#..
.#...
#....""")  # ﾉ
k(0xCA, """
.....
.#.#.
.#.#.
.#..#
#...#
#...#
#...#""")  # ﾊ
k(0xCB, """
#....
#..##
###..
#....
#....
#....
.####""")  # ﾋ
k(0xCC, """
#####
....#
....#
...#.
..#..
.#...
#....""")  # ﾌ
k(0xCD, """
.....
.#...
#.#..
...#.
....#
.....
.....""")  # ﾍ
k(0xCE, """
..#..
#####
..#..
#.#.#
#.#.#
#.#.#
..#..""")  # ﾎ
k(0xCF, """
.....
#####
....#
...#.
#.#..
.#...
..#..""")  # ﾏ
k(0xD0, """
.###.
....#
.....
.###.
....#
.###.
....#""")  # ﾐ
k(0xD1, """
..#..
..#..
.#...
.#..#
#...#
#####
.....""")  # ﾑ
k(0xD2, """
.....
....#
#...#
.#.#.
..#..
.#.#.
#....""")  # ﾒ
k(0xD3, """
#####
..#..
#####
..#..
..#..
..#..
...##""")  # ﾓ
k(0xD4, """
.#...
.#...
#####
.#..#
.#.#.
.#...
.#...""")  # ﾔ
k(0xD5, """
.....
.###.
...#.
...#.
...#.
#####
.....""")  # ﾕ
k(0xD6, """
#####
....#
....#
#####
....#
....#
#####""")  # ﾖ
k(0xD7, """
.###.
.....
#####
....#
...#.
..#..
##...""")  # ﾗ
k(0xD8, """
#..#.
#..#.
#..#.
#..#.
...#.
..#..
.#...""")  # ﾘ
k(0xD9, """
..#..
#.#..
#.#..
#.#..
#.#.#
#.##.
#....""")  # ﾙ
k(0xDA, """
#....
#....
#....
#...#
#..#.
#.#..
##...""")  # ﾚ
k(0xDB, """
.....
#####
#...#
#...#
#...#
#...#
#####""")  # ﾛ
k(0xDC, """
#####
#...#
#...#
....#
...#.
..#..
##...""")  # ﾜ
k(0xDD, """
#....
.#..#
....#
....#
...#.
..#..
##...""")  # ﾝ
k(0xDE, """
#.#
#.#
...
...
...
...
...""")   # ﾞ
k(0xDF, """
.#.
#.#
.#.
...
...
...
...""")   # ﾟ


def width(code):
    return len(G[code][0])


def bits(code):
    out = []
    for r in G[code]:
        assert len(r) <= 8
        v = 0
        for i, ch in enumerate(r):
            if ch == '#':
                v |= 0x80 >> i
        out.append(v)
    return out


def code_of(ch):
    """the byte code of a half-width katakana (U+FF61-U+FF9F) or None"""
    o = ord(ch)
    if 0xFF61 <= o <= 0xFF9F:
        return o - 0xFF61 + FIRST
    return None


def inc_lines():
    """KANAF: per code A1h-DFh the width and the 11 row bytes (12 bytes)"""
    assert sorted(G) == list(range(FIRST, LAST + 1))
    L = ['; tools/kana.py: the own half-width katakana, 12 bytes per code A1h-DFh (width, 11 row bytes)', 'KANAF:']
    for c in range(FIRST, LAST + 1):
        L.append(f'        DB {width(c)},' + ','.join(f'0x{v:02X}' for v in bits(c)) + f'    ; {chr(c - FIRST + 0xFF61)}')
    return L


if __name__ == '__main__':
    # a proof sheet in the terminal
    for c in range(FIRST, LAST + 1):
        print(f'{c:02X} {chr(c - FIRST + 0xFF61)}')
        for r in G[c][2:9]:
            print('   ' + r.replace('.', ' ').replace('#', '██'))
