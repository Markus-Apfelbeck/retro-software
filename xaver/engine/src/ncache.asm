; ncache.asm - the network's values kept by position (NCACH, MACH 2): 2,048 entries in RAM bank 7, which else holds the game's record alone
;
; One evaluation in four repeats a position whose value was made not long ago. NASK looks here before it marks the plies that wait for their
; sums, so a hit leaves them waiting and no tree changes: the value is a function of the men on the board, and so is the key.
;
; The key. The men's 32-bit terms are the engine's Zobrist tables (vars.asm), without castling, en passant and the side to move. The quiescence
; search keeps no key, so one is made when a value is asked for: the key of the last ply whose key stands (from: bit 3 in its record) and the
; terms of the moves since. A castling, a promotion or an en passant capture among them, and the root, take it from the board.
;   key bytes 0 (C'), 1 (B'), 2 (E'), 3 (D') while it is made
;
; Bank 7, all pages: NC7 the code, NCLK a ply's key at the place its record has in UNDO's pages (+0Ch-0Fh; UNDO + 2C0h, which no ply
; reaches, is 0), NCTAB five planes of 8 pages: key bytes 1, 2, 3, the value's low and high byte. Byte 0 and the low 3 bits of byte 1 choose the entry.
; A false hit takes two boards that agree in all 32 bits.
        MACRO   NCKEY                   ; bank 0, part 1
; NCKEY: HL = the asked record + RFROM + 1. Out: as NCGO. NCKEY0: the root, from the board.
NCKEY:  dec     l
        set     3,(hl)
        push    hl
        exx
        ld      bc,0
        ld      d,b
        ld      e,b
        exx
.ply:   ld      c,(hl)
        inc     l
        ld      b,(hl)
        inc     l
        ld      a,(hl)
        and     0C7h
        IF FNCPR
        jp      nz,NCODD                ; no plain move
        ELSE
        jr      nz,NCBRD                ; no plain move
        ENDIF
        inc     l
        ld      e,(hl)                  ; E = the mover
        ld      a,l
        sub     RFROM + 3 - 7
        ld      l,a
        ld      a,(hl)                  ; the man taken
        push    hl
        or      a
        ld      l,b
        call    nz,NCTOG
        ld      a,e
        add     a,VTH
        ld      h,a
        ld      d,a
        ld      a,b
        and     77h
        or      80h
        ld      e,a
        ld      a,c
        and     77h
        or      80h
        ld      l,a
        call    NCMOV
NCBACK: pop     hl
        IF FNCPL
        ld      bc,-(7 + 10h - RFROM)
        add     hl,bc
        ELSE
        ld      a,l
        sub     7 + 10h - RFROM
        ld      l,a
        jr      nc,$ + 3
        dec     h
        ENDIF
        bit     4,h
        jr      z,NCBASE                ; level 0
        bit     3,(hl)
        jr      z,.ply
NCBASE: pop     de
        ld      (TSPS),sp
        ld      sp,TSTK
        ld      a,ZXRAM + NVBANK
        jp      NCGO
NCKEY0: ld      hl,UNDO0 + RFROM
        push    hl
NCBRD:  exx
        ld      bc,0
        ld      d,b
        ld      e,b
        exx
        IF FNCPL
        ld      de,PLIST
        ld      b,32
        ELSE
        ld      hl,BRD
.sq:    ld      a,(hl)
        ENDIF
        jp      NCSQ
        ENDM
        MACRO   NCKEYT                  ; bank 0, part 2
        IF FNCPL
NCSQ:   ld      a,(de)                  ; a slot of PLIST: the man's square, or 0CCh
        ld      l,a
        rla
        jr      c,.none
        ld      h,BRDH
        ld      a,(hl)
        call    NCTOG
.none:  inc     e
        djnz    NCSQ
        ELSE
NCSQ:   and     0Fh                     ; (the bytes off the board are 80h)
        jr      z,.none
        push    hl
        call    NCTOG
        pop     hl
.none:  inc     l
        ld      a,(hl)
        jp      p,NCSQ
        ENDIF
        ld      hl,UNDO + 2C0h + RFROM  ; the key that is 0
        jp      NCBASE
; NCTOG: the key ^= the term of the man A on the square L. Clobbers A, HL.
NCTOG:  add     a,VTH
        ld      h,a
        ld      a,l
        and     77h
        or      80h
        ld      l,a
        ld      a,(hl)
        exx
        xor     c
        ld      c,a
        exx
        set     3,l
        ld      a,(hl)
        exx
        xor     b
        ld      b,a
        exx
        ld      a,h
        add     a,ZB2H - VTH
        ld      h,a
        ld      a,(hl)
        exx
        xor     d
        ld      d,a
        exx
        res     3,l
        ld      a,(hl)
        exx
        xor     e
        ld      e,a
        exx
        ret
; NCMOV: the same for both squares of a move, at HL and DE in one page. Clobbers A, DE, HL.
NCMOV:
.b = 0
        REPT    4
        ld      a,(de)
        xor     (hl)
        exx
        IF .b = 0
        xor     c
        ld      c,a
        ENDIF
        IF .b = 1
        xor     b
        ld      b,a
        ENDIF
        IF .b = 2
        xor     d
        ld      d,a
        ENDIF
        IF .b = 3
        xor     e
        ld      e,a
        ENDIF
        exx
        IF .b = 0
        set     3,l
        set     3,e
        ENDIF
        IF .b = 1
        ld      a,h
        add     a,ZB2H - VTH
        ld      h,a
        ld      d,a
        ENDIF
        IF .b = 2
        res     3,l
        res     3,e
        ENDIF
.b = .b + 1
        ENDR
        ret
        ENDM

        MACRO   NCKEYP
; NCODD: NCKEY met a move that is not plain. A promotion changes three terms: the pawn's on its square, the new piece's on the next and the
; taken man's. In: A = the flag's bits in 0C7h, C = from, B = to, HL = the flag in the record. Castling and en passant go by the board.
NCODD:  ld      d,a
        and     0C0h
        jp      nz,NCBRD
        inc     l
        ld      e,(hl)                  ; E = the pawn
        ld      a,l
        sub     RFROM + 3 - 7
        ld      l,a
        ld      a,(hl)                  ; the man taken
        push    hl                      ; (NCBACK's)
        or      a
        ld      l,b
        call    nz,NCTOG
        ld      a,e
        ld      l,c
        call    NCTOG
        ld      a,e
        and     8
        or      d                       ; the new piece: its kind is the flag's low bits
        ld      l,b
        call    NCTOG
        jp      NCBACK
        ENDM

        MACRO   NC7PART at, name        ; (NCBANK) a part of the code that goes to bank 0
        DB      name - (at)
        DW      at
        DISP    at
        ENDM

        MACRO   NCBANK
        ORG     WIN + 500h
NC7:
; NCLOOK: HL = the record (+ RFROM) of the ply whose key stands, DE = the asked one's. CY: HL' = the network's value; NC: HL' = DE + 1, and the
; entry waits for NCPUT.
NCLOOK: push    de
        ld      a,h
        and     3
        or      HIGH NCLK
        ld      h,a
        ld      a,d
        and     3
        or      HIGH NCLK
        ld      d,a
.b = 0
        REPT    4
        ld      a,(hl)
        exx
        IF .b = 0
        xor     c
        ld      c,a
        ENDIF
        IF .b = 1
        xor     b
        ld      b,a
        ENDIF
        IF .b = 2
        xor     e
        ld      e,a
        ENDIF
        IF .b = 3
        xor     d
        ld      d,a
        ENDIF
        exx
        ld      (de),a
        IF .b < 3
        inc     l
        inc     e
        ENDIF
.b = .b + 1
        ENDR
        exx
        ld      a,b
        and     7
        or      HIGH NCTAB
        ld      h,a
        ld      l,c
        ld      (NCAT),hl
        ld      a,(hl)
        cp      b
        jr      nz,.miss
        ld      a,h
        add     a,8
        ld      h,a
        ld      a,(hl)
        cp      e
        jr      nz,.miss
        ld      a,h
        add     a,8
        ld      h,a
        ld      a,(hl)
        cp      d
        jr      nz,.miss
        ld      a,h
        add     a,8
        ld      h,a
        ld      c,(hl)
        add     a,8
        ld      h,a
        ld      h,(hl)
        ld      l,c
        exx
        pop     de
        scf
        ret
.miss:  ld      hl,(NCAT)
        ld      (hl),b
        ld      a,h
        add     a,8
        ld      h,a
        ld      (hl),e
        add     a,8
        ld      h,a
        ld      (hl),d
        add     a,8
        ld      (NCAT + 1),a
        pop     hl
        inc     l
        exx
        ret                             ; (NC: the last sum has no carry)
; NCPUT: HL' = the value of the position asked last
NCPUT:  exx
        ex      de,hl
        ld      hl,(NCAT)
        ld      (hl),e
        ld      a,h
        add     a,8
        ld      h,a
        ld      (hl),d
        ex      de,hl
        exx
        ret
NCAT:   dw      NCTAB + 1800h           ; the entry's value (NCLOOK)
        IF FKBN && FSTL
; Code for bank 0, which the engine's file has no room for, in the ends of other parts there. VTINIT copies it: how many bytes, to where, the bytes.
NC7X:   NC7PART OVN12E, NC7X1
        KBNB1                           ; (netev.asm)
NC7X1:  ENT
        NC7PART OVN11E, NC7X2
        KBNB2
NC7X2:  ENT
        NC7PART OVN6E, NC7X3
        KBNB3
NC7X3:  ENT
        NC7PART OVN9E, NC7X4
        KBNB4
NC7X4:  ENT
        NC7PART OVLU2E, NC7X5
        LONEB
NC7X5:  ENT
        NC7PART OVN7E, NC7X6
        LONEST
NC7X6:  ENT
        IF FKPR
        NC7PART PLIST + 34h, NC7X7      ; the free end of the piece list's page
        KPKB1
        KPKB2
        KPKB3
        KDIST3
NC7X7:  ENT
        NC7PART OVLA2E, NC7X8
        KDIST1
        KDIST2
NC7X8:  ENT
        ASSERT  NC7X7 <= PLIST + 100h && NC7X8 <= NX.TEMP
        DISPLAY "KPKR: ",/D,NC7X7 - (PLIST + 34h),", ",/D,NC7X8 - OVLA2E," bytes"
        ENDIF
        IF FLATE
OVN13S  EQU     VT + 0F00h
        NC7PART OVN13S, OVN13E
        MODULE  NX
        NXLIST
        ENDMODULE
OVN13E: ENT
        NC7PART OVN5E, NC7X9            ; the late moves' rule (ask.asm)
        LATEP1
NC7X9:  ENT
        NC7PART OVN10E, NC7X10
        LATEV1
NC7X10: ENT
        IF !FPHAS
        NC7PART NC7X4, NC7X11
        LATED1
NC7X11: ENT
        ENDIF
        NC7PART OVN4E, NC7X12
        LATEF1
NC7X12: ENT
        NC7PART OVN2E, NC7X13
        LATEG1
NC7X13: ENT
        NC7PART OVN8E, NC7X14
        LATEO1
NC7X14: ENT
        NC7PART NC7X7, NC7X15
        LATEN1
NC7X15: ENT
        NC7PART OVN13E, NC7X16
        LATES1
NC7X16: ENT
        NC7PART NC7X6, NC7X17
        LATET1
NC7X17: ENT
        IF FPHAS                        ; (this end of the list lies where the search has the keys of its first plies; it is read before)
        NC7PART SHRT1, NC7X18
        PHASE1
        NBETAB                          ; (netev.asm)
        NALPHAB
        FUTXB                           ; (search.asm)
NC7X18: ENT
        NC7PART SHRT2, NC7X19
        PHASE2
NC7X19: ENT
        NC7PART MVLIM, NC7X20
        MARGINB                         ; (netev.asm)
        NULLWB
        RAZORB                          ; (search.asm)
        PHASE3                          ; (ask.asm)
        LATED1
NC7X20: ENT
NC7X11  EQU     OVN9S
        ASSERT  NC7X20 <= MVLIM + 100h
        ASSERT  NC7X18 <= RESBLK + 100h && NC7X19 <= GAME + 500h
        DISPLAY "FPHAS: ",/D,NC7X18 - SHRT1," of 144, ",/D,NC7X19 - SHRT2," of 80 bytes"
        ENDIF
        ASSERT  NC7X15 <= PLIST + 100h && NC7X16 <= OVN13S + 80h && NC7X17 <= OVN7S + 80h && (OVN7S & 7Fh) = 0
        ASSERT  OVN13E <= OVN13S + 80h && NC7X9 <= OVN5S + 80h && NC7X10 <= OVN10S + 80h && NC7X11 <= OVN9S + 80h
        ASSERT  NC7X12 <= OVN4S + 80h && NC7X13 <= OVN2S + 80h && NC7X14 <= OVN8S + 80h
        ASSERT  (OVN10S & 7Fh) = 0 && (OVN9S & 7Fh) = 0
        ENDIF
        DB      0
        DISPLAY "end games: ",/D,NC7X1 - OVN12E,", ",/D,NC7X2 - OVN11E,", ",/D,NC7X3 - OVN6E,", ",/D,NC7X4 - OVN9E,", ",/D,NC7X5 - OVLU2E,", ",/D,NC7X6 - OVN7E," bytes, by way of bank 7"
        ASSERT  NC7X1 <= (OVN12S & 0FF80h) + 80h && NC7X2 <= (OVN11S & 0FF80h) + 80h && NC7X3 <= (OVN6S & 0FF80h) + 80h
        ASSERT  NC7X4 <= (OVN9S & 0FF80h) + 80h && NC7X5 <= OVLUE && NC7X6 <= (OVN7S & 0FF80h) + 80h
        ENDIF
NC7E:
NCLK    EQU     WIN + 800h
NCTAB   EQU     WIN + 1000h
        ASSERT  NC7E <= NCLK + 2C0h * FPHAS && NCTAB + 2800h <= ZXIM2J && (HIGH NCLK & 3) = 0 && (HIGH NCTAB & 7) = 0
        DISPLAY "NCACH: ",/D,NC7E - NC7," bytes in bank 7"
        ENDM
