#!/usr/bin/env python3
"""A host assembler for the Poly-88 assembler's source dialect (as used by the ASM G03 tape and described in
"PolyMorphic Assembler System V4", poly88.doc.assembler-v4): label in column one (letters and digits, first
8 characters significant), fields separated by tabs or spaces, everything after the operand field is a comment,
';' starts a comment line; numbers decimal by default, H (hex, must start with a digit) or D suffix; 'c' and 'cc'
character constants; expressions of terms joined by + and -; '$' is the location after the current statement
(manual p. 7; for EQU and ORG that is the current location); pseudo-ops ORG END ENDS LON LOFF EQU DS DB DW.
DB takes a list of expressions and quoted strings; DW stores the low byte first (Intel order).

usage: asm88.py SOURCE ORIGIN-HEX OUT.bin [--sym OUT.sym] [--lst OUT.lst] [--ds-fill HEX]
The binary covers ORIGIN .. the highest byte assembled; DS space is filled with --ds-fill (default 00).
Exits 1 on any error (each printed with its line)."""
import sys

R8 = {"B": 0, "C": 1, "D": 2, "E": 3, "H": 4, "L": 5, "M": 6, "A": 7}
RP = {"B": 0, "D": 1, "H": 2, "SP": 3}
RPP = {"B": 0, "D": 1, "H": 2, "PSW": 3}
NOARG = {"NOP": 0x00, "RLC": 0x07, "RRC": 0x0F, "RAL": 0x17, "RAR": 0x1F, "DAA": 0x27, "CMA": 0x2F, "STC": 0x37,
         "CMC": 0x3F, "HLT": 0x76, "RET": 0xC9, "PCHL": 0xE9, "SPHL": 0xF9, "XCHG": 0xEB, "XTHL": 0xE3,
         "DI": 0xF3, "EI": 0xFB, "RNZ": 0xC0, "RZ": 0xC8, "RNC": 0xD0, "RC": 0xD8, "RPO": 0xE0, "RPE": 0xE8,
         "RP": 0xF0, "RM": 0xF8}
ALU_R = {"ADD": 0x80, "ADC": 0x88, "SUB": 0x90, "SBB": 0x98, "ANA": 0xA0, "XRA": 0xA8, "ORA": 0xB0, "CMP": 0xB8}
ALU_I = {"ADI": 0xC6, "ACI": 0xCE, "SUI": 0xD6, "SBI": 0xDE, "ANI": 0xE6, "XRI": 0xEE, "ORI": 0xF6, "CPI": 0xFE}
ADDR16 = {"JMP": 0xC3, "JNZ": 0xC2, "JZ": 0xCA, "JNC": 0xD2, "JC": 0xDA, "JPO": 0xE2, "JPE": 0xEA, "JP": 0xF2,
          "JM": 0xFA, "CALL": 0xCD, "CNZ": 0xC4, "CZ": 0xCC, "CNC": 0xD4, "CC": 0xDC, "CPO": 0xE4, "CPE": 0xEC,
          "CP": 0xF4, "CM": 0xFC, "LDA": 0x3A, "STA": 0x32, "LHLD": 0x2A, "SHLD": 0x22}
PSEUDO = {"ORG", "END", "ENDS", "LON", "LOFF", "EQU", "DS", "DB", "DW"}


class AsmError(Exception):
    pass


def size_of(op, args):
    if op in NOARG:
        return 1
    if op in ("MOV", "ADD", "ADC", "SUB", "SBB", "ANA", "XRA", "ORA", "CMP", "INR", "DCR", "INX", "DCX", "DAD",
              "PUSH", "POP", "LDAX", "STAX", "RST"):
        return 1
    if op in ("MVI", "IN", "OUT") or op in ALU_I:
        return 2
    if op in ("LXI",) or op in ADDR16:
        return 3
    raise AsmError(f"unknown opcode {op}")


def split_fields(line):
    """(label, op, operand) with the comment dropped; quoted strings keep their spaces."""
    if not line.strip() or line.lstrip().startswith(";"):
        return None, None, None
    label = None
    i = 0
    if line[0] not in " \t":
        j = 0
        while j < len(line) and line[j] not in " \t":
            j += 1
        label = line[:j]
        i = j
    while i < len(line) and line[i] in " \t":
        i += 1
    j = i
    while j < len(line) and line[j] not in " \t":
        j += 1
    op = line[i:j].upper() or None
    i = j
    while i < len(line) and line[i] in " \t":
        i += 1
    if op is None or op in NOARG or op in ("END", "ENDS", "LON", "LOFF"):
        return label, op, ""
    j = i
    q = False
    while j < len(line):
        c = line[j]
        if c == "'":
            q = not q
        elif c in " \t" and not q:
            break
        j += 1
    return label, op, line[i:j]


def split_args(s):
    out, cur, q = [], "", False
    for c in s:
        if c == "'":
            q = not q
        if c == "," and not q:
            out.append(cur)
            cur = ""
        else:
            cur += c
    out.append(cur)
    return [a for a in out] if s != "" else []


class Asm:
    def __init__(self, origin):
        self.origin = origin
        self.sym = {}
        self.mem = {}
        self.ds = set()
        self.errors = []
        self.listing = []

    def sym_key(self, name):
        return name.upper()[:8]

    def term(self, t, here, final):
        t = t.strip()
        if not t:
            raise AsmError("empty term")
        if t == "$":
            return here
        if t[0] == "'":
            if len(t) < 3 or t[-1] != "'":
                raise AsmError(f"bad character constant {t}")
            body = t[1:-1].encode("latin-1")
            if len(body) == 1:
                return body[0]
            if len(body) == 2:
                return (body[0] << 8) | body[1]
            raise AsmError(f"character constant too long {t}")
        if t[0].isdigit():
            u = t.upper()
            if u.endswith("H"):
                return int(u[:-1], 16)
            if u.endswith("D"):
                return int(u[:-1], 10)
            if u.endswith("B") and all(c in "01" for c in u[:-1]):
                return int(u[:-1], 2)
            if u.endswith("Q") or u.endswith("O"):
                return int(u[:-1], 8)
            return int(u, 10)
        k = self.sym_key(t)
        if k in self.sym:
            return self.sym[k]
        if final:
            raise AsmError(f"undefined symbol {t}")
        return 0

    def expr(self, s, here, final):
        s = s.strip()
        if s == "":
            raise AsmError("missing operand")
        val, sign, cur, q, i = 0, 1, "", False, 0
        terms = []
        for c in s:
            if c == "'":
                q = not q
                cur += c
            elif c in "+-" and not q:
                if cur.strip() == "":
                    if c == "-":
                        sign = -sign
                    continue
                terms.append((sign, cur))
                cur = ""
                sign = 1 if c == "+" else -1
            else:
                cur += c
        terms.append((sign, cur))
        for sg, t in terms:
            val += sg * self.term(t, here, final)
        return val & 0xFFFF

    def byte(self, v, raw):
        if raw > 255 and raw < 0xFF00:
            raise AsmError(f"value {raw:04X} does not fit a byte")
        return v & 0xFF

    def reg(self, s, table):
        k = s.strip().upper()
        if k not in table:
            raise AsmError(f"bad register {s}")
        return table[k]

    def encode(self, op, args, here, final):
        n = len(args)
        nxt = here + size_of(op, args)
        e = lambda a: self.expr(a, nxt, final)
        b = lambda a: self.byte(e(a), e(a))
        if op in NOARG:
            return [NOARG[op]]
        if op == "MOV":
            d, s = self.reg(args[0], R8), self.reg(args[1], R8)
            if d == 6 and s == 6:
                raise AsmError("MOV M,M")
            return [0x40 | d << 3 | s]
        if op in ALU_R:
            return [ALU_R[op] | self.reg(args[0], R8)]
        if op == "INR":
            return [0x04 | self.reg(args[0], R8) << 3]
        if op == "DCR":
            return [0x05 | self.reg(args[0], R8) << 3]
        if op == "INX":
            return [0x03 | self.reg(args[0], RP) << 4]
        if op == "DCX":
            return [0x0B | self.reg(args[0], RP) << 4]
        if op == "DAD":
            return [0x09 | self.reg(args[0], RP) << 4]
        if op == "PUSH":
            return [0xC5 | self.reg(args[0], RPP) << 4]
        if op == "POP":
            return [0xC1 | self.reg(args[0], RPP) << 4]
        if op in ("LDAX", "STAX"):
            r = self.reg(args[0], RP)
            if r > 1:
                raise AsmError(f"{op} takes B or D")
            return [(0x0A if op == "LDAX" else 0x02) | r << 4]
        if op == "RST":
            v = e(args[0])
            if v > 7:
                raise AsmError("RST 0..7")
            return [0xC7 | v << 3]
        if op == "MVI":
            return [0x06 | self.reg(args[0], R8) << 3, b(args[1])]
        if op in ALU_I:
            return [ALU_I[op], b(args[0])]
        if op == "IN":
            return [0xDB, b(args[0])]
        if op == "OUT":
            return [0xD3, b(args[0])]
        if op == "LXI":
            v = e(args[1])
            return [0x01 | self.reg(args[0], RP) << 4, v & 0xFF, v >> 8]
        if op in ADDR16:
            v = e(args[0])
            return [ADDR16[op], v & 0xFF, v >> 8]
        raise AsmError(f"unknown opcode {op}")

    def run(self, lines):
        for final in (False, True):
            pc = self.origin
            for no, line in enumerate(lines, 1):
                try:
                    label, op, opnd = split_fields(line)
                    if label is None and op is None:
                        if final:
                            self.listing.append(f"{'':16} {line}")
                        continue
                    if label is not None:
                        if not label[0].isalpha() or not label.isalnum():
                            raise AsmError(f"bad label {label}")
                        k = self.sym_key(label)
                        if not final and k in self.sym and op != "EQU":
                            raise AsmError(f"duplicate label {label}")
                    args = split_args(opnd)
                    start = pc
                    data = []
                    if op is None:
                        pass
                    elif op == "EQU":
                        v = self.expr(opnd, pc, final)
                        if label is None:
                            raise AsmError("EQU without label")
                        self.sym[self.sym_key(label)] = v
                        if final:
                            self.listing.append(f"{v:04X}             {line}")
                        continue
                    elif op == "ORG":
                        pc = self.expr(opnd, pc, final)
                        start = pc
                    elif op in ("END", "ENDS"):
                        if label is not None and not final:
                            self.sym[self.sym_key(label)] = pc
                        break
                    elif op in ("LON", "LOFF"):
                        pass
                    elif op == "DS":
                        n = self.expr(opnd, pc, final)
                        if final:
                            for a in range(pc, pc + n):
                                self.ds.add(a & 0xFFFF)
                        pc += n
                    elif op == "DB":
                        for a in args:
                            a2 = a.strip()
                            if len(a2) >= 2 and a2[0] == "'" and a2[-1] == "'" and a2.count("'") == 2 and len(a2) != 3:
                                data += list(a2[1:-1].encode("latin-1"))
                            else:
                                v = self.expr(a2, pc + len(data) + 1, final)
                                data.append(self.byte(v, v))
                    elif op == "DW":
                        for a in args:
                            v = self.expr(a, pc + len(data) + 2, final)
                            data += [v & 0xFF, v >> 8]
                    elif op in PSEUDO:
                        raise AsmError(f"unhandled {op}")
                    else:
                        data = self.encode(op, args, pc, final)
                    if label is not None and not final:
                        self.sym[self.sym_key(label)] = start if op != "ORG" else pc
                    if final:
                        clash = [(pc + i) & 0xFFFF for i in range(len(data)) if (pc + i) & 0xFFFF in self.mem]
                        for i, d in enumerate(data):
                            self.mem[(pc + i) & 0xFFFF] = d
                        if clash:
                            pc += len(data)
                            raise AsmError(f"address {clash[0]:04X} assembled twice")
                        hexs = " ".join(f"{d:02X}" for d in data[:4]) + (" ..." if len(data) > 4 else "")
                        self.listing.append(f"{start:04X} {hexs:<11}  {line}")
                    pc += len(data)
                    if pc > 0x10000:
                        raise AsmError("past FFFF")
                except (AsmError, ValueError, IndexError) as ex:
                    if final or isinstance(ex, AsmError) and "duplicate" in str(ex):
                        self.errors.append(f"line {no}: {ex}: {line}")
            if self.errors:
                break


def main():
    a = sys.argv[1:]
    src, org, out = a[0], int(a[1], 16), a[2]
    opt = {a[i]: a[i + 1] for i in range(3, len(a) - 1) if a[i].startswith("--")}
    raw = open(src, "rb").read().decode("latin-1")
    lines = raw.replace("\r\n", "\n").replace("\r", "\n").split("\n")
    asm = Asm(org)
    asm.run(lines)
    if asm.errors:
        print("\n".join(asm.errors), file=sys.stderr)
        sys.exit(1)
    top = max(asm.mem) if asm.mem else org
    if asm.ds:
        top = max(top, max(asm.ds))
    fill = int(opt.get("--ds-fill", "00"), 16)
    img = bytearray([fill]) * (top - org + 1)
    for addr, v in asm.mem.items():
        if addr < org:
            print(f"byte below origin at {addr:04X}", file=sys.stderr)
            sys.exit(1)
        img[addr - org] = v
    open(out, "wb").write(img)
    if "--sym" in opt:
        open(opt["--sym"], "w").write("".join(f"{k:<8} {v:04X}\n" for k, v in sorted(asm.sym.items(), key=lambda kv: kv[1])))
    if "--lst" in opt:
        open(opt["--lst"], "w").write("\n".join(asm.listing) + "\n")
    print(f"{src}: {len(asm.mem)} bytes assembled, image {org:04X}-{top:04X} ({len(img)} bytes), {len(asm.sym)} symbols")


if __name__ == "__main__":
    main()
