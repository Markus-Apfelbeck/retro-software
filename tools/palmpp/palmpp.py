#!/usr/bin/env python3
"""palmpp: a few macros over the PALM assembler's source (they expand to plain microinstructions).

  CALL target          LDHI R2,R0,+2 / DW ret / JMP target / ret:      (R2 = return address)
  RET                  MOVE R0,R2
  PUSH Rn              STHI Rn,R15,-2          (stack grows down, R15 = next free halfword)
  POP Rn               MVP2 R15,R15 / LDHI Rn,R15
  LI Rn,expr           LDHI Rn,R0,+2 / DW expr
  B.cc a[,b],target    branch if the condition holds (a one-word JR; target within 256 bytes):
                       EQ NE (lo a = lo b), LO HS LS HI (unsigned lo a ? lo b),
                       Z NZ (lo a = 0), ALL (lo a & lo b = lo b), NONE (lo a & lo b = 0), SOME (lo a & lo b != 0),
                       HALL (hi a & lo b = lo b), HNALL (hi a & lo b != lo b)
  FB.cc ...            the same with JMP (any distance): 4 words
Each branch tests the opposite condition and lets it skip the jump (a taken PALM jump skips one word).
Note: a test that is not taken writes R1 (the link register); R1 is never used for data.
"""
import re, sys

# condition -> the PALM jump that is TAKEN (skips) when the condition does NOT hold
SKIP_IF_NOT = {
    'EQ': ('JHL', 2), 'NE': ('JEQ', 2), 'LO': ('JHE', 2), 'HS': ('JLO', 2), 'LS': ('JHI', 2), 'HI': ('JLE', 2),
    'Z': ('JSB', 1), 'NZ': ('JNO', 1), 'ALL': ('JSNM', 2), 'NONE': ('JSM', 2), 'SOME': ('JNOM', 2),
    'HALL': ('JHSNM', 2), 'HNALL': ('JHAM', 2), 'FF': ('JSN', 1), 'NFF': ('JALL', 1),
}

def expand(src):
    out = []
    n = 0
    for raw in src.splitlines():
        code, _, comment = raw.partition(';')
        m = re.match(r'^(\S*)(\s+)(\S+)\s*(.*)$', code.rstrip())
        if not m:
            out.append(raw)
            continue
        label, _, op, args = m.groups()
        args = args.strip()
        up = op.upper()
        lab = (label + ' ') if label else ''
        cm = ('   ;' + comment) if comment else ''
        def emit(lines):
            first = True
            for l in lines:
                if first:
                    out.append(f"{label:<8} {l}{cm}" if label else f"         {l}{cm}")
                    first = False
                else:
                    out.append(f"        {l}")
        if up == 'CALL':
            n += 1
            emit([f"LDHI  R2,R0,+2", f"DW    PP{n}", f"JMP   {args}"])
            out.append(f"PP{n}")
        elif up == 'RET':
            emit(["MOVE  R0,R2"])
        elif up == 'PUSH':
            emit([f"STHI  {args},R15,-2"])
        elif up == 'POP':
            emit(["MVP2  R15,R15", f"LDHI  {args},R15"])
        elif up == 'LI':
            r, v = [x.strip() for x in args.split(',', 1)]
            emit([f"LDHI  {r},R0,+2", f"DW    {v}"])
        elif up.startswith('B.') or up.startswith('FB.'):
            far = up.startswith('FB.')
            cc = up.split('.', 1)[1]
            jop, nreg = SKIP_IF_NOT[cc]
            parts = [x.strip() for x in args.split(',')]
            regs, target = parts[:nreg], parts[nreg]
            test = f"{jop:<5} {','.join(regs)}"
            if not far:
                emit([test, f"JR    {target}"])
            else:
                n += 1
                direct = {'JHL': 'JEQ', 'JEQ': 'JHL', 'JHE': 'JLO', 'JLO': 'JHE', 'JHI': 'JLE', 'JLE': 'JHI',
                          'JSB': 'JNO', 'JNO': 'JSB', 'JSNM': 'JALLM', 'JSM': 'JNOM', 'JNOM': 'JSM',
                          'JHSNM': 'JHAM', 'JHAM': 'JHSNM', 'JSN': 'JALL', 'JALL': 'JSN'}[jop]
                # the direct test skips the JR when the condition holds, so the JMP runs
                emit([f"{direct:<5} {','.join(regs)}", f"JR    PP{n}", f"JMP   {target}"])
                out.append(f"PP{n}")
        else:
            out.append(raw)
    return "\n".join(out) + "\n"

if __name__ == '__main__':
    open(sys.argv[2], 'w').write(expand(open(sys.argv[1]).read()))
