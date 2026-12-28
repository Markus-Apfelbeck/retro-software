#!/usr/bin/env python3
"""pieces.py - the six chess pieces of CalcSim Chess ZX Spectrum, 16 x 16 pixels, drawn for this program.

Each piece is one silhouette (the masks below, drawn by hand on a 16 x 16 grid for this program; '#' = inside). The
black piece is the silhouette filled; the white piece is its outline: the pixels inside the silhouette that touch
the outside in one of the four directions, plus the interior lines marked '+' (a white piece needs a few inner lines
to read as the same piece as its filled black twin). Both are drawn in the square's ink (black) on the square's
paper, so a piece never needs an attribute of its own: the Spectrum's one ink and one paper per 8 x 8 cell cannot
clash on the board.

usage: pieces.py OUT.inc [PREVIEW.png]   (the include: PIECES, 12 x 32 bytes, row by row, the left byte first,
                                         in the order of the engine's piece types 1 P, 2 N, 3 K, 5 B, 6 R, 7 Q:
                                         white P N K - B R Q, then black; type 4 is a gap of zeros)
"""
import sys

MASKS = {
    'P': [
        "................",
        "................",
        "................",
        ".......##.......",
        "......####......",
        "......####......",
        ".......##.......",
        "......####......",
        ".......##.......",
        "......####......",
        ".....######.....",
        "....########....",
        "...##########...",
        "...##########...",
        "................",
        "................"],
    'N': [
        "................",
        "................",
        "......#.#.......",
        ".....######.....",
        "....###+####....",
        "...##########...",
        "..####+######...",
        "..###..######...",
        ".......######...",
        "......######....",
        ".....#######....",
        ".....#######....",
        "....#########...",
        "...##########...",
        "................",
        "................"],
    'K': [
        "................",
        ".......##.......",
        "......####......",
        ".......##.......",
        "..###..##..###..",
        ".#####.##.#####.",
        ".######++######.",
        ".##############.",
        "..############..",
        "...##########...",
        "....########....",
        "....++++++++....",
        "...##########...",
        "...##########...",
        "................",
        "................"],
    'B': [
        "................",
        ".......##.......",
        "......####......",
        ".....##.###.....",
        ".....#.####.....",
        "....##+#####....",
        "....########....",
        ".....######.....",
        "......####......",
        ".....######.....",
        "......####......",
        "....########....",
        "..############..",
        "..############..",
        "................",
        "................"],
    'R': [
        "................",
        "................",
        "...##.####.##...",
        "...##.####.##...",
        "...##########...",
        "....++++++++....",
        ".....######.....",
        ".....######.....",
        ".....######.....",
        ".....######.....",
        "....++++++++....",
        "...##########...",
        "..############..",
        "..############..",
        "................",
        "................"],
    'Q': [
        "................",
        "..#....##....#..",
        ".###..####..###.",
        "..#....##....#..",
        "..##...##...##..",
        "..###.####.###..",
        "...##########...",
        "...##########...",
        "....########....",
        "....++++++++....",
        "....########....",
        "...##########...",
        "..############..",
        "..############..",
        "................",
        "................"],
}
ORDER = ['P', 'N', 'K', None, 'B', 'R', 'Q']     # engine types 1, 2, 3, (4), 5, 6, 7


def inside(m, y, x):
    return 0 <= y < 16 and 0 <= x < 16 and m[y][x] != '.'


def white(m):
    """the outline: inside pixels with an outside 4-neighbour, and the '+' lines"""
    return [[1 if m[y][x] == '+' or (inside(m, y, x) and not all(inside(m, y + dy, x + dx)
             for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)))) else 0 for x in range(16)] for y in range(16)]


def black(m):
    """the silhouette filled; the '+' lines are left open (paper) so the inner shape shows on the black piece too"""
    return [[1 if m[y][x] == '#' else 0 for x in range(16)] for y in range(16)]


def rows_bytes(bits):
    out = []
    for row in bits:
        v = int(''.join(map(str, row)), 2)
        out += [v >> 8, v & 0xFF]
    return out


def main():
    for k, m in MASKS.items():
        assert len(m) == 16 and all(len(r) == 16 for r in m), k
    data = []
    names = []
    for colour, fn in (('white', white), ('black', black)):
        for p in ORDER:
            data.append(rows_bytes(fn(MASKS[p])) if p else [0] * 32)
            names.append(f"{colour} {p or '-'}")
    lines = ['; generated by tools/pieces.py (do not edit): 2 x 7 pieces of 16 x 16 pixels, 32 bytes each, row by row,',
             '; the left byte first; index = colour x 7 + type - 1 (type 4 is a gap)', 'PIECES:']
    for n, d in zip(names, data):
        gap = n.endswith('-')
        if gap: lines.append('        IF !STCLK                       ; (game.asm DRAWSQ closes the gap up)')
        lines.append('        DB      ' + ', '.join(f'{b:03X}h' for b in d[:16]) + f'   ; {n}')
        lines.append('        DB      ' + ', '.join(f'{b:03X}h' for b in d[16:]))
        if gap: lines.append('        ENDIF')
    open(sys.argv[1], 'w').write('\n'.join(lines) + '\n')
    if len(sys.argv) > 2:      # a preview: each piece on a light and on a dark square, 4x
        from PIL import Image
        im = Image.new('RGB', (7 * 2 * 16, 2 * 16), (0, 0, 0))
        for c in range(2):
            for i, p in enumerate(ORDER):
                if not p:
                    continue
                bits = (white if c == 0 else black)(MASKS[p])
                for s in range(2):
                    paper = ((205, 205, 205), (0, 205, 205))[s]
                    for y in range(16):
                        for x in range(16):
                            im.putpixel(((i * 2 + s) * 16 + x, c * 16 + y), (0, 0, 0) if bits[y][x] else paper)
        im.resize((im.width * 4, im.height * 4), Image.NEAREST).save(sys.argv[2])


if __name__ == '__main__':
    main()
