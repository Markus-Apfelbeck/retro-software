"""gen5110.py CHESS.PASM CHESS5110.PASM: the IBM 5110 build of CalcSim Chess IBM 5100 PALM. The engine is unchanged; only the
screen and keyboard adapter differ (measured on the project's 5110 model with IBM's ROS, 11 Dec 2026):
- the 5110's display buffer X'0200'-X'05FF' holds EBCDIC, so the program draws into a shadow screen at X'4000' in
  the 5100's display codes and SYNC copies it through a table into X'0200' before every key wait and search;
- in the 5110 ROS's keyboard state X'0103' each key leaves its EBCDIC code in X'00B1' (EXECUTE X'2E'); GETKEY
  sets X'00B1' to 0, waits for a code, and maps it back to a 5100 display code. (The flag byte X'00B0' is not
  set for EXECUTE while a program waits on it, measured, so it is not used.)"""
import sys
s = open(sys.argv[1]).read()
def sub(old, new, count=1):
    global s
    assert s.count(old) == count, (old, s.count(old))
    s = s.replace(old, new)
sub("SCREEN  EQU   X'0200'\n", "SCREEN  EQU   X'4000'          ; 5110: the shadow screen (5100 codes); SYNC shows it at X'0200'\nSCREEN5 EQU   X'0200'\n")
sub("        LI    R14,X'0600'\n", "        LI    R14,X'4400'\n")
sub("        LI    R13,X'1004'\n", "        LI    R13,X'0103'      ; 5110: the ROS's keyboard state that leaves each key in X'00B0'/X'00B1'\n")
sub("TTITLE  DB    X'03',X'08',X'05',X'13',X'13',0,X'20',X'1C',X'1B',X'1B',0,",
    "TTITLE  DB    X'03',X'08',X'05',X'13',X'13',0,X'20',X'1C',X'1C',X'1B',0,")
old_gk = """GETKEY  LI    R13,KEYC
        EMIT  R9,X'FF'
        STBI  R9,R13
GK1     LDBI  R9,R13
        B.FF  R9,GK1
        RET
"""
# EBCDIC -> 5100 display code (keys), 5100 display code -> EBCDIC (screen)
ebc = {}
for i, c in enumerate("ABCDEFGHI"): ebc[0xC1 + i] = 0x01 + i
for i, c in enumerate("JKLMNOPQR"): ebc[0xD1 + i] = 0x0A + i
for i, c in enumerate("STUVWXYZ"): ebc[0xE2 + i] = 0x13 + i
for i in range(10): ebc[0xF0 + i] = 0x1B + i
ebc[0x2E] = 0xE3                      # EXECUTE
toebc = [0x40] * 256                  # unknown codes show as blanks
for e, d in ebc.items():
    if d != 0xE3: toebc[d] = e
toebc[0x00] = 0x40; toebc[0x3C] = 0x5C; toebc[0x2C] = 0x4B; toebc[0x52] = 0x60; toebc[0x4C] = 0x7E
fromebc = [0x00] * 256
for e, d in ebc.items(): fromebc[e] = d
def table(name, t):
    out = []
    for i in range(0, 256, 16):
        out.append(("%-8s" % (name if i == 0 else "")) + "DB    " + ",".join("X'%02X'" % x for x in t[i:i + 16]))
    return "\n".join(out) + "\n"
new_gk = """GETKEY  PUSH  R2
        CALL  SYNC
        POP   R2
        LI    R13,X'00B1'      ; 5110: the ROS leaves each key's EBCDIC code in X'00B1' (EXECUTE X'2E')
        EMIT  R9,0
        STBI  R9,R13
GK1     LDBI  R9,R13
        B.Z   R9,GK1
        LI    R13,FROMEBC
        ADD   R13,R9
        LDBI  R9,R13
        B.Z   R9,GETKEY        ; a key without a meaning here: wait for the next
        RET
; SYNC: the shadow screen X'4000'-X'43FF' (5100 codes) to the 5110's screen X'0200'-X'05FF' (EBCDIC).
SYNC    PUSH  R3
        PUSH  R4
        PUSH  R6
        PUSH  R8
        PUSH  R13
        PUSH  R14
        LI    R3,SCREEN
        LI    R4,SCREEN5
        LI    R8,X'4400'
SY1     LDBI  R13,R3,+1
        LI    R6,TOEBC
        ADD   R6,R13
        LDBI  R13,R6
        STBI  R13,R4,+1
        B.NE  R3,R8,SY1
        HTL   R13,R3
        HTL   R14,R8
        B.NE  R13,R14,SY1
        POP   R14
        POP   R13
        POP   R8
        POP   R6
        POP   R4
        POP   R3
        RET
""" + table("TOEBC", toebc) + table("FROMEBC", fromebc) + "        EVEN\n"
sub(old_gk, new_gk)
# the search message must show before the search starts
sub("""        LI    R6,TTHINK
        CALL  MSG
""", """        LI    R6,TTHINK
        CALL  MSG
        CALL  SYNC
""")
open(sys.argv[2], "w").write(s)
