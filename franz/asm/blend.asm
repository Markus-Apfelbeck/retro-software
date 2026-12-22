; blend.asm: the static score from material, squares and phase: D, from the side to move. Included three times: as the
; routine EVAL (eval.asm) and in place in the two kinds of quiescence node (search.asm), with a prefix for the labels.
; The rare parts are calls: they do the rest by EVAL's own copy.
        LDB <PHASE
        CMPB #24
        IF EXACT
        LBHS EV0
        CMPB #3
        LBLO EVFEW
        LDX #EVWT-6             ; over 24 phases: 2 * (eg - mg) * weight, the product's high word
        ABX
        ABX
        LDD <EG
        LSLD
        MULD ,X
        JMP EV8
        ELSE
        BHS EV0
        LDX #EVTAB
        LSLB
        ABX
        LDD <EG
        JMP [,X]
        ENDIF
        IF EXACT                ; 32768 * (24 - phase) / 24, phase 3 to 23
EVWT    FDB 28672,27306,25941,24576,23210,21845,20480,19114,17749,16384,15018
        FDB 13653,12288,10922,9557,8192,6826,5461,4096,2730,1365
        ENDIF
EVTAB   FDB EVFEW,EVFEW,EVFEW,EV7,EV7,EV7,EV6,EV6,EV6,EV5,EV5,EV5
        FDB EV4,EV4,EV4,EV3,EV3,EV3,EV2,EV2,EV2,EV1,EV1,EV1
EVP     SUBB <HMC
        SBCA #0
        SUBB <HMC
        SBCA #0
        CMPD #150
        BGE EVSIDE
        LDD #150
        BRA EVSIDE
EVM     ADDB <HMC
        ADCA #0
        ADDB <HMC
        ADCA #0
        CMPD #-150
        BLE EVSIDE
        LDD #-150
        BRA EVSIDE
EVMORE  JSR EVEND
        BRA EVOUT
EVFEW   JSR EVDEAD
        BRA EVOUT
EV0     LDD <MG
        BRA EVDONE
EV6     STD <TMP                ; 6/8
        TIMES2
        ADDD <TMP
        BRA EV2
EV7     TIMES2                  ; 7/8 = (8 - 1)/8
        TIMES2
        TIMES2
        SUBD <EG
        BRA EV1
EV5     TIMES2
        TIMES2
        ADDD <EG
        BRA EV1
EV3     TIMES2
        ADDD <EG
EV1     SHIFT1
EV2     SHIFT1
EV4     SHIFT1
EV8     ADDD <MG
EVDONE  CMPX #EVMORE            ; ISEND writes the opcode: JMP when the end game's terms are on, CMPX, which does nothing, when not
EVCLOCK CMPD #150               ; ahead or behind by 150: the clock's pressure
        BGE EVP
        CMPD #-150
        BLE EVM
EVSIDE  TST <BLACKTM
        BEQ EVOUT
        NEGATE
EVOUT   EQU *
