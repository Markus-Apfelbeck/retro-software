;==============================================================================
; emm.asm: the transposition table in the EMM (M-014)
;
; The MZ-2500's EMM (Sharp MZ-1R37: 640 KB; the port protocol's 20-bit
; address reaches 1 MB) is I/O-addressed (Sharp's I/O map, p. 17): OUT (C),r to ACh with A11-A8 = address bits 19-16 and the
; data = bits 15-8 latches a 256-byte page; IN/OUT at ADh with A7-A0 of the
; address on A15-A8 reads or writes one byte. No auto-increment; each data
; access costs one WAIT.
;
; The table: 65,536 buckets (1 MB) or 32,768 (a 512 KB or 640 KB board) of
; 16 bytes, each the RAM table's bucket of two slots (slot 0 depth-preferred,
; slot 1 always replaced) with its 14 plane bytes in plane order (offset
; 2 f + s) and two spare. Bucket i = key bits 0-15 (AND the mask): 131,072
; or 65,536 entries against the RAM table's 16,384. The engine (MZ edition,
; ENG_SETEMM) moves one bucket at a time through its scratch bucket, L = 0 of
; pages 80h-8Dh in page 2 (the first table segment, which it maps).
;
; Cost per bucket move: the latch (EMLAT, ~120 T) and 14 x (IN or OUT 15 T
; incl. the WAIT, LD 7, DEC H 4, DEC B 4) = 420 T; a probe ~560 T, a store
; ~1,100 T (its probe and the write-back), against the RAM table's page
; switch (124 T). Measured in M-014.
;
; Assembled twice from this one source: inside ui/main.asm (window 6) and on
; its own by emmonly.asm, for test harnesses that drive the engine alone.
;==============================================================================

EMSCR   EQU     8000h                   ; the engine's scratch bucket: pages 80h-8Dh, L = 0 (api.asm ENG_SETEMM)

        ORG     0DC00h
EMTAB:  DW      EMLD, EMST, EMCL        ; ENG_SETEMM's three routines
EZKP:   DW      0                       ; ZK's address (ENG_SETEMM's answer)
EMBI:   DW      0                       ; the bucket last loaded
EMMSK:  DB      0                       ; the bucket index's high-byte mask: FFh (1 MB) or 7Fh (512 KB); 0 = no EMM

;------------------------------------------------------------------------------
; EMPROBE: is there an EMM, and how large? Patterns at address 0, then at the
; top of 1 MB and of 512 KB (an address past the board's end reads FFh and
; ignores writes; the second pattern at 0 catches a board that folds the high
; address onto the low one). Out: A = EMMSK (also stored): FFh, 7Fh or 0.
; Clobbers BC, DE.
;------------------------------------------------------------------------------
EMPROBE:
        ld      de,0000h                ; address 0
        ld      h,00h
        ld      a,5Ah
        call    EMTEST
        jr      nz,.none
        ld      a,0A5h
        call    EMTEST
        jr      nz,.none
        ld      h,0Fh                   ; 0F_FFF0h: 1 MB
        ld      de,0FFF0h
        ld      a,3Ch
        call    EMTEST
        ld      a,0FFh
        jr      z,.fold
        ld      h,07h                   ; 07_FFF0h: 512 KB
        ld      a,3Ch
        call    EMTEST
        ld      a,7Fh
        jr      z,.fold
.none:  xor     a
        jr      .set
.fold:  push    af                      ; address 0 still A5h?
        ld      h,00h
        ld      de,0000h
        call    EMRD
        cp      0A5h
        pop     bc
        ld      a,b
        jr      z,.set
        xor     a
.set:   ld      (EMMSK),a
        ret
; EMTEST: A written at H:D:E (bits 19-16, 15-8, 7-0), read back: Z = the same
EMTEST: push    af
        ld      b,h
        ld      c,0ACh
        out     (c),d
        ld      b,e
        ld      c,0ADh
        out     (c),a
        pop     af
        push    af
        call    EMRD
        pop     bc
        cp      b
        ret
; EMRD: A = the byte at H:D:E
EMRD:   ld      b,h
        ld      c,0ACh
        out     (c),d
        ld      b,e
        ld      c,0ADh
        in      a,(c)
        ret

;------------------------------------------------------------------------------
; EMLAT: DE = bucket i: latches its EMM page (address i x 16: bits 19-16 =
; i >> 12, bits 15-8 = (i >> 4) AND FFh); out B = its byte 13's low address
; ((i AND 0Fh) x 16 + 13), C = ADh. Clobbers A, HL.
;------------------------------------------------------------------------------
EMLAT:  ld      a,d
        rrca
        rrca
        rrca
        rrca                            ; D's nibbles swapped
        ld      h,a
        and     0Fh
        ld      b,a                     ; bits 19-16 on A11-A8
        ld      a,h
        and     0F0h
        ld      l,a                     ; (D << 4) AND F0h
        ld      a,e
        rrca
        rrca
        rrca
        rrca
        ld      h,a
        and     0Fh
        or      l                       ; bits 15-8
        ld      c,0ACh
        out     (c),a
        ld      a,h
        and     0F0h                    ; (E AND 0Fh) << 4: bits 7-0 of byte 0
        add     a,13
        ld      b,a
        ld      c,0ADh
        ret

;------------------------------------------------------------------------------
; EMLD (backend load): ZK's bucket into the scratch bucket, byte 13 first.
; Keeps BC (TTFIND's contract).
;------------------------------------------------------------------------------
EMLD:   push    bc
        ld      hl,(EZKP)
        ld      e,(hl)                  ; key byte 0
        inc     hl
        ld      a,(EMMSK)
        and     (hl)
        ld      d,a                     ; DE = the bucket
        ld      (EMBI),de
        call    EMLAT
        ld      hl,EMSCR + 13 * 256
        REPT    14
        in      a,(c)
        ld      (hl),a
        dec     h
        dec     b
        ENDR
        pop     bc
        ret

;------------------------------------------------------------------------------
; EMST (backend store): the scratch bucket back into bucket EMBI.
;------------------------------------------------------------------------------
EMST:   ld      de,(EMBI)
        call    EMLAT
        ld      hl,EMSCR + 13 * 256
        REPT    14
        ld      a,(hl)
        out     (c),a
        dec     h
        dec     b
        ENDR
        ret

;------------------------------------------------------------------------------
; EMCL (backend clear): every slot empty: the depth bytes (bucket offsets 12
; and 13) set to 0 in every bucket, one latched page (16 buckets) at a time.
; About 1,290 T a page (16 x 76 T in .c2, the latch and the loop): 4,096
; pages (1 MB) = 5.3 M T = 0.88 s at 6 MHz, 2,048 pages = 0.44 s.
;------------------------------------------------------------------------------
EMCL:   ld      a,(EMMSK)               ; pages = (mask + 1) x 16: stop when D = (mask >> 4) + 1
        rrca
        rrca
        rrca
        rrca
        and     0Fh
        inc     a
        ld      h,a
        ld      de,0                    ; the page (address bits 19-8)
.c1:    ld      b,d
        ld      c,0ACh
        out     (c),e
        ld      c,0ADh
        ld      b,12
        ld      l,16
.c2:    xor     a
        out     (c),a
        inc     b
        out     (c),a
        ld      a,b
        add     a,15
        ld      b,a
        dec     l
        jr      nz,.c2
        inc     de
        ld      a,d
        cp      h
        jr      c,.c1
        ret
EMEND:
