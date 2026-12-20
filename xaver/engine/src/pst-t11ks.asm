;==============================================================================
; pst-t11ks.asm - t11 with the king-side pawn deltas "ks" (TUNED = 11, FTP, PSTV = 2)
;
; The same set as pst-t11.asm except the middle-game pawn table: a pawn on g3
; -12, on g4, g5, h4 or h5 -20 (CalcSim Chess C64's "ks" deltas: the king-side
; pawns that leave the castled king's shield cost more in the middle game).
;
; Data, not code: the set 2026.1 plays with. Middle-game and end-game material
; values and piece-square pages of CalcSim Chess C64's set t11, Texel-tuned [1] on the
; C64 side for its tapered evaluation (LEO III onwards). The file was
; generated from CalcSim Chess C64's source by a converter that repacks the 6510 layout
; into 0x88 rows (rank 1 first, white's view) and moves the king's and the
; queen's end-game tables into KPST's upper half, where FTP reads them; the
; integers are CalcSim Chess C64's unchanged, which node identity requires. The pages
; are data in ZB2's piece-free pages (core.asm, vars.asm).
;
; [1] Chess Programming Wiki, "Texel's Tuning Method",
;     https://www.chessprogramming.org/Texel%27s_Tuning_Method
;==============================================================================
VALP EQU 100
VALN EQU 357
VALB EQU 384
VALR EQU 479
VALQ EQU 919
VALNE EQU 285
VALBE EQU 294
VALRE EQU 498
VALQE EQU 941
        ORG     PSTPG1
PSTDAT:
        DB    0,    0,    0,    0,    0,    0,    0,    0,  -36,  -44,  -29,  -10,  -17,  -23,  -44,  -30   ; P | N rank 1
        DB  -45,  -27,  -38,  -60,  -30,    3,   40,   -1,  -18,  -21,  -22,  -26,  -16,  -10,  -22,  -13   ; P | N rank 2
        DB  -38,  -22,  -33,  -22,  -16,  -15,   28,    8,  -34,  -24,   -9,   -2,   13,  -11,   -5,  -39   ; P | N rank 3
        DB  -39,  -18,  -27,    6,    8,   -3,   11,  -21,  -17,    2,    0,    4,    4,   -5,    3,  -12   ; P | N rank 4
        DB  -22,  -11,   -7,    8,   28,   -5,  -11,  -17,  -22,    2,   20,   18,   11,   42,   -6,   -3   ; P | N rank 5
        DB  -11,   -3,   10,   35,   46,   27,   15,    8,  -19,    4,   15,   16,   21,    9,    4,  -13   ; P | N rank 6
        DB   69,   73,   68,   77,   97,   64,   88,   60,  -34,  -19,    6,    5,    6,    1,  -10,  -31   ; P | N rank 7
        DB    0,    0,    0,    0,    0,    0,    0,    0,  -59,  -33,  -29,  -22,  -21,  -24,  -35,  -57   ; P | N rank 8
        DB  -16,    1,  -15,  -11,  -13,  -21,   -1,   -6,  -12,   -5,   -4,   -1,   -5,   -6,  -13,  -10   ; B | R rank 1
        DB   -1,  -10,   -3,  -12,   -9,   -6,   -4,    4,  -24,   -8,   -3,   -1,   -1,   -1,  -10,  -41   ; B | R rank 2
        DB  -23,    9,   -8,    9,    0,    4,    8,   -1,  -22,   -8,  -13,   -1,   -7,   -2,    3,  -20   ; B | R rank 3
        DB   -3,   -3,   11,   13,   13,    9,   -4,   -8,  -18,   -1,   -8,    7,    5,    5,   -8,    3   ; B | R rank 4
        DB   -4,   -5,    4,   13,   10,   13,    1,    5,   -6,    0,    1,   11,    6,   12,   -3,   -3   ; B | R rank 5
        DB   -2,   -6,    6,   15,    3,   -1,    7,   10,    9,   10,   11,   13,    9,   10,    6,    2   ; B | R rank 6
        DB  -15,  -15,    5,   -1,    4,    8,    1,   -1,   14,   19,   13,   23,   13,   19,    6,    5   ; B | R rank 7
        DB   -7,   -3,   -2,   -5,   -5,   -3,   -1,  -13,    7,    4,    8,    7,    6,    3,    2,    1   ; B | R rank 8
        ASSERT  $ = PSTPG1 + 256
        ORG     PSTPG2
KPST:
        DB   -9,   -4,   -9,   -1,   -6,   -5,   -7,  -13,   17,   -2,    2,  -10,    0,   10,   48,   38   ; Q | K rank 1
        DB  -14,   -7,   -2,   -6,   -4,   -4,  -10,   -2,   14,   11,    0,  -14,   -9,    7,   31,   40   ; Q | K rank 2
        DB  -14,   -6,   -1,   -3,    6,    6,   -3,   -2,   -9,  -19,  -28,  -26,  -28,  -15,  -10,   -9   ; Q | K rank 3
        DB  -15,  -10,   -3,   -5,    2,    4,    2,    3,  -19,  -31,  -25,  -37,  -44,  -34,  -33,  -20   ; Q | K rank 4
        DB   -8,   -8,    3,   -3,    2,    4,    1,   15,  -29,  -39,  -44,  -45,  -43,  -43,  -36,  -28   ; Q | K rank 5
        DB   -8,   -1,   -3,   -2,    7,   10,    3,   15,  -29,  -40,  -42,  -50,  -52,  -39,  -39,  -29   ; Q | K rank 6
        DB  -14,  -10,   -6,   -2,   -5,    2,    3,    4,  -30,  -39,  -39,  -49,  -50,  -39,  -40,  -30   ; Q | K rank 7
        DB   -8,    0,   -3,    0,    2,   -3,   -5,   -8,  -29,  -39,  -39,  -50,  -50,  -40,  -40,  -30   ; Q | K rank 8
        DB  -30,  -17,   -6,  -24,  -18,  -20,  -24,  -23,   -9,   -6,   -4,  -20,   -8,   -5,   -7,   -9   ; KE2 | QE2 rank 1
        DB  -28,  -19,  -13,   -6,   -7,   -8,  -13,  -22,   -6,   -5,   -8,   -3,   -1,   -5,   -6,   -1   ; KE2 | QE2 rank 2
        DB  -29,  -14,   -6,    4,    3,    4,   -3,   -6,   -6,  -10,    0,   -1,   -1,   -3,   -4,   -3   ; KE2 | QE2 rank 3
        DB  -16,  -11,    4,    3,    9,    9,    8,   -5,   -3,    2,   -3,    1,   -1,    5,    0,    0   ; KE2 | QE2 rank 4
        DB  -23,    3,    4,    1,    7,    9,    6,  -17,    1,   -3,   -1,    0,    4,    2,    3,    3   ; KE2 | QE2 rank 5
        DB  -22,    2,   -3,   -2,    4,    5,   -3,  -16,   -3,   -2,   -1,   -2,    0,    5,   -1,    4   ; KE2 | QE2 rank 6
        DB  -22,  -12,   -2,   -3,   -1,   -8,   -9,  -22,   -8,   -1,    2,    0,    0,    0,   -1,   -2   ; KE2 | QE2 rank 7
        DB  -35,  -25,  -18,  -12,  -14,  -21,  -29,  -40,   -4,   -1,    0,   -2,    2,    0,   -3,   -7   ; KE2 | QE2 rank 8
        ASSERT  $ = PSTPG2 + 256
        ORG     PSTPG3
PST2:
        DB    0,    0,    0,    0,    0,    0,    0,    0,  -35,  -37,  -18,   -7,  -14,  -30,  -28,  -33   ; PE | NE rank 1
        DB   -3,    3,   11,  -60,  -51,   -3,   -9,  -16,  -20,  -16,  -12,  -10,  -14,   -6,  -15,  -18   ; PE | NE rank 2
        DB  -16,   -6,  -18,   -9,   -6,   -6,   -5,  -17,  -20,  -10,   -4,   -1,    4,   -7,   -4,  -38   ; PE | NE rank 3
        DB  -13,    6,   -4,  -23,   -9,   -2,   -7,  -11,  -18,   -5,   -6,   -3,    8,   -8,    1,   -8   ; PE | NE rank 4
        DB    7,   24,   -7,    2,   -4,   12,    2,  -14,  -21,   -4,   -2,    5,    8,    3,  -11,   -3   ; PE | NE rank 5
        DB   34,   34,   32,   31,   33,   21,   10,   15,  -19,   -4,   -1,   -1,    3,    4,   -3,  -20   ; PE | NE rank 6
        DB   55,   83,   65,   66,   88,   55,   84,   55,  -31,  -17,   -6,    2,   -1,    2,   -9,  -27   ; PE | NE rank 7
        DB    0,    0,    0,    0,    0,    0,    0,    0,  -60,  -29,  -23,  -17,  -16,  -23,  -34,  -58   ; PE | NE rank 8
        DB  -10,   -4,  -19,   -5,  -12,  -22,   -3,   -8,   -6,    0,    2,    1,    1,   -2,    3,  -17   ; BE | RE rank 1
        DB   -3,   -5,    0,   -7,   -1,   -3,   -9,   -8,  -12,   -6,   -3,    4,   -5,   -8,   -3,  -14   ; BE | RE rank 2
        DB  -11,   -2,    8,    1,    7,   -4,  -14,    7,   -6,    0,   -4,    2,   -4,   -2,   -3,  -15   ; BE | RE rank 3
        DB    1,    4,    7,    1,    0,   -1,    5,   -8,   -3,   -1,    4,    2,    0,   -3,   -1,   -7   ; BE | RE rank 4
        DB   -5,    4,   -4,    0,    3,    2,    1,   -3,   -4,   -5,    4,    7,    4,    3,   -1,    0   ; BE | RE rank 5
        DB   -4,    2,    1,    1,   -6,   -1,    2,    0,    8,   10,    5,    8,    5,    5,    1,    1   ; BE | RE rank 6
        DB    1,   -2,    3,   -2,   -3,    0,   -3,   -6,    9,    6,    6,    6,    6,    1,    7,   -2   ; BE | RE rank 7
        DB   -6,   -1,   -5,   -6,   -6,   -7,    0,   -6,    5,    7,    9,   10,    6,    4,    3,    2   ; BE | RE rank 8
        ASSERT  $ = PSTPG3 + 256
