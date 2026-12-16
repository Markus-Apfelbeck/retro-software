;==============================================================================
; pst-t4.asm - CalcSim Chess C64's Texel-tuned piece-square set t4 (TUNED = 4)
;
; Data, not code. The material values and the two piece-square pages of
; CalcSim Chess C64's set t4, whose values were fitted to game results by Texel's
; tuning method [1] on the C64 side. The file was generated from CalcSim Chess C64's
; source by a converter that repacks the 6510 layout into 0x88 rows (rank 1
; first, white's view); the integers are CalcSim Chess C64's unchanged, which node
; identity requires. Used by the earlier feature sets; 2026.1 uses t11.
; The pages are data in ZB2's piece-free pages (core.asm, vars.asm).
;
; [1] Chess Programming Wiki, "Texel's Tuning Method",
;     https://www.chessprogramming.org/Texel%27s_Tuning_Method
;==============================================================================
VALP EQU 100
VALN EQU 320
VALB EQU 324
VALR EQU 491
VALQ EQU 902
        ORG     PSTPG1
PSTDAT:
        DB    0,    0,    0,    0,    0,    0,    0,    0,  -41,  -16,  -21,  -17,  -13,  -12,  -26,  -45   ; P | N rank 1
        DB  -20,   -6,  -22,  -61,  -45,    1,    7,  -18,  -25,  -19,   10,   -3,  -16,  -13,  -22,  -16   ; P | N rank 2
        DB  -14,   -4,  -17,   -9,   -8,  -10,    7,   -8,  -25,    4,  -13,   -3,   12,    1,   -5,  -42   ; P | N rank 3
        DB  -10,    1,  -12,   20,   24,   -5,    6,  -11,  -22,   -1,    6,    8,    2,   -6,    0,   -5   ; P | N rank 4
        DB    1,    4,  -11,   29,   36,    6,   -2,   10,   -7,   -9,    7,    8,    6,   22,   -6,  -15   ; P | N rank 5
        DB   17,   16,   30,   47,   63,   35,   18,   32,  -23,    3,    6,    9,    7,    3,    0,  -23   ; P | N rank 6
        DB   60,   71,   69,   83,  100,   65,   94,   65,  -37,  -27,   -8,    1,    3,    3,  -16,  -31   ; P | N rank 7
        DB    0,    0,    0,    0,    0,    0,    0,    0,  -63,  -35,  -32,  -26,  -26,  -25,  -37,  -58   ; P | N rank 8
        DB  -12,   -3,  -19,    0,   -7,  -25,   -2,    0,  -14,   -8,   -8,   -1,   -1,    1,  -17,  -30   ; B | R rank 1
        DB   -5,  -21,    6,   -1,    0,   -7,    8,   -5,   -4,   -4,   -4,   -4,    0,   -2,  -11,  -16   ; B | R rank 2
        DB  -15,    2,    4,    7,   -1,    8,    8,    3,   -3,   -4,    1,    1,    1,    7,    1,  -11   ; B | R rank 3
        DB    2,    2,    2,   -2,    4,    1,    1,   -7,    2,    0,    3,    3,    2,   11,    0,    0   ; B | R rank 4
        DB   -5,    1,   -5,    4,    6,    1,   -2,   -4,   -3,    0,    3,    5,    5,    7,   -4,    0   ; B | R rank 5
        DB   -3,    1,   -2,   -1,    6,    0,    6,   -5,    4,    8,    5,    4,    4,    8,    3,    5   ; B | R rank 6
        DB  -10,   -8,   -1,   -2,    2,    5,   -3,   -3,    7,    5,    6,    8,    7,    8,    4,    7   ; B | R rank 7
        DB   -7,   -3,   -3,   -7,   -7,   -6,   -3,  -12,    5,    2,    2,    4,    4,    3,    2,    2   ; B | R rank 8
        ASSERT  $ = PSTPG1 + 256
        ORG     PSTPG2
KPST:
        DB   -9,   -6,   -4,   -7,   -3,   -6,   -7,  -13,   12,    6,    5,    0,   13,   13,   23,   23   ; Q | K rank 1
        DB   -4,   -2,    1,    1,   -3,    0,   -5,   -4,   17,   15,   -1,    2,    1,   11,   20,   26   ; Q | K rank 2
        DB   -5,   -7,   -2,   -2,   -4,   -3,    0,   -5,  -11,  -19,  -20,  -20,  -20,  -16,  -15,  -11   ; Q | K rank 3
        DB    2,   -1,    1,   -2,    3,    5,    1,   -2,  -20,  -30,  -30,  -39,  -39,  -30,  -30,  -21   ; Q | K rank 4
        DB   -1,   -2,   -3,   -2,    2,    2,    0,    0,  -30,  -39,  -40,  -49,  -48,  -40,  -40,  -30   ; Q | K rank 5
        DB   -4,   -3,   -1,   -1,   -2,    1,   -1,   -1,  -30,  -40,  -40,  -50,  -50,  -40,  -40,  -30   ; Q | K rank 6
        DB   -6,   -4,   -2,   -1,   -2,   -1,   -2,   -4,  -30,  -40,  -40,  -50,  -50,  -40,  -40,  -30   ; Q | K rank 7
        DB   -9,   -5,   -4,   -4,   -4,   -5,   -6,  -15,  -30,  -40,  -40,  -50,  -50,  -40,  -40,  -30   ; Q | K rank 8
        DB  -43,  -24,  -10,  -20,  -14,  -18,   -5,  -14,    0,    0,    0,    0,    0,    0,    0,    0   ; KE | - rank 1
        DB  -24,  -22,   -5,    0,   -8,    1,   -6,   -4,    0,    0,    0,    0,    0,    0,    0,    0   ; KE | - rank 2
        DB  -27,  -17,   -1,    6,    3,    1,   -4,  -11,    0,    0,    0,    0,    0,    0,    0,    0   ; KE | - rank 3
        DB  -25,   -8,    3,    5,    8,    4,   -2,  -17,    0,    0,    0,    0,    0,    0,    0,    0   ; KE | - rank 4
        DB  -25,   -2,    7,   10,   11,    8,   -5,  -24,    0,    0,    0,    0,    0,    0,    0,    0   ; KE | - rank 5
        DB  -27,   -2,   15,   13,   11,    7,   -9,  -22,    0,    0,    0,    0,    0,    0,    0,    0   ; KE | - rank 6
        DB  -25,  -17,   -2,    2,    3,  -12,  -16,  -25,    0,    0,    0,    0,    0,    0,    0,    0   ; KE | - rank 7
        DB  -41,  -32,  -23,  -13,  -15,  -23,  -30,  -40,    0,    0,    0,    0,    0,    0,    0,    0   ; KE | - rank 8
        ASSERT  $ = PSTPG2 + 256
