"""Tests of asm6309: python3 -I -m unittest discover -s tools/asm6309 (from the repository's root).

HITACHI_TABLE_10 is Table 10, "Hexadecimal Values of Machine Codes", of the HD63B09E/HD63C09E data sheet, typed from
its printed pages (307 and 308) and not from opcodes.tsv: opcode, mnemonic, clocks and bytes of every instruction the
manufacturer documents. The comparison finds a typing error in either list.
"""
import os
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import asm6309  # noqa: E402

OPCODES = asm6309.load_opcodes(os.path.join(HERE, 'opcodes.tsv'))

# "first opcode: mnemonics (- unused); clocks; bytes", one row of sixteen (or fewer) opcodes a line. One clocks figure
# or one byte count stands for the whole row.
HITACHI_TABLE_10 = '''
00: NEG - - COM LSR - ROR ASR ASL ROL DEC - INC TST JMP CLR; 6 6 6 6 6 6 6 6 6 6 6 6 6 6 3 6; 2
12: NOP SYNC - - LBRA LBSR - DAA ORCC - ANDCC SEX EXG TFR; 2 4 0 0 5 9 0 2 3 0 3 2 8 6; 1 1 0 0 3 3 0 1 2 0 2 1 2 2
20: BRA BRN BHI BLS BCC BCS BNE BEQ BVC BVS BPL BMI BGE BLT BGT BLE; 3; 2
30: LEAX LEAY LEAS LEAU PSHS PULS PSHU PULU; 4 4 4 4 5 5 5 5; 2
39: RTS ABX RTI CWAI MUL - SWI; 5 3 15 20 11 0 19; 1 1 1 2 1 0 1
40: NEGA - - COMA LSRA - RORA ASRA ASLA ROLA DECA - INCA TSTA - CLRA; 2; 1
50: NEGB - - COMB LSRB - RORB ASRB ASLB ROLB DECB - INCB TSTB - CLRB; 2; 1
60: NEG - - COM LSR - ROR ASR ASL ROL DEC - INC TST JMP CLR; 6 6 6 6 6 6 6 6 6 6 6 6 6 6 3 6; 2
70: NEG - - COM LSR - ROR ASR ASL ROL DEC - INC TST JMP CLR; 7 7 7 7 7 7 7 7 7 7 7 7 7 7 4 7; 3
80: SUBA CMPA SBCA SUBD ANDA BITA LDA - EORA ADCA ORA ADDA CMPX BSR LDX -; 2 2 2 4 2 2 2 0 2 2 2 2 4 7 3 0; 2 2 2 3 2 2 2 0 2 2 2 2 3 2 3 0
90: SUBA CMPA SBCA SUBD ANDA BITA LDA STA EORA ADCA ORA ADDA CMPX JSR LDX STX; 4 4 4 6 4 4 4 4 4 4 4 4 6 7 5 5; 2
A0: SUBA CMPA SBCA SUBD ANDA BITA LDA STA EORA ADCA ORA ADDA CMPX JSR LDX STX; 4 4 4 6 4 4 4 4 4 4 4 4 6 7 5 5; 2
B0: SUBA CMPA SBCA SUBD ANDA BITA LDA STA EORA ADCA ORA ADDA CMPX JSR LDX STX; 5 5 5 7 5 5 5 5 5 5 5 5 7 8 6 6; 3
C0: SUBB CMPB SBCB ADDD ANDB BITB LDB - EORB ADCB ORB ADDB LDD - LDU -; 2 2 2 4 2 2 2 0 2 2 2 2 3 0 3 0; 2 2 2 3 2 2 2 0 2 2 2 2 3 0 3 0
D0: SUBB CMPB SBCB ADDD ANDB BITB LDB STB EORB ADCB ORB ADDB LDD STD LDU STU; 4 4 4 6 4 4 4 4 4 4 4 4 5 5 5 5; 2
E0: SUBB CMPB SBCB ADDD ANDB BITB LDB STB EORB ADCB ORB ADDB LDD STD LDU STU; 4 4 4 6 4 4 4 4 4 4 4 4 5 5 5 5; 2
F0: SUBB CMPB SBCB ADDD ANDB BITB LDB STB EORB ADCB ORB ADDB LDD STD LDU STU; 5 5 5 7 5 5 5 5 5 5 5 5 6 6 6 6; 3
1021: LBRN LBHI LBLS LBCC LBCS LBNE LBEQ LBVC LBVS LBPL LBMI LBGE LBLT LBGT LBLE; 5; 4
103F: SWI2; 20; 2
1083: CMPD; 5; 4
108C: CMPY - LDY; 5 0 4; 4
1093: CMPD; 7; 3
109C: CMPY - LDY STY; 7 0 6 6; 3
10A3: CMPD; 7; 3
10AC: CMPY - LDY STY; 7 0 6 6; 3
10B3: CMPD; 8; 4
10BC: CMPY - LDY STY; 8 0 7 7; 4
10CE: LDS; 4; 4
10DE: LDS STS; 6; 3
10EE: LDS STS; 6; 3
10FE: LDS STS; 7; 4
113F: SWI3; 20; 2
1183: CMPU; 5; 4
118C: CMPS; 5; 4
1193: CMPU; 7; 3
119C: CMPS; 7; 3
11A3: CMPU; 7; 3
11AC: CMPS; 7; 3
11B3: CMPU; 8; 4
11BC: CMPS; 8; 4
'''


def assemble(text, **defines):
    with tempfile.NamedTemporaryFile('w', suffix='.asm', delete=False) as f:
        f.write(text)
    try:
        return asm6309.Assembler(OPCODES, (), defines).assemble(f.name)
    finally:
        os.unlink(f.name)


def code(text):
    a = assemble(text)
    return bytes(a.memory[k] for k in sorted(a.memory)).hex().upper()


def clocks(line):
    return next(c for _w, _a, _b, c, _l in assemble(line).listing if c)


class TheTable(unittest.TestCase):
    def test_equals_the_manufacturers_table(self):
        printed = {}
        for row in HITACHI_TABLE_10.strip().splitlines():
            first, rest = row.split(':')
            names, cycles, length = (part.split() for part in rest.split(';'))
            for i, name in enumerate(names):
                if name != '-':
                    printed[int(first, 16) + i] = (name, int(cycles[min(i, len(cycles) - 1)]),
                                                   int(length[min(i, len(length) - 1)]))
        ours = {}
        with open(os.path.join(HERE, 'opcodes.tsv'), encoding='ascii') as f:
            for line in f:
                op, name, _mode, cpu, length, emul, _native, _note = line.split('\t')
                if not line.startswith('#') and cpu == '6809':
                    ours[int(op, 16)] = (asm6309.SYNONYMS.get(name, name), int(emul), int(length))
        self.assertEqual(ours, printed)

    def test_native_mode_is_never_slower_but_for_the_interrupts(self):
        for name, modes in OPCODES.items():
            if name not in ('RTI', 'CWAI', 'SWI', 'SWI2', 'SWI3'):
                for _op, _cpu, emul, native in modes.values():
                    self.assertLessEqual(native, emul, name)


class Encoding(unittest.TestCase):
    """The examples are worked out by hand from the post-byte tables; several are printed in The 6309 Book."""

    def check(self, text, expected):
        self.assertEqual(code(' ' + text), expected.replace(' ', ''), text)

    def test_indexed(self):
        for text, expected in [('LDA ,X', 'A6 84'), ('LDA 5,Y', 'A6 25'), ('LDA -16,U', 'A6 50'), ('LDA 16,S', 'A6 E8 10'),
                               ('LDA -129,X', 'A6 89 FF7F'), ('LDB ,X+', 'E6 80'), ('LDD ,Y++', 'EC A1'),
                               ('STB ,-U', 'E7 C2'), ('STD ,--S', 'ED E3'), ('LDA B,X', 'A6 85'), ('LDA A,S', 'A6 E6'),
                               ('LDX D,Y', 'AE AB'), ('LDA [,X]', 'A6 94'), ('LDA [,Y++]', 'A6 B1'),
                               ('LDA [2,U]', 'A6 D8 02'), ('JMP [$1234]', '6E 9F 1234'), ('LDA E,X', 'A6 87'),
                               ('LDA F,U', 'A6 CA'), ('LDA W,S', 'A6 EE'), ('LDA ,W', 'A6 8F'), ('LDA 4,W', 'A6 AF 0004'),
                               ('LDD ,W++', 'EC CF'), ('LDD ,--W', 'EC EF'), ('LDA [,W]', 'A6 90'),
                               ('LEAX *,PCR', '30 8D FFFC'), ('LDY *,PCR', '10AE 8D FFFB')]:
            self.check(text, expected)

    def test_6309(self):
        for text, expected in [('LDQ #$0456B56A', 'CD 0456B56A'), ('MULD #$1001', '118F 1001'), ('DIVD #$60', '118D 60'),
                               ('TFM X+,U+', '1138 13'), ('TFM X-,Y-', '1139 12'), ('TFM S,Y+', '113B 42'),
                               ('TFM X+,Y', '113A 12'), ('ADDR Y,X', '1030 21'), ('TFR 0,E', '1F CE'), ('LDMD #1', '113D 01'), ('BITMD #$40', '113C 40'),
                               ('OIM #$93,3,X', '61 93 03'), ('AIM #$0F,$0E00', '72 0F 0E00'), ('LDBT CC.0,<$20.4', '1136 20 20'),
                               ('BAND B.7,<$21.2', '1130 97 21'), ('PSHSW', '1038'), ('CMPR X,Y', '1037 12')]:
            self.check(text, expected)

    def test_stack_and_branches(self):
        self.check('PSHS D,DP,X,U', '34 5E')
        self.check('PULU A,S,PC', '37 C2')
        self.assertEqual(code('L NOP\n BRA L\n LBNE L\n LBRA L\n BSR L'), '12' '20FD' '1026FFF9' '16FFF6' '8DF4')

    def test_direct_page(self):
        self.assertEqual(code('V EQU $1234\n SETDP $12\n LDA V\n LDA >V\n LDA <V\n LDA W1\nW1 EQU $1235'),
                         '9634' 'B61234' '9634' 'B61235')

    def test_errors(self):
        for text in (' LDA', ' LDA #300', ' PSHS S', ' TFM X+,W+', ' TFR A,X', ' FOO', ' CPU 6809\n LDE #1',
                     ' CPU 6809\n LDA E,X', ' CPU 6809\n TFR W,X', ' LDA NOWHERE', 'A1 NOP\nA1 NOP', ' BRA *+200',
                     ' IF 1', ' ERROR "stop"'):
            with self.assertRaises(asm6309.AsmError, msg=text):
                assemble(text)


class Counting(unittest.TestCase):
    def test_clocks(self):
        for line, expected in [(' LDA <1', (4, 3)), (' LDD 1,X', (6, 6)), (' LDD ,X++', (8, 7)), (' LDA D,X', (8, 6)),
                               (' PSHS D,X,Y', (11, 10)), (' LDA 1000,X', (8, 7)), (' LDA [,X]', (7, 7)),
                               (' LBNE *', (6, 5)), (' LDA W,X', (8, 5)), (' LDA [1000,W]', (9, 9)), (' LDA 1000,W', (9, 6)), (' RTS', (5, 4))]:
            self.assertEqual(clocks(line), expected, line)

    def test_fragments(self):
        a = assemble(' ;@ loop\n LDB #4\n;@ x4\nL DECB\n BNE L\n;@ end\n NOP')
        self.assertEqual([(f['name'], f['bytes'], f['emul'], f['native']) for f in a.fragments], [('loop', 5, 22, 18)])

    def test_prefix(self):
        a = assemble('K EQU 7\n PREFIX W\nK EQU 1\nL LDA #K\n BRA L\n PREFIX B\nL LDA #K\n BRA L\n PREFIX\n LDA #W_K')
        self.assertEqual(bytes(a.memory[k] for k in sorted(a.memory)).hex(), '860120fc' '860720fc' '8601')

    def test_macros_and_conditions(self):
        a = assemble('SAVE MACRO\n PSHS \\1,\\2\n.L\\@ BRA .L\\@\n ENDM\n IF FAST==1\n SAVE A,B\n ELSE\n ERROR "no"\n'
                     ' ENDIF\n SAVE X,Y', FAST=1)
        self.assertEqual(bytes(a.memory[k] for k in sorted(a.memory)).hex(), '340620fe' '343020fe')


    def test_a_macro_in_a_part_left_out(self):
        a = assemble(' IF FAST==1\nTAKE MACRO\n BEQ .n0\\@\n.n0\\@\n ENDM\n ENDIF\n NOP', FAST=0)
        self.assertEqual(bytes(a.memory[k] for k in sorted(a.memory)).hex(), '12')

if __name__ == '__main__':
    unittest.main()
