; table.asm: the transposition table. (c/table.c)
;
; Buckets of two entries of 8 bytes: check (2: the key's third and fourth byte), move, score, info (age, bound, depth),
; one byte free. BANKS = 0: LEO's geometry with two banks, for the comparison with LEO: 512 buckets in the first 8 KB. Else
; BANKS banks of 8 KB behind the window, a power of two.

BOUNDU  EQU $20
BOUNDL  EQU $40
BOUNDX  EQU $60
E_MOVE  EQU 2
E_SCORE EQU 4
E_INFO  EQU 6
WINDOW  EQU $C000
BANKREG EQU $FFA6
; The table's first block: 0 on the test machine. In the program (128 KB: blocks $30 to $3F, the screen in $30 to $33, the search and
; the program in $38 to $3F) its own block $3E, or four from $34; 32 banks take blocks 0 to $1F of a 512 KB machine.
TBASE   EQU PROGRAM*((BANKS==0)*$3E+(BANKS==4)*$34)

; TCLEAR: empty table. The machine's score 0 is LEO's word $8000, which an empty entry never shows (its depth is 0).
TCLEAR  LDA #TBANKS-1
TC1     EQU *
        IF TBASE
        PSHS A
        ORA #TBASE
        STA >BANKREG
        PULS A
        ELSE
        STA >BANKREG
        ENDIF
        LDX #WINDOW
        LDU #0
TC2     STU ,X++
        CMPX #WINDOW+$2000
        BNE TC2
        DECA
        BPL TC1
        CLR >AGE
        RTS

; TBUCKET: X = the node's bucket.
TBUCKET EQU *
        IF BANKS
        LDA <KEY
        ANDA #BANKS-1
        IF TBASE
        ORA #TBASE
        ENDIF
        STA >BANKREG
        LDD <KEY+1
        ANDA #$1F
        ANDB #$F0
        ORA #WINDOW>>8
        TFR D,X
        RTS
        ELSE
        IF TBASE
        LDA #TBASE
        STA >BANKREG
        ELSE
        CLR >BANKREG
        ENDIF
        LDA <KEY+1              ; bucket = key byte 0, bank = bit 0 of byte 1: 16 bytes each
        LSRA
        LDA <KEY
        LDB #0
        RORA
        RORB
        LSRA
        RORB
        LSRA
        RORB
        LSRA
        RORB                    ; (bank : byte 0) * 16
        ORA #WINDOW>>8
        TFR D,X
        RTS
        ENDIF

; PROBE: TTMOVE = the entry's move or $FFFF. Z clear: the entry decides the node, its score in D (and SCORE).
PROBE   LDD #$FFFF
        STD <TTMOVE
        BSR TBUCKET
        LDD <KEY+2
        CMPD ,X
        BEQ PR1
        LEAX 8,X
        CMPD ,X
        BEQ PR1
PRNO    CLRA                    ; Z set
        RTS
PR1     LDD E_MOVE,X
        STD <TTMOVE
        LDA E_INFO,X
        STA <TMP
        ANDA #$1F
        CMPA <DEPTH
        BLO PRNO
        LDD E_SCORE,X
        BEQ PRNO                ; a draw may hang on the way here
        CMPD #-MATEB            ; mates are stored as seen from the entry's node
        BLE PR3
        CMPD #MATEB
        BGE PR4
PR2     STD <SCORE
        LDA <TMP
        ANDA #$60
        BEQ PRNO
        CMPA #BOUNDL
        BEQ PR5
        BLO PR6
        LDD <ALPHA              ; exact: only at a null window
        ADDD #1
        CMPD <BETA
        BNE PRNO
        LDD <SCORE
        CMPD <ALPHA
        BLE PRALPHA
        CMPD <BETA
        BGE PRBETA
        BRA PRYES
PR3     STD <SCORE
        BSR PLYNO
        ADDD <SCORE
        BRA PR2
PR4     STD <SCORE
        BSR PLYNO
        COMA
        NEGB
        SBCA #255
        ADDD <SCORE
        BRA PR2
PR5     LDD <SCORE
        CMPD <BETA
        BLT PRNO
PRBETA  LDD <BETA
        BRA PRYES
PR6     LDD <SCORE
        CMPD <ALPHA
        BGT PRNO
PRALPHA LDD <ALPHA
PRYES   STD <SCORE
        ANDCC #$FB
        RTS
; D = the ply of this page
PLYNO   TFR DP,A
        SUBA #FRAMES>>8
        TFR A,B
        CLRA
        RTS

; TSTORE: SCORE with the bound B (BOUNDU ...) and the move X ($FFFF: none) for the node.
TSTORE  LDA <DEPTH
        IF QUIETT
        ELSE
        BNE TS0
        RTS
        ENDIF
TS0     CMPA #31
        BLS TS1
        LDA #31
TS1     PSHS A
        ORB ,S+
        ORB >AGE
        STB <TMP
        STX <TMP+2
        LDD <SCORE
        CMPD #-MATEB
        BLE TS7
        CMPD #MATEB
        BGE TS8
TS2     STD <TMP+4
        JSR TBUCKET
        LDD <KEY+2
        CMPD ,X
        BEQ TS5
        CMPD 8,X
        BEQ TS4
        LDA E_INFO,X            ; another position: an older entry gives way, else the first slot is kept by depth
        EORA <TMP
        BMI TS6
        LDA E_INFO,X
        ANDA #$1F
        CMPA <DEPTH
        BHI TS3
        LDD ,X
        STD 8,X
        LDD 2,X
        STD 10,X
        LDD 4,X
        STD 12,X
        LDD 6,X
        STD 14,X
        BRA TS6
TS3     LEAX 8,X
        BRA TS6
TS4     LEAX 8,X
TS5     LDD <TMP+2              ; the same position: without a move the old one stays
        CMPD #$FFFF
        BEQ TS6A
TS6     LDD <TMP+2
        STD E_MOVE,X
TS6A    LDD <KEY+2
        STD ,X
        LDD <TMP+4
        STD E_SCORE,X
        LDA <TMP
        STA E_INFO,X
        RTS
TS7     BSR PLYNO
        COMA
        NEGB
        SBCA #255
        ADDD <SCORE
        BRA TS2
TS8     JSR PLYNO
        ADDD <SCORE
        BRA TS2
