#!/usr/bin/env python3
"""The demo's picture side: the scene command stream (what the Z80 executes, asm/scene.z80) and a model of
its effect on the V9958's VRAM, for previews and for the check against our emulator.

The screen is G7 (SCREEN 8: one byte a pixel, GGGRRRBB) or, with R#25 YJK, SCREEN 12 (four bytes = four
pixels: Y in bits 7-3, K and J from the low 3 bits, as the V9958 application manual describes and
components/v9938 models). VRAM is 128 KB = 512 lines of 256 bytes; the screen shows lines 0-211 of page 0
(R#23 scrolls it vertically).

Command stream (bytes; y and h are 16-bit little-endian, x 0-255, w 1-256 stored as w-1):
  00 n                       wait n frames (1-255)
  01 x y.w w-1 h.w c         HMMV: fill with byte c
  02 x y.w w-1 h.w b0..b3    plane: the 4-byte group b0..b3 repeated across the first line (HMMC), then
                             propagated down (HMMM, the line above copied one line down)
  03 sx sy.w dx dy.w w-1 h.w HMMM: copy (top-down, left to right)
  04 r v                     VDP register r := v
  05 x y.w w-1 h.w bank a.w  HMMC: w*h bytes from the ROM (bank, address 8000h-BFFFh), row by row
  06 n                       a mark (the frame-sync check: the Z80 stores n; tools compare)
  07 m t                     the voices' waveforms on (table t of tools/build.py; bit n = wave n; asm/wave.z80 draws them from the sound
                             driver's live state, so this model does not show them)
  FF                         end of the stream
MIT.
"""
import struct
import zlib

W, LINES = 256, 512

# --------------------------------------------------------------------------------------------- colours
I3 = [0, 4, 9, 13, 18, 22, 27, 31]


def g7_rgb(c):
    """A G7 byte to (r, g, b) 0-255, as our V9938 model shows it (blue's two bits widen as b1 b0 b1)."""
    b2 = c & 3
    r5, g5, b5 = I3[(c >> 2) & 7], I3[c >> 5], I3[(b2 << 1) | (b2 >> 1)]
    return tuple(v * 255 // 31 for v in (r5, g5, b5))


def yjk_rgb(y, j, k):
    cl = lambda v: 0 if v < 0 else 31 if v > 31 else v  # noqa: E731
    r, g, b = cl(y + j), cl(y + k), cl((5 * y - 2 * j - k) >> 2)
    return tuple(v * 255 // 31 for v in (r, g, b))


def yjk_group(y, j, k):
    """The four bytes of one YJK group with the same Y in all four pixels."""
    k &= 63
    j &= 63
    return [(y << 3) | (k & 7), (y << 3) | (k >> 3), (y << 3) | (j & 7), (y << 3) | (j >> 3)]


def rgb_to_yjk(r, g, b):
    """The nearest (Y, J, K) for an RGB 0-255 colour (a search: exact enough for planes)."""
    r5, g5, b5 = (round(v * 31 / 255) for v in (r, g, b))
    best = None
    for y in range(32):
        j0, k0 = r5 - y, g5 - y
        for j in range(max(-32, j0 - 2), min(31, j0 + 2) + 1):
            for k in range(max(-32, k0 - 2), min(31, k0 + 2) + 1):
                rr, gg, bb = yjk_rgb(y, j, k)
                e = (rr - r) ** 2 * 3 + (gg - g) ** 2 * 4 + (bb - b) ** 2 * 2
                if best is None or e < best[0]:
                    best = (e, y, j, k)
    return best[1:]


# --------------------------------------------------------------------------------------------- stream
class Stream:
    def __init__(self):
        self.b = bytearray()
        self.frame = 0

    def wait(self, n):
        self.frame += n
        while n > 0:
            c = min(n, 255)
            self.b += bytes((0, c))
            n -= c

    def until(self, frame):
        if frame > self.frame:
            self.wait(frame - self.frame)

    def fill(self, x, y, w, h, c):
        if w > 0 and h > 0:
            self.b += bytes((1, x)) + struct.pack('<H', y) + bytes((w - 1,)) + struct.pack('<H', h) + bytes((c,))

    def plane(self, x, y, w, h, group):
        if w > 0 and h > 0:
            self.b += bytes((2, x)) + struct.pack('<H', y) + bytes((w - 1,)) + struct.pack('<H', h) + bytes(group)

    def copy(self, sx, sy, dx, dy, w, h):
        self.b += bytes((3, sx)) + struct.pack('<H', sy) + bytes((dx,)) + struct.pack('<H', dy) + bytes((w - 1,)) + struct.pack('<H', h)

    def reg(self, r, v):
        self.b += bytes((4, r, v))

    def blit(self, x, y, w, h, bank, addr):
        self.b += bytes((5, x)) + struct.pack('<H', y) + bytes((w - 1,)) + struct.pack('<H', h) + bytes((bank,)) + struct.pack('<H', addr)

    def waves(self, mask, table=0):
        self.b += bytes((7, mask & 0xFF, table))

    def mark(self, n):
        self.b += bytes((6, n & 0xFF))

    def end(self):
        self.b.append(0xFF)


# --------------------------------------------------------------------------------------------- model
class Vram:
    """The effect of a command stream, frame by frame (commands complete within their frame)."""

    def __init__(self, banks=None):
        self.m = bytearray(W * LINES)
        self.reg = bytearray(64)
        self.reg[25] = 0
        self.banks = banks or {}

    def run(self, data):
        """Yield after every frame (the state is self.m / self.reg)."""
        p = 0
        while p < len(data):
            op = data[p]
            if op == 0:
                for _ in range(data[p + 1]):
                    yield
                p += 2
            elif op == 1:
                x, y, w, h, c = data[p + 1], *struct.unpack_from('<H', data, p + 2), data[p + 4] + 1, \
                    *struct.unpack_from('<H', data, p + 5), data[p + 7]
                for yy in range(y, y + h):
                    o = (yy % LINES) * W
                    self.m[o + x:o + min(W, x + w)] = bytes((c,)) * (min(W, x + w) - x)
                p += 8
            elif op == 2:
                x, y, w, h = data[p + 1], struct.unpack_from('<H', data, p + 2)[0], data[p + 4] + 1, \
                    struct.unpack_from('<H', data, p + 5)[0]
                g = data[p + 7:p + 11]
                row = bytes(g[i % 4] for i in range(w))
                for yy in range(y, y + h):
                    o = (yy % LINES) * W
                    self.m[o + x:o + min(W, x + w)] = row[:min(W, x + w) - x]
                p += 11
            elif op == 3:
                sx, sy, dx, dy, w, h = data[p + 1], struct.unpack_from('<H', data, p + 2)[0], data[p + 4], \
                    struct.unpack_from('<H', data, p + 5)[0], data[p + 7] + 1, struct.unpack_from('<H', data, p + 8)[0]
                for i in range(h):
                    so, do = ((sy + i) % LINES) * W, ((dy + i) % LINES) * W
                    n = min(w, W - sx, W - dx)
                    self.m[do + dx:do + dx + n] = self.m[so + sx:so + sx + n]
                p += 10
            elif op == 4:
                self.reg[data[p + 1]] = data[p + 2]
                p += 3
            elif op == 5:
                x, y, w, h = data[p + 1], struct.unpack_from('<H', data, p + 2)[0], data[p + 4] + 1, \
                    struct.unpack_from('<H', data, p + 5)[0]
                bank, addr = data[p + 7], struct.unpack_from('<H', data, p + 8)[0]
                src = self.banks[bank]
                o = addr - 0x8000
                for yy in range(y, y + h):
                    d = (yy % LINES) * W
                    self.m[d + x:d + x + w] = src[o:o + w]
                    o += w
                p += 10
            elif op == 6:
                p += 2
            elif op == 7:
                p += 3
            elif op == 0xFF:
                return
            else:
                raise ValueError(f'bad scene command {op:02x} at {p}')

    def picture(self):
        """The displayed 256 x 212 picture as RGB rows (vertical scroll R#23, YJK from R#25 bit 3)."""
        yjk = self.reg[25] & 0x08
        top = self.reg[23]
        rows = []
        for yv in range(212):
            o = ((top + yv) & 0xFF) * W
            line = self.m[o:o + W]
            if not yjk:
                rows.append([g7_rgb(c) for c in line])
                continue
            out = []
            for gx in range(0, W, 4):
                b = line[gx:gx + 4]
                s6 = lambda v: v - 64 if v & 0x20 else v  # noqa: E731
                k = s6(((b[1] & 7) << 3) | (b[0] & 7))
                j = s6(((b[3] & 7) << 3) | (b[2] & 7))
                out += [yjk_rgb(b[i] >> 3, j, k) for i in range(4)]
            rows.append(out)
        return rows


def png(path, rows, scale=2):
    h, w = len(rows), len(rows[0])
    raw = bytearray()
    for r in rows:
        line = bytearray()
        for px in r:
            line += bytes(px) * scale
        for _ in range(scale):
            raw += b'\0' + line
    def chunk(t, d):
        return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w * scale, h * scale, 8, 2, 0, 0, 0))
                           + chunk(b'IDAT', zlib.compress(bytes(raw), 6)) + chunk(b'IEND', b''))
