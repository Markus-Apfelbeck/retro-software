; engine.asm: the engine's inner work, each piece once as plain MC6809 code and once as HD6309 native code, for
;       python3 tools/asm6309/asm6309.py chess6309/counts/engine.asm --cycles
; The fragments are counting models for the design, White to move, not the program. "09" marks the MC6809 form.
        INCLUDE "defs.asm"
        ORG $4000

; ==== 1. make: the board and the lists ================================================================================
; In: Y = the move's word (from, to). The board holds slots, so a move writes two squares and one list entry.

        CPU 6809
;@ 09 make: board and lists
MB09    LDD ,Y
        STD <MOVE
        LDX #BRD
        LDA A,X                 ; the mover's slot
        STA <MSLOT
        LDA B,X                 ; the victim's
        STA <MCAP
        LDA <MFROM
        CLR A,X
        LDA <MSLOT
        STA B,X
        LDX #PLIST
        STB A,X
;@ end
        CPU 6309
;@ 63 make: board and lists
MB63    LDD ,Y
        STD <MOVE
        LDX #BRD
        LDE A,X
        LDF B,X
        CLR A,X
        STE B,X
        STW <MSLOT              ; slot and victim in one store
        LDX #PLIST
        STB E,X
;@ end

; ==== 2. make: the records of the piece on from and to (X, U) ==========================================================

        CPU 6809
;@ 09 make: record pointers
        LDX #PPAGE
        LDA A,X                 ; (A = the slot)
        CLRB
        TFR D,X
        LDB <MFROM
        ABX
        ABX
        ABX
        ABX
        TFR D,U                 ; A still the page
        LDB <MTO                ; U: 4 * to
        LEAU D,U
        LEAU B,U
        LEAU B,U
        LEAU B,U
;@ end
        CPU 6309
;@ 63 make: record pointers
        LDX #PPAGE
        LDA E,X
        CLRB
        TFR D,X
        TFR D,U
        LDB <MFROM
        ABX
        ABX
        ABX
        ABX
        LDB <MTO
        CLRA
        LSLD
        LSLD
        ADDR D,U
;@ end

; ==== 3. make: the key, parent's frame to child's (Y) ==================================================================

        CPU 6809
;@ 09 make: key 32 bits
        LDD ,X
        EORA ,U
        EORB 1,U
        EORA <KEY
        EORB <KEY+1
        EORA #ZSIDE>>8
        EORB #ZSIDE&255
        STD KEY,Y
        LDD 2,X
        EORA 2,U
        EORB 3,U
        EORA <KEY+2
        EORB <KEY+3
        STD KEY+2,Y
;@ end
        CPU 6309
;@ 63 make: key 32 bits
        LDD ,X
        EORD ,U
        EORD <KEY
        EORD #ZSIDE
        STD KEY,Y
        LDD 2,X
        EORD 2,U
        EORD <KEY+2
        STD KEY+2,Y
;@ end

; ==== 4. make: the two scores =========================================================================================

        CPU 6809
;@ 09 make: scores mg and eg
        LDD <MG
        SUBD RMG,X
        ADDD RMG,U
        STD MG,Y
        LDD <EG
        SUBD REG,X
        ADDD REG,U
        STD EG,Y
;@ end
        CPU 6309
; The same code: D is the only accumulator with a short form, and W would add a clock to each instruction.
;@ 63 make: scores mg and eg
        LDD <MG
        SUBD RMG,X
        ADDD RMG,U
        STD MG,Y
        LDD <EG
        SUBD REG,X
        ADDD REG,U
        STD EG,Y
;@ end

; ==== 5. make: clock, rights, e.p., phase =============================================================================
; The rights are looked up only while there are any (counted as half of the nodes).

        CPU 6809
;@ 09 make: clock, rights, phase
        LDY <CHILD
        LDA <HMC
        INCA
        LDB <CASTL
        STD HMC,Y
        BEQ .none
;@ x0.5
        LDX #CRM
        LDA <MFROM
        ANDB A,X
        LDA <MTO
        ANDB A,X
        CMPB <CASTL
        BEQ .none
;@ x1
.none   LDA #$80
        LDB <PHASE
        STD EPSQ,Y
;@ end
        CPU 6309
;@ 63 make: clock, rights, phase
        LDY <CHILD
        LDA <HMC
        INCA
        LDB <CASTL
        STD HMC,Y
        BEQ .none63
;@ x0.5
        LDX #CRM
        LDW <MOVE
        ANDB E,X
        ANDB F,X
        CMPB <CASTL
        BEQ .none63
;@ x1
.none63 LDA #$80
        LDB <PHASE
        STD EPSQ,Y
;@ end

; ==== 6. a capture's extra work: the victim's key and scores out ======================================================
; Counted on top of 1 to 5; X = the victim's record, made as in 2.

        CPU 6809
;@ 09 make: capture extra
        LDB <MCAP
        LDX #PLIST
        LDA #$80
        STA B,X
        LDX #SLOTPH
        LDA <PHASE
        SUBA B,X
        STA PHASE,Y
        CLR HMC,Y
        LDX #PPAGE
        LDA B,X
        CLRB
        TFR D,X
        LDB <MTO
        ABX
        ABX
        ABX
        ABX
        LDD KEY,Y
        EORA ,X
        EORB 1,X
        STD KEY,Y
        LDD KEY+2,Y
        EORA 2,X
        EORB 3,X
        STD KEY+2,Y
        LDD MG,Y
        SUBD RMG,X
        STD MG,Y
        LDD EG,Y
        SUBD REG,X
        STD EG,Y
;@ end
        CPU 6309
;@ 63 make: capture extra
        LDF <MCAP
        LDX #PLIST
        LDA #$80
        STA F,X
        LDX #SLOTPH
        LDA <PHASE
        SUBA F,X
        STA PHASE,Y
        CLR HMC,Y
        LDX #PPAGE
        LDA F,X
        CLRB
        TFR D,X
        LDB <MTO
        ABX
        ABX
        ABX
        ABX
        LDD KEY,Y
        EORD ,X
        STD KEY,Y
        LDD KEY+2,Y
        EORD 2,X
        STD KEY+2,Y
        LDD MG,Y
        SUBD RMG,X
        STD MG,Y
        LDD EG,Y
        SUBD REG,X
        STD EG,Y
;@ end

; ==== 7. unmake: the board only; the state is the parent's frame, still there =========================================

        CPU 6809
;@ 09 unmake (0.41 captures)
        LDX #BRD
        LDA <MFROM
        LDB <MSLOT
        STB A,X
        LDA <MTO
        LDB <MCAP
        STB A,X
        LDX #PLIST
        LDA <MFROM
        LDB <MSLOT
        STA B,X
        LDB <MCAP
        BEQ .q
;@ x0.41
        LDA <MTO
        STA B,X
;@ x1
.q      RTS
;@ end
        CPU 6309
;@ 63 unmake (0.41 captures)
        LDD <MOVE
        LDW <MSLOT
        LDX #BRD
        STE A,X
        STF B,X
        LDX #PLIST
        STA E,X
        TSTF
        BEQ .q63
;@ x0.41
        STB F,X
;@ x1
.q63    RTS
;@ end

; ==== 8. the same state without frames: an undo stack in memory, saved by make and read back by unmake ===============
; KEY, MG, EG, HMC, CASTL, EPSQ, PHASE: 12 bytes.

        CPU 6809
;@ 09 undo by stack: save and restore 12 bytes
        LDD <KEY
        LDX <KEY+2
        LDU <MG
        PSHS D,X,U
        LDD <EG
        LDX <HMC
        LDU <EPSQ
        PSHS D,X,U
        PULS D,X,U
        STD <EG
        STX <HMC
        STU <EPSQ
        PULS D,X,U
        STD <KEY
        STX <KEY+2
        STU <MG
;@ end
        CPU 6309
;@ 63 undo by stack, LDQ and STQ
        LDQ <KEY
        PSHS D
        PSHSW
        LDQ <MG
        PSHS D
        PSHSW
        LDQ <HMC
        PSHS D
        PSHSW
        PULSW
        PULS D
        STQ <HMC
        PULSW
        PULS D
        STQ <MG
        PULSW
        PULS D
        STQ <KEY
;@ end
;@ 63 undo by TFM, 12 bytes each way
        LDW #12
        LDX #KEY
        LDY #$0B00
        TFM X+,Y+
;@ x18
        BRN *                   ; stands for 12 * 3 clocks of the move, twice: 36 of 54 below
;@ x1
;@ end

; ==== 9. the frame change around a child: call, new page, return ======================================================

        CPU 6809
;@ 09 frame: call the child and come back
        LDA <CHILD
        PSHS DP
        TFR A,DP
        LBSR *
        PULS DP
;@ end
        CPU 6309
;@ 63 frame: call the child and come back
        LDA <CHILD
        PSHS DP
        TFR A,DP
        LBSR *
        PULS DP
;@ end

; ==== 10. generator: captures =========================================================================================
; One slot of the side's list, up to its piece's routine.

        CPU 6809
;@ 09 gen: next slot, live piece
        LDU <SEEPT
        LDB ,U+
        BMI *
        STU <SEEPT
        STB <GFROM
        LDX #BRD
        ABX
        JMP [$1000,U]           ; the routine by slot, set at the root (promotions rewrite it)
;@ end
        CPU 6309
; U stays the list pointer: the moves go out through W.
;@ 63 gen: next slot, live piece
        LDB ,U+
        BMI *
        STB <GFROM
        LDX #BRD
        ABX
        JMP [$1000,U]
;@ end

        CPU 6809
;@ 09 gen: ray step over an empty square
        LDB 34,X
        BNE *
;@ end
        CPU 6309
;@ 63 gen: ray step over an empty square
        LDB 34,X
        BNE *
;@ end
        CPU 6809
;@ 09 gen: ray end, no capture
        LDB 34,X
        BNE *+2
        BITB #ENEMY
        BEQ *
;@ end
        CPU 6309
;@ 63 gen: ray end, no capture
        LDB 34,X
        BNE *+2
        BITB #ENEMY
        BEQ *
;@ end

; A capture found (B = the victim's slot): its word and its order score, two planes.
        CPU 6809
;@ 09 gen: store a capture
        LDU #MVV
        LDA B,U
        ADDA <GATT
        LDU <LEND
        STA ,U
        LEAU 1,U
        STU <LEND
        LDA <GFROM
        TFR A,B
        ADDB #34
        LEAU $1000,U
        STD ,Y++
;@ end
        CPU 6309
;@ 63 gen: store a capture
        LDX #MVV
        LDA B,X
        ADDA <GATT
        PSHS A                  ; the score plane grows down the system stack: an interrupt cannot hurt it
        LDA <GFROM
        LDB #34
        ADDR A,B
        STD ,W++
;@ end

; A quiet move with its history score.
        CPU 6809
;@ 09 gen: store a quiet move
        LDA <GFROM
        TFR A,B
        ADDB #34
        STD ,Y++
        LDA B,U                 ; the piece's history page
        STA [LEND]
        INC <LEND+1
        CMPD <KIL1
        BEQ *
;@ end
        CPU 6309
;@ 63 gen: store a quiet move
        LDA <GFROM
        LDB #34
        ADDR A,B
        STD ,W++
        CMPD <KIL1
        BEQ *
        LDA B,Y
        PSHS A
;@ end

; ==== 11. picking: one entry of the score plane =======================================================================

        CPU 6809
;@ 09 pick: one entry
        CMPA ,X+
        BHS *
;@ end
        CPU 6309
;@ 63 pick: one entry
        CMPA ,X+
        BHS *
;@ end

; ==== 12. does the move give check? (king square, the mover's kind, one table; then the discovered line) ==============

        CPU 6809
;@ 09 check test: no line, no knight
        LDB <MTO
        SUBB <KSQ
        LDX #SATK
        LDA B,X
        LDY #KIND
        LDB <MSLOT
        BITA B,Y
        BNE *
        LDB <MFROM
        SUBB <KSQ
        LDX #DIRT
        LDA B,X
        BNE *
;@ end
        CPU 6309
;@ 63 check test: no line, no knight
        LDD <MOVE
        SUBA <KSQ
        SUBB <KSQ
        LDX #SATK
        LDB B,X
        LDX #KIND
        LDE <MSLOT
        BITB E,X
        BNE *
        LDX #DIRT
        LDA A,X
        BNE *
;@ end

; ==== 13. attack on a square: a ray of three empty squares and the knight's eight =====================================

        CPU 6809
;@ 09 attack: knight's 8 squares
;@ x8
        LDB 31,X
        BITB #ENEMY
        BNE *
;@ end
        CPU 6309
;@ 63 attack: knight's 8 squares
;@ x8
        LDB 31,X
        BITB #ENEMY
        BNE *
;@ end

; ==== 14. exchange: the attackers of a square, one slot that cannot reach it ==========================================

        CPU 6809
;@ 09 see: slot that cannot reach
        LDB ,X+
        BMI *
        LDA B,Y
        BNE *
;@ end
        CPU 6309
;@ 63 see: slot that cannot reach
        LDB ,X+
        BMI *
        LDA B,Y
        BNE *
;@ end

; ==== 15. evaluation: the two scores blended by the phase, the sign, the window =======================================

        CPU 6809
; PHASE in eighths, LEO's form for k = 3: e, 2e, 3e, three shifts right.
;@ 09 eval: blend (k = 3 of 8)
        LDD <EG
        ASLB
        ROLA
        ADDD <EG
        ASRA
        RORB
        ASRA
        RORB
        ASRA
        RORB
        ADDD <MG
        CMPD <BETA
        BGE *
        STD <STAND
;@ end
;@ 09 eval: blend exact, phase 0-24 (two MUL)
        LDA <EG+1
        LDB <PHW
        MUL
        STA <SAVE
        LDA <EG
        LDB <PHW
        MUL
        TST <EG
        BPL .pos
        SUBA <PHW
.pos    ADDB <SAVE
        ADCA #0
        ADDD <MG
        CMPD <BETA
        BGE *
        STD <STAND
;@ end
        CPU 6309
;@ 63 eval: blend (k = 3 of 8)
        LDD <EG
        LSLD
        ADDD <EG
        ASRD
        ASRD
        ASRD
        ADDD <MG
        CMPD <BETA
        BGE *
        STD <STAND
;@ end
;@ 63 eval: blend exact, phase 0-24 (MULD)
        LDD <EG
        MULD <PHW
        ADDD <MG
        CMPD <BETA
        BGE *
        STD <STAND
;@ end

; ==== 16. transposition table: probe of a bucket of two 8-byte entries, and a store ===================================
; Entry: check 2, move 2, score 2, depth and bound 1, age 1.

        CPU 6809
;@ 09 table: probe, miss
        LDA <KEY
        ANDA #$1F
        STA >MMUTT
        LDD <KEY+1
        ANDA #$1F
        ANDB #$F0
        ADDA #TTWIN>>8
        TFR D,X
        LDD <KEY+2
        CMPD ,X
        BEQ *
        CMPD 8,X
        BEQ *
;@ end
        CPU 6309
;@ 63 table: probe, miss
        LDA <KEY
        ANDA #$1F
        STA >MMUTT
        LDD <KEY+1
        ANDD #$1FF0
        ORA #TTWIN>>8
        TFR D,X
        LDD <KEY+2
        CMPD ,X
        BEQ *
        CMPD 8,X
        BEQ *
;@ end
        CPU 6809
;@ 09 table: read a hit
        LDD 2,X
        STD <TTMOVE
        LDD 4,X
        STD <SAVE
        LDD 6,X
        STD <SAVE+2
;@ end
        CPU 6309
;@ 63 table: read a hit
        LDD 2,X
        STD <TTMOVE
        LDQ 4,X
        STQ <SAVE
;@ end
        CPU 6809
;@ 09 table: store an entry
        LDD <KEY+2
        STD ,X
        LDD <TTMOVE
        STD 2,X
        LDD <SAVE
        STD 4,X
        LDD <SAVE+2
        STD 6,X
;@ end
        CPU 6309
;@ 63 table: store an entry
        LDD <KEY+2
        LDW <TTMOVE
        STQ ,X
        LDQ <SAVE
        STQ 4,X
;@ end

; ==== 17. a node's fixed work: count, clock test, window turned for the child, score back =============================

        CPU 6809
;@ 09 node: count, window, score back
        INC >NODES+3            ; the carry is taken up at the clock test, every 16 nodes
        LDA >NODES+3
        BITA #15
        BNE *
        LDY <CHILD
        CLRA
        CLRB
        SUBD <BETA
        STD ALPHA,Y
        CLRA
        CLRB
        SUBD <ALPHA
        STD BETA,Y
        LDA <DEPTH
        DECA
        STA DEPTH,Y
        COMA                    ; the child's score comes back in D: negate it
        NEGB
        SBCA #255
        CMPD <ALPHA
        BLE *
;@ end
        CPU 6309
;@ 63 node: count, window, score back
        INC >NODES+3
        LDA >NODES+3
        BITA #15
        BNE *
        LDY <CHILD
        LDD <BETA
        NEGD
        STD ALPHA,Y
        LDD <ALPHA
        NEGD
        STD BETA,Y
        LDA <DEPTH
        DECA
        STA DEPTH,Y
        NEGD                    ; the child's score, returned in D
        CMPD <ALPHA
        BLE *
;@ end
;@ 63 node: compare with V instead of <ALPHA
        CMPR V,D
        BLE *
;@ end
;@ 63 flag: STBT and LDBT for a node flag
        STBT CC.0,<NFLAGS.3
        LDBT CC.0,<NFLAGS.3
;@ end
        CPU 6809
;@ 09 flag: store the carry in a flag, test it later
        LDB <NFLAGS
        ANDB #$F7
        BCC .c
        ORB #8
.c      STB <NFLAGS
        LDB <NFLAGS
        BITB #8
;@ end
;@ 09 flag: set, clear, flip, test a flag in memory
        LDB <NFLAGS
        ORB #8
        STB <NFLAGS
        LDB <NFLAGS
        ANDB #$F7
        STB <NFLAGS
        LDB <NFLAGS
        EORB #8
        STB <NFLAGS
        LDB <NFLAGS
        BITB #8
;@ end
        CPU 6309
;@ 63 flag: OIM, AIM, EIM, TIM
        OIM #8,<NFLAGS
        AIM #$F7,<NFLAGS
        EIM #8,<NFLAGS
        TIM #8,<NFLAGS
;@ end

; ==== 18. smaller questions of the feature table ======================================================================
        CPU 6809
;@ 09 four squares of a rank empty?
        LDD 1,X
        BNE *
        LDD 3,X
        BNE *
;@ end
        CPU 6309
;@ 63 four squares of a rank empty? LDQ
        LDQ 1,X
        BNE *
;@ end
;@ 63 compare with a direct cell instead of V
        CMPD <ALPHA
        BLE *
;@ end
;@ 63 two flags in one test, bit instructions
        LDBT CC.0,<NFLAGS.3
        BIAND CC.0,<NFLAGS.5
        BCC *
;@ end
        CPU 6809
;@ 09 two flags in one test
        LDB <NFLAGS
        ANDB #$28
        CMPB #8
        BNE *
;@ end
;@ 09 insert into a sorted list: 20 words up by one
        LDX #$1000
        LEAY 2,X
        LDB #20
;@ x20
I1      LDU ,--X
        STU ,--Y
        DECB
        BNE I1
;@ end
        CPU 6309
;@ 63 insert into a sorted list: 20 words up by one, TFM r-,r-
        LDX #$1000
        LEAY 2,X
        LDW #40
        TFM X-,Y-
;@ x40
        BRN *
;@ end
        CPU 6809
;@ 09 weight 8.8 times a count (root tables)
        LDA #37
        LDB #4
        MUL
        STB <SAVE
        LDA #37
        LDB #43
        MUL
        ADDA <SAVE
;@ end
        CPU 6309
;@ 63 weight 8.8 times a count, signed 16 by 16 (MULD)
        LDD #37
        MULD #1067
;@ end
