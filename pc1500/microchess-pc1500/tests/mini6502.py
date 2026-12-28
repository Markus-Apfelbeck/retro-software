"""A minimal NMOS 6502 interpreter for the 1976 MicroChess (no decimal mode needed: MicroChess clears D first), the
project's own (2026, MIT). The KIM-1 monitor's two routines are stubbed: 1F1F (display) returns, 1F6A (GETKEY) gives the
next scripted key. The reference side of the port's differential test (kimrun.py); not an emulator of the KIM-1."""
import sys
mem = bytearray(0x10000)
mem[0:0x400] = open(sys.argv[1], 'rb').read(); mem[0x1780:0x1780+0x66] = open(sys.argv[2], 'rb').read()
level = sys.argv[3] if len(sys.argv) > 3 else 'normal'
if level == 'superblitz': mem[0x02F2], mem[0x018B] = 0x00, 0xFF
elif level == 'blitz': mem[0x02F2], mem[0x018B] = 0x00, 0xFB
A = X = Y = 0; S = 0xFF; P = 0x24; PC = 0
def rd(a): return mem[a & 0xFFFF]
def wr(a, v): mem[a & 0xFFFF] = v & 0xFF
def push(v):
    global S; wr(0x100 + S, v); S = (S - 1) & 0xFF
def pull():
    global S; S = (S + 1) & 0xFF; return rd(0x100 + S)
def nz(v):
    global P; P = (P & 0x7D) | (v & 0x80) | (0 if v & 0xFF else 2); return v & 0xFF
C, Z, I, D, V, N = 1, 2, 4, 8, 0x40, 0x80
def adc(v):
    global A, P
    r = A + v + (P & 1); P = (P & ~(C | V)) | (C if r > 0xFF else 0) | (V if (~(A ^ v) & (A ^ r) & 0x80) else 0); A = nz(r)
def cmp(r, v):
    global P; t = (r - v) & 0x1FF; P = (P & ~C) | (C if r >= v else 0); nz(t)
keys = []; displays = []; cycles = 0; instrs = 0
def getkey():
    return keys.pop(0) if keys else None
# addressing helpers
def imm(): global PC; v = rd(PC); PC += 1; return v
def zp(): return imm()
def zpx(): return (imm() + X) & 0xFF
def zpy(): return (imm() + Y) & 0xFF
def ab(): lo = imm(); hi = imm(); return lo | hi << 8
def abx(): return (ab() + X) & 0xFFFF
def aby(): return (ab() + Y) & 0xFFFF
MODES = {}
def run(max_instr):
    global A, X, Y, S, P, PC, instrs
    for _ in range(max_instr):
        if PC == 0x1F1F:
            displays.append((rd(0xFB), rd(0xFA), rd(0xF9))); PC = (pull() | pull() << 8) + 1; continue
        if PC == 0x1F6A:
            k = getkey()
            if k is None: return 'keys-exhausted'
            A = k; PC = (pull() | pull() << 8) + 1; continue
        op = imm(); instrs += 1
        g = op
        # loads/stores
        if g in (0xA9, 0xA5, 0xB5, 0xAD, 0xBD, 0xB9):
            A = nz(imm() if g == 0xA9 else rd({0xA5: zp, 0xB5: zpx, 0xAD: ab, 0xBD: abx, 0xB9: aby}[g]()))
        elif g in (0xA2, 0xA6, 0xB6, 0xAE, 0xBE):
            X = nz(imm() if g == 0xA2 else rd({0xA6: zp, 0xB6: zpy, 0xAE: ab, 0xBE: aby}[g]()))
        elif g in (0xA0, 0xA4, 0xB4, 0xAC, 0xBC):
            Y = nz(imm() if g == 0xA0 else rd({0xA4: zp, 0xB4: zpx, 0xAC: ab, 0xBC: abx}[g]()))
        elif g in (0x85, 0x95, 0x8D, 0x9D, 0x99): wr({0x85: zp, 0x95: zpx, 0x8D: ab, 0x9D: abx, 0x99: aby}[g](), A)
        elif g in (0x86, 0x96, 0x8E): wr({0x86: zp, 0x96: zpy, 0x8E: ab}[g](), X)
        elif g in (0x84, 0x94, 0x8C): wr({0x84: zp, 0x94: zpx, 0x8C: ab}[g](), Y)
        elif g in (0x69, 0x65, 0x75, 0x6D, 0x7D, 0x79): adc(imm() if g == 0x69 else rd({0x65: zp, 0x75: zpx, 0x6D: ab, 0x7D: abx, 0x79: aby}[g]()))
        elif g in (0xE9, 0xE5, 0xF5, 0xED, 0xFD, 0xF9): adc(0xFF ^ (imm() if g == 0xE9 else rd({0xE5: zp, 0xF5: zpx, 0xED: ab, 0xFD: abx, 0xF9: aby}[g]())))
        elif g in (0xC9, 0xC5, 0xD5, 0xCD, 0xDD, 0xD9): cmp(A, imm() if g == 0xC9 else rd({0xC5: zp, 0xD5: zpx, 0xCD: ab, 0xDD: abx, 0xD9: aby}[g]()))
        elif g in (0xE0, 0xE4, 0xEC): cmp(X, imm() if g == 0xE0 else rd({0xE4: zp, 0xEC: ab}[g]()))
        elif g in (0xC0, 0xC4, 0xCC): cmp(Y, imm() if g == 0xC0 else rd({0xC4: zp, 0xCC: ab}[g]()))
        elif g in (0x29, 0x25, 0x35, 0x2D): A = nz(A & (imm() if g == 0x29 else rd({0x25: zp, 0x35: zpx, 0x2D: ab}[g]())))
        elif g in (0x09, 0x05, 0x15, 0x0D): A = nz(A | (imm() if g == 0x09 else rd({0x05: zp, 0x15: zpx, 0x0D: ab}[g]())))
        elif g in (0x49, 0x45, 0x55, 0x4D): A = nz(A ^ (imm() if g == 0x49 else rd({0x45: zp, 0x55: zpx, 0x4D: ab}[g]())))
        elif g in (0xE6, 0xF6, 0xEE, 0xC6, 0xD6, 0xCE):
            a = {0xE6: zp, 0xF6: zpx, 0xEE: ab, 0xC6: zp, 0xD6: zpx, 0xCE: ab}[g](); wr(a, nz(rd(a) + (1 if g in (0xE6, 0xF6, 0xEE) else -1)))
        elif g in (0x0A, 0x4A, 0x2A, 0x6A, 0x06, 0x46, 0x26, 0x66, 0x16, 0x56, 0x36):
            acc = g in (0x0A, 0x4A, 0x2A, 0x6A)
            a = None if acc else {0x06: zp, 0x46: zp, 0x26: zp, 0x66: zp, 0x16: zpx, 0x56: zpx, 0x36: zpx}[g]()
            v = A if acc else rd(a); c = P & 1; k = g & 0xE0
            if k == 0x00: r = v << 1; nc = v >> 7
            elif k == 0x40: r = v >> 1; nc = v & 1
            elif k == 0x20: r = (v << 1) | c; nc = v >> 7
            else: r = (v >> 1) | (c << 7); nc = v & 1
            P = (P & ~C) | nc; r = nz(r)
            if acc: A = r
            else: wr(a, r)
        elif g in (0x10, 0x30, 0x50, 0x70, 0x90, 0xB0, 0xD0, 0xF0):
            o = imm(); flag = {0x10: N, 0x30: N, 0x50: V, 0x70: V, 0x90: C, 0xB0: C, 0xD0: Z, 0xF0: Z}[g]
            if bool(P & flag) == bool(g & 0x20): PC = (PC + (o - 256 if o > 127 else o)) & 0xFFFF
        elif g == 0x4C: PC = ab()
        elif g == 0x20: t = ab(); r = PC - 1; push(r >> 8); push(r & 0xFF); PC = t
        elif g == 0x60: PC = (pull() | pull() << 8) + 1
        elif g == 0x48: push(A)
        elif g == 0x68: A = nz(pull())
        elif g == 0x08: push(P | 0x30)
        elif g == 0x28: P = pull() & 0xCF | 0x20
        elif g == 0xAA: X = nz(A)
        elif g == 0xA8: Y = nz(A)
        elif g == 0x8A: A = nz(X)
        elif g == 0x98: A = nz(Y)
        elif g == 0xBA: X = nz(S)
        elif g == 0x9A: S = X
        elif g == 0xCA: X = nz(X - 1)
        elif g == 0x88: Y = nz(Y - 1)
        elif g == 0xE8: X = nz(X + 1)
        elif g == 0xC8: Y = nz(Y + 1)
        elif g == 0x18: P &= ~C
        elif g == 0x38: P |= C
        elif g == 0xD8: P &= ~D
        elif g == 0xB8: P &= ~V
        elif g == 0xEA: pass
        else: raise RuntimeError(f'unimplemented opcode {g:02X} at {PC-1:04X}')
    return 'limit'
NK = 0x15
def press(*ks):
    for k in ks: keys.extend([k, NK])
def last(): return ' '.join(f'{v:02X}' for v in displays[-1])
press(0x0C); press(0x14)                          # [C] [PC]: computer (white) plays from the opening book
r = run(50_000_000); print('after C PC:', last(), r, instrs)
press(6, 3, 4, 3, 0x0F); press(0x14)              # reply P-K4 (63-43), [F], [PC]
displays.clear(); r = run(50_000_000); print('after 6343 F PC:', last(), r, instrs)
press(7, 6, 5, 5, 0x0F); press(0x14)              # N-QB3 (76-55)? book expects reply to 55
displays.clear(); r = run(50_000_000); print('after 7655 F PC:', last(), r, instrs)
# leave the book: a non-book reply and a full search
press(6, 6, 4, 6, 0x0F); press(0x14)
displays.clear(); i0 = instrs; r = run(400_000_000); print(f'after 6646 F PC ({level}):', last(), r, 'instructions in search:', instrs - i0)
print('board (computer 50-5F):', ' '.join(f'{rd(a):02X}' for a in range(0x50, 0x60)))
print('board (player   60-6F):', ' '.join(f'{rd(a):02X}' for a in range(0x60, 0x70)))
