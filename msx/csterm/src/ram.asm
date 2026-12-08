; Page-3 code (G26): the busiest loops, assembled for DB00h (RAMCODE) and copied
; there at the start. The R800 waits on every access to the cartridge, its instruction fetches
; included (MSX turbo R Technical Handbook 1.2.5: 3 waits for an external slot; the emulated
; machine gives 4, or 5 off the bus clock's edge, as measured on the real one), and not in DRAM,
; which the handbook advises for a cartridge's busy code; and only code outside page 1 can
; switch page 1 to the RS-232C cartridge. DB00h-DBFFh was the upper half of the receive ring.

ram_rom:
        PHASE   RAMCODE

; run_cells: run_draw's bytes after the first cell's first glyph row (vdp.asm): B = the cells
; left in this row, E = the run's length, D = the glyph rows to go (8), H = HIGH(pairs); DE' =
; the next grid cell, BC' = the font + the glyph row; (cellbuf+4) = the run's first grid cell.
run_cells:
        JR      .cells
.row:   EXX
        INC     BC                  ; the next glyph row
        LD      DE,(cellbuf+4)      ; from the first cell again
        EXX
        LD      B,E
.cells: LD      A,B
        OR      A
        JR      Z,.rend
.cell:  GLYPH_ROW
        LD      A,C
        RLCA
        RLCA
        PAIR_VDP
        LD      A,C
        RRCA
        RRCA
        RRCA
        RRCA
        PAIR_VDP
        LD      A,C
        RRCA
        RRCA
        PAIR_VDP
        DJNZ    .cell
.rend:  DEC     D
        JR      NZ,.row
        RET

        IF      !REPLAY
; ring_fill_: every character the cartridge holds into the ring, as many as fit. Page 1 is
; switched to the cartridge once (ENASLT) and its LOC and GETCHR entries are called directly,
; with interrupts off for each call as CALSLT would call them and on between, so the card's
; receive interrupt never waits for more than one call; then page 1 is CSTERM again. Changes
; AF, BC, DE, HL, IX.
ring_fill_:
        LD      A,(rsslot+1)        ; the card's slot
        LD      H,40h
        CALL    ENASLT              ; page 1: the card (interrupts off)
        LD      IX,(rstab)
        LD      DE,E_LOC
        ADD     IX,DE
        CALL    .ix                 ; HL = the characters waiting
        EI
.more:  LD      A,H
        OR      L
        JR      Z,.back
        PUSH    HL
        LD      HL,(ring_cnt)       ; room in the ring?
        LD      DE,RINGSZ
        OR      A
        SBC     HL,DE
        POP     HL
        JR      NC,.back            ; full
        PUSH    HL
        LD      IX,(rstab)
        LD      DE,E_GETCHR
        ADD     IX,DE
        DI
        CALL    .ix                 ; A = the character
        EI
        LD      HL,(ring_head)
        LD      DE,RING
        ADD     HL,DE
        LD      (HL),A
        LD      HL,(ring_head)
        INC     HL
        LD      A,H
        AND     HIGH(RINGSZ-1)
        LD      H,A
        LD      (ring_head),HL
        LD      HL,(ring_cnt)
        INC     HL
        LD      (ring_cnt),HL
        POP     HL
        DEC     HL
        JR      .more
.back:  LD      A,(ourslot)
        LD      H,40h
        CALL    ENASLT              ; page 1: CSTERM again
        EI
        RET
.ix:    JP      (IX)

; rx_isr: H.KEYI at 38400 and 57600 bit/s (rs232.asm line_set): a character from the 8251 straight
; into the ring. The card's extended BIOS takes one character an interrupt through an inter-slot
; call (about 220 us on the emulated FS-A1GT, 6 December 2026), longer than a character at 57600
; (174 us), and the 8251 holds one; so at those speeds this routine, in page 3, takes it first.
; RTS goes off when RXSTOP or fewer places are left (ring_take turns it on again at half); the
; 8251's errors (parity, overrun, framing: STAT's bits 11-13) and a full ring (bit 15) go to
; line_new for io_get. A character taken, it returns (INT is level-triggered: another source
; still asks); without one, the hook the card's own routine found (OLDINT, FB11h: Datapack Vol. 2
; A.2 p. 653), past the card's inter-slot call. The BIOS keeps every register.
rx_isr:
        IN      A,(P_STAT)
        BIT     1,A                 ; RxReady
        JP      Z,OLDINT
        AND     38h                 ; PE, OE, FE
        JR      Z,.ok
        LD      HL,line_new
        OR      (HL)
        LD      (HL),A
        LD      A,(line_cmd)
        OR      10h                 ; ER: the error flags reset
        OUT     (P_STAT),A
.ok:    IN      A,(P_DATA)
        LD      B,A
        LD      HL,(ring_cnt)
        LD      A,H
        OR      A
        JR      NZ,.full            ; 256 waiting
        INC     HL
        LD      (ring_cnt),HL
        LD      HL,ring_head        ; (RINGSZ 256 at a page: the head's low byte is all)
        LD      E,(HL)
        INC     (HL)
        LD      D,HIGH(RING)
        LD      A,B
        LD      (DE),A
        LD      A,(ring_cnt)
        DEC     A                   ; 1-256 -> 0-255
        CP      RINGSZ-RXSTOP-1
        RET     C
        LD      A,(line_cmd)        ; RTS off
        AND     0FFh-20h
        LD      (line_cmd),A
        OUT     (P_STAT),A
        RET
.full:  LD      HL,line_new
        SET     7,(HL)              ; the ring overflowed (STAT bit 15)
        RET
        ENDIF

        ASSERT  RINGSZ == 256 && LOW(RING) == 0, "rx_isr keeps the ring's head in one byte"
        DEPHASE
ram_end:
        ASSERT  RAMCODE+(ram_end-ram_rom) <= LINEV, "the page-3 code runs into the line's variables"
