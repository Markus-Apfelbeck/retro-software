;==============================================================================
; fitted.asm - the search's margins, reductions and late moves as one fit over all of them by games of the engine's C model left them (core.asm FTUN),
; a set for each machine; with FPHAS a second one, X..., for the root's full middle game. Everything that such a fit changes stands here.
;==============================================================================
        IF MACH = 1
        DEFINE LMIN 3
        DEFINE RFM1 56
        DEFINE RFM2 174
        DEFINE RFM3 237
        DEFINE FUTM 20
        DEFINE FUT2 258
        DEFINE RAZ2 516
        DEFINE RAZ3 641
        DEFINE NMARG 75
        DEFINE NULE 6
        DEFINE QDELTA 40
        ELSE
        DEFINE LMIN 2
        DEFINE RFM1 45
        DEFINE RFM2 107
        DEFINE RFM3 231
        DEFINE FUTM 62
        DEFINE FUT2 167
        DEFINE RAZ2 255
        DEFINE RAZ3 530
        DEFINE NMARG 107
        DEFINE NULE 8
        DEFINE QDELTA 183
        ENDIF
        IF FPHAS
        DEFINE XRFM1 34
        DEFINE XRFM2 121
        DEFINE XRFM3 197
        DEFINE XFUTM 56
        DEFINE XFUT2 273
        DEFINE XRAZ2 601
        DEFINE XRAZ3 464
        DEFINE XNMARG 111
        DEFINE XNULE 25
        DEFINE XQDELTA 142
        DEFINE XASPW 95
        DEFINE XTEMPO 15
        ENDIF
        MACRO   FITLMR                  ; LMRTT (init1.asm): per row of DEPTH the first moves reduced by 1, 2 and 3
        IF N48Z
        DB 3, 6, 19,  32, 32, 32,  6, 32, 32,  7, 11, 32,  3, 4, 32,  3, 5, 32,  3, 6, 24
        ELSEIF MACH = 1
        DB 32, 32, 32,  32, 32, 32,  3, 32, 32,  5, 17, 32,  4, 8, 32,  4, 6, 32,  4, 6, 24,  4, 5, 19
        ELSE
        DB 32, 32, 32,  32, 32, 32,  3, 32, 32,  5, 27, 32,  4, 12, 32,  4, 7, 32,  4, 3, 24,  4, 5, 19
        ENDIF
        ENDM
        MACRO   FITLATE                 ; LATEN (ask.asm): the moves before the late ones, by DEPTH
        db      5,9,6
        ENDM
        MACRO   FITPHAS                 ; the same three of the two sets
        PHASB   LATEN, 5, 5
        PHASB   LATEN + 1, 9, 8
        PHASB   LATEN + 2, 6, 8
        ENDM
        MACRO   FITLIST                 ; the reductions that differ between the two sets
; LMRT: 32 x DEPTH + the move's number, where the two sets of borders (init1.asm LMRTT; the other's 32,32,32 32,32,32 4,32,32 2,17,32 3,4,32 3,6,32 3,3,24 3,3,19) differ;
; 0E3h stands in both lists: none or two
.l1:    db      43h, 62h, 63h, 64h, 83h, 0A3h, 0E3h
PHAS1   EQU     $ - .l1
.l2:    db      71h, 72h, 73h, 74h, 75h, 76h, 77h, 78h, 79h, 7Ah
        db      84h, 85h, 86h, 87h, 88h, 89h, 8Ah, 8Bh, 0A6h, 0C3h, 0E3h, 0E4h
PHAS2   EQU     $ - .l2
        ENDM
