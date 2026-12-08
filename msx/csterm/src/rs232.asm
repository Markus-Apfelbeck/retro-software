; The line through the standard MSX RS-232C extended BIOS (MSX-Datapack Vol. 2 part 7 ch. 1),
; so the program runs on any standard cartridge:
;   EXTBIO (FFCAh) with D = 8, E = 0 and B:HL = an area: per channel 4 bytes come back (the jump
;   table's slot, its address low and high, 0) and HL moves past them; without an RS-232C, HL comes
;   back unchanged (p. 131).
;   The jump table EXBTBL: DVINFB, DVTYPE, 0, then JP INIT, OPEN, STAT, GETCHR, SNDCHR, CLOSE, EOF,
;   LOC, LOF, BACKUP, SNDBRK, DTR, SETCHN (p. 132), each called inter-slot: CALSLT (001Ch) with the
;   slot in IY's high byte and the entry in IX (p. 133).
;   INIT (p. 134): B:HL = the parameter table; OPEN (p. 137): HL = the FCB (8000h or above),
;   C = the buffer's length (32-127), E = 4 (RAW and input/output: 1Ah is an ordinary byte).
;   GETCHR only after LOC says a character is there (p. 139).
; The calls go through a trampoline in page 3, because the card's ROM takes page 1, where this
; program's own code may be; it turns interrupts back on after each call (CALSLT leaves them off).

CALSLT      EQU 001Ch

E_INIT      EQU 3
E_OPEN      EQU 6
E_STAT      EQU 9
E_GETCHR    EQU 12
E_SNDCHR    EQU 15
E_CLOSE     EQU 18
E_LOC       EQU 24
E_SNDBRK    EQU 33
E_DTR       EQU 36
        ASSERT  BAUD == 9600 || BAUD == 19200, "-D BAUD: 9600 or 19200 (CTRL+F4 gives the others)"
P_DATA      EQU 80h                 ; the standard card's 8251 (Datapack Vol. 2 table 7.1): data,
P_STAT      EQU 81h                 ; command and status,
P_SYS       EQU 82h                 ; the system status (CTS bit 7, RI 1, CD 0; 0 when on),
OLDINT      EQU 0FB11h              ; H.KEYI as the card's extended BIOS found it (Datapack Vol. 2 A.2 p. 653)
P_CNT0      EQU 84h                 ; the 8253: counter 0
P_CNT1      EQU 85h                 ; (the receiver's clock), counter 1 (the transmitter's),
P_PITC      EQU 87h                 ; the control word

; The line's settings (figure 7.6): 8 bits, no parity, 1 stop bit, no XON/XOFF, RS/CS on,
; no LF inserted or deleted, no SI/SO, BAUD bit/s both ways (-D BAUD), no send timeout.
rs_params:
        DB      "8N1NHNNN"
        DW      BAUD, BAUD
        DB      0

io_init:
        XOR     A
        LD      (io_ok),A
        LD      HL,0
        LD      (ring_head),HL
        LD      (ring_tail),HL
        LD      (ring_cnt),HL
        LD      HL,0CDh+1Ch*256     ; CALL CALSLT
        LD      (tramp),HL
        LD      HL,00h+0FBh*256     ; (high byte of CALSLT), EI: an inter-slot call returns with
        LD      (tramp+2),HL        ; interrupts off, and the card's receive interrupt must not wait
        LD      A,0C9h              ; RET
        LD      (tramp+4),A
        LD      HL,ext_area
        LD      DE,ext_area+1
        LD      BC,15
        LD      (HL),0
        LDIR
        LD      HL,ext_area
        LD      (rs_ret),HL
        CALL    getslot3
        LD      (ramslot3),A
        LD      A,(HOKVLD)
        AND     1
        RET     Z                   ; no extended BIOS at all
        ; the devices on the EXTBIO chain (D = 0, E = 0: each adds its number), for the checks
        LD      A,(ramslot3)
        LD      B,A
        LD      HL,dev_list
        LD      DE,0
        CALL    EXTBIO
        LD      (dev_end),HL
        LD      A,(ramslot3)
        LD      B,A
        LD      HL,ext_area
        LD      DE,8*256+0          ; D = 8 the RS-232C, E = 0
        CALL    EXTBIO
        LD      (rs_ret),HL
        LD      DE,ext_area
        OR      A
        SBC     HL,DE
        RET     Z                   ; no RS-232C
        LD      A,(ext_area)        ; channel 0
        LD      (rsslot+1),A
        XOR     A
        LD      (rsslot),A
        LD      HL,(ext_area+1)
        LD      (rstab),HL
        ; INIT with our parameters (a copy in page 3)
        LD      HL,rs_params
        LD      DE,rsparam
        LD      BC,13
        LDIR
        LD      DE,E_INIT
        CALL    rs_entry
        LD      A,(ramslot3)
        LD      B,A
        LD      HL,rsparam
        CALL    tramp
        RET     C
        ; OPEN: RAW, the largest buffer
        LD      DE,E_OPEN
        CALL    rs_entry
        LD      HL,rsfcb
        LD      C,127
        LD      E,4
        CALL    tramp
        RET     C
        LD      A,1
        LD      (io_ok),A
        JP      line_check

; ---- the line's speed (G27): 9600, 19200, 38400 or 57600 bit/s, CTRL+F4.
; The extended BIOS opens 50 to 19200 bit/s (Datapack Vol. 2 table 7.4 and INIT, p. 134).
; 38400 and 57600 are set as the period's drivers set them: the line opened at 19200 through
; INIT, then the 8253's counters 0 and 1 given the counts 3 and 2, the 8251 kept at x16 (measured
; on the emulated FS-A1GT, 6 December 2026: the Fossil driver 1.40 that TERM4MSX loads writes 2
; and 2 after INIT at 19200). That is beyond the 8251A's rating: asynchronous to 19.2K baud, the
; receiver's and transmitter's clocks at most 310 kHz at x16 (Intel, Microprocessors and
; Peripherals Handbook 1983, the 8251A data sheet), where 57600 x 16 is 921.6 kHz; period drivers
; did the same, and real cartridges may not reach it. Only after line_check has passed.
line_rates:
        DW      9600,19200,19200,19200  ; INIT's rate for each speed
line_cnt:
        DB      12,6,3,2            ; the 8253's count at x16 (1,843,200 / 16 / the speed)
line_brk:
        DW      9600/40,19200/40,38400/40,57600/40  ; a BREAK of a quarter second, in characters

; line_check: the card is the standard one: counter 0 of an 8253 at 84h-87h, given its count by
; INIT (12 at 9600, 6 at 19200), latched eight times reads a value from 0 to that count with the
; high byte 0, and not always the same one (it counts). A missing or other card reads otherwise
; (an open port reads FFh). line_card: 1 passed, 2 failed.
line_check:
        LD      A,(line_idx)
        LD      E,A
        LD      D,0
        LD      HL,line_cnt
        ADD     HL,DE
        LD      A,(HL)
        INC     A
        LD      L,A                 ; L = the count + 1
        LD      BC,8*256+0FFh       ; B = the reads, C = the first value (FFh: none yet)
        LD      H,0                 ; H = 1 once a value differed
        DI
.rd:    XOR     A
        OUT     (P_PITC),A          ; counter 0, latch
        IN      A,(P_CNT0)
        LD      E,A
        IN      A,(P_CNT0)
        OR      A
        JR      NZ,.no
        LD      A,E
        CP      L
        JR      NC,.no
        LD      A,C
        INC     A
        JR      NZ,.cmp
        LD      C,E
        JR      .nx
.cmp:   LD      A,C
        CP      E
        JR      Z,.nx
        LD      H,1
.nx:    DJNZ    .rd
        EI
        LD      A,H
        OR      A
        LD      A,1
        JR      NZ,.set
.no:    EI
        LD      A,2
.set:   LD      (line_card),A
        RET

; line_set: A = a speed (0-3): INIT at its rate (19200 for 38400 and 57600), then for those two
; the 8253's counters 0 and 1 at their count, the 8251 left at x16 as INIT set it.
line_set:
        LD      B,A
        LD      A,(line_fast)
        OR      A
        CALL    NZ,line_unhook      ; leaving 38400 or 57600: H.KEYI as it was
        LD      A,B
        LD      (line_idx),A
        LD      A,(io_ok)
        OR      A
        RET     Z
        LD      HL,rs_params        ; INIT's table, the speed's rate in both words
        LD      DE,rsparam
        LD      BC,13
        LDIR
        LD      A,(line_idx)
        ADD     A,A
        LD      E,A
        LD      D,0
        LD      HL,line_rates
        ADD     HL,DE
        LD      E,(HL)
        INC     HL
        LD      D,(HL)
        LD      (rsparam+8),DE
        LD      (rsparam+10),DE
        LD      DE,E_INIT
        CALL    rs_entry
        LD      A,(ramslot3)
        LD      B,A
        LD      HL,rsparam
        CALL    tramp
        LD      A,(line_idx)
        CP      2
        JP      C,line_cap_again    ; 9600 or 19200: rx_isr again if the capture had it
        LD      E,A
        LD      D,0
        LD      HL,line_cnt
        ADD     HL,DE
        LD      C,(HL)
        DI
        LD      A,36h               ; counter 0: low and high byte, mode 3, binary
        OUT     (P_PITC),A
        LD      A,C
        OUT     (P_CNT0),A
        XOR     A
        OUT     (P_CNT0),A
        LD      A,76h               ; counter 1: likewise
        OUT     (P_PITC),A
        LD      A,C
        OUT     (P_CNT1),A
        XOR     A
        OUT     (P_CNT1),A
        EI
        LD      A,1

; line_hook: A = 1 (38400, 57600) or 2 (a transfer at 9600 or 19200): rx_isr in front of the card's
; receive interrupt on H.KEYI, the 8251's command as INIT left it (TxEN, DTR, RxE, RTS).
line_hook:
        DI
        LD      (line_fast),A
        XOR     A
        LD      (line_new),A
        LD      A,27h
        LD      (line_cmd),A
        OUT     (P_STAT),A
        LD      HL,H_KEYI
        LD      DE,line_old
        LD      BC,5
        LDIR
        LD      A,0C3h              ; JP rx_isr
        LD      (H_KEYI),A
        LD      HL,rx_isr
        LD      (H_KEYI+1),HL
        EI
        RET

; line_unhook: H.KEYI back as rx_isr found it, RTS on for the card's routine (which turns it off
; and on by its own buffer from then on). Keeps B.
line_unhook:
        PUSH    BC
        DI
        LD      HL,line_old
        LD      DE,H_KEYI
        LD      BC,5
        LDIR
        LD      A,(line_cmd)
        OR      20h
        LD      (line_cmd),A
        OUT     (P_STAT),A
        XOR     A
        LD      (line_fast),A
        EI
        POP     BC
        RET

; line_xfer_on: a transfer starts: at 9600 and 19200, on a card that passed line_check, rx_isr
; takes the line for it (G28: the card's routine takes about 220 us a character
; through its inter-slot call, which with the transfer's own work per byte is more than a
; character's time at 19200; the sender was held back by RTS). What the card's buffer holds is
; moved to the ring first; the sender waits for the receiver then, so the line is quiet.
line_xfer_on:
        LD      A,(line_fast)
        OR      A
        RET     NZ
        LD      A,(io_ok)
        OR      A
        RET     Z
        LD      A,(line_card)
        CP      1
        RET     NZ
        CALL    ring_fill
        LD      A,2
        JR      line_hook

; line_hold: before a disk call, while rx_isr has the line: RTS off (the disk ROM keeps interrupts
; off for up to 188 ms at a stretch while it writes; after a bad subpacket the sender is still
; sending). The sender starts no character after it; the one on its way then fits the 8251's
; buffer, and a moment with interrupts on lets rx_isr take one already waiting. Keeps BC, DE, HL.
line_hold:
        LD      A,(line_fast)
        OR      A
        RET     Z
        DI
        LD      A,(line_cmd)
        AND     0FFh-20h
        LD      (line_cmd),A
        OUT     (P_STAT),A
        EI
        PUSH    BC
        LD      B,0
.w:     DJNZ    .w
        POP     BC
        RET

; line_go: after the disk call: RTS on again while the ring has room (else ring_take turns it on).
; Keeps BC, DE, HL.
line_go:
        LD      A,(line_fast)
        OR      A
        RET     Z
        LD      A,(ring_cnt+1)
        OR      A
        RET     NZ
        LD      A,(ring_cnt)
        CP      RINGSZ/2
        RET     NC
        DI
        LD      A,(line_cmd)
        OR      20h
        LD      (line_cmd),A
        OUT     (P_STAT),A
        EI
        RET

; line_cap_on: the disk capture starts: rx_isr takes the line for it (line_fast 3) as for a
; transfer, so the disk calls hold the far end (line_hold); line_cap_off: it is over.
; line_cap_again: after a new speed at 9600 or 19200, when the capture is on.
line_cap_again:
        LD      A,(cap_on)
        OR      A
        RET     Z
line_cap_on:
        LD      A,(line_fast)
        OR      A
        RET     NZ
        LD      A,(io_ok)
        OR      A
        RET     Z
        LD      A,(line_card)
        CP      1
        RET     NZ
        CALL    ring_fill
        LD      A,3
        JP      line_hook
line_cap_off:
        LD      A,(line_fast)
        CP      3
        RET     NZ
        JP      line_unhook

; line_xfer_off: the transfer is over: the line back to the card's routine if line_xfer_on took it.
line_xfer_off:
        LD      A,(line_fast)
        CP      2
        RET     NZ
        JP      line_unhook

; ui_speed: CTRL+F4: the next speed, shown in the key line; 38400 and 57600 with a note there (until
; the next key) that they are beyond the 8251A's rating, and only on a card that passed the check
; (else back to 9600, with a note that they need the standard card).
ui_speed:
        LD      A,(io_ok)
        OR      A
        JP      Z,ui_noline
        LD      A,(line_idx)
        INC     A
        AND     3
        CP      2
        JR      C,.set
        LD      B,A
        LD      A,(line_card)
        CP      1
        LD      A,B
        JR      Z,.set
        XOR     A
        CALL    line_set
        LD      A,M_LINENO
        JR      .note
.set:   PUSH    AF
        CALL    line_set
        POP     AF
        CP      2
        JP      C,status_draw
        LD      A,M_LINEHI
.note:  LD      (st_note),A
        JP      status_draw

; line_xfer_note: a file transfer starts: at 57600 the key line says, until the next key, that
; 38400 is faster for files (at 57600 the timer interrupt's inter-slot hooks keep interrupts off
; for longer than a character, and the transfer goes on through its retries; build note 3.5).
line_xfer_note:
        LD      A,(line_idx)
        CP      3
        RET     NZ
        LD      A,M_XFAST
        LD      (st_note),A
        JP      status_draw

; rs_entry: DE = the entry's offset in the jump table -> IX = its address, IY = the card's slot.
rs_entry:
        LD      IX,(rstab)
        ADD     IX,DE
        LD      IY,(rsslot)
        RET

; io_get: carry when nothing is waiting, else A = the next byte. Keeps BC, DE, HL, IX, IY.
io_get:
        PUSH    BC
        PUSH    DE
        PUSH    HL
        PUSH    IX
        PUSH    IY
        CALL    .get
        POP     IY
        POP     IX
        POP     HL
        POP     DE
        POP     BC
        RET
.get:   LD      A,(io_ok)
        OR      A
        SCF
        RET     Z
        CALL    ring_take
        RET     NC
        LD      A,(line_fast)       ; with rx_isr rx_isr fills the ring
        OR      A
        JR      NZ,.fast
        CALL    ring_fill_
        CALL    ring_take
        RET     NC
.none:  ; nothing waiting: the line's error bits (STAT clears them as it reads them) are kept
        LD      DE,E_STAT
        CALL    rs_entry
        CALL    tramp
.stat:  LD      A,(rs_err)
        OR      L
        LD      (rs_err),A
        LD      A,(rs_err+1)
        OR      H
        LD      (rs_err+1),A
        LD      A,L
        LD      (rs_stat),A         ; the lines now (CD, RI, DR, CS)
        LD      A,H                 ; characters lost (overrun, bit 12; buffer overflow, bit 15):
        AND     90h                 ; the key line says so until the next key (main loop)
        JR      Z,.kept
        LD      A,(kflags)
        OR      KF_LOST
        LD      (kflags),A
.kept:  SCF
        RET
.fast:  CALL    line_stat           ; HL as STAT gives it, from the ports and rx_isr
        JR      .stat

; line_stat: at 38400 and 57600, HL as STAT (Datapack Vol. 2 p. 138) would give it: L the lines
; (CD bit 0, RI 1, the 8251's break detect 2, DSR 3, CTS 7), H the errors rx_isr saw since the
; last call (parity 3, overrun 4, framing 5, a full ring 7).
line_stat:
        IN      A,(P_SYS)
        CPL                         ; the lines read 0 when on
        LD      B,A
        AND     3                   ; CD, RI
        BIT     7,B
        JR      Z,.s1
        OR      80h                 ; CS
.s1:    LD      L,A
        IN      A,(P_STAT)
        BIT     7,A
        JR      Z,.s2
        SET     3,L                 ; DR
.s2:    BIT     6,A
        JR      Z,.s3
        SET     2,L                 ; break
.s3:    DI
        LD      A,(line_new)
        LD      H,A
        XOR     A
        LD      (line_new),A
        EI
        RET

; io_dtr: A = 0 DTR off, else on (the DTR entry, Datapack p. 142).
io_dtr:
        LD      C,A
        LD      A,(io_ok)
        OR      A
        RET     Z
        LD      A,(line_fast)       ; with rx_isr the 8251's command straight
        OR      A
        JR      NZ,.fast
        PUSH    BC
        LD      DE,E_DTR
        CALL    rs_entry
        POP     BC
        LD      A,C
        JP      tramp
.fast:  DI
        LD      A,(line_cmd)
        RES     1,A                 ; DTR
        INC     C
        DEC     C
        JR      Z,.f1
        SET     1,A
.f1:    LD      (line_cmd),A
        OUT     (P_STAT),A
        EI
        RET

; io_break: a BREAK on the line (SNDBRK, Datapack p. 142: DE = its length in characters).
io_break:
        LD      A,(io_ok)
        OR      A
        RET     Z
        LD      A,(line_fast)       ; with rx_isr the 8251's SBRK for 15 JIFFY ticks
        OR      A
        JR      NZ,.fast
        LD      DE,E_SNDBRK
        CALL    rs_entry
        LD      A,(line_idx)        ; a quarter second at the line's speed
        ADD     A,A
        LD      E,A
        LD      D,0
        LD      HL,line_brk
        ADD     HL,DE
        LD      E,(HL)
        INC     HL
        LD      D,(HL)
        JP      tramp
.fast:  LD      A,(line_cmd)
        OR      08h                 ; SBRK
        OUT     (P_STAT),A
        LD      HL,(JIFFY)
.w:     LD      DE,(JIFFY)
        EX      DE,HL
        OR      A
        SBC     HL,DE
        EX      DE,HL
        LD      A,E
        CP      15
        JR      C,.w
        LD      A,(line_cmd)
        OUT     (P_STAT),A
        RET

; ---- the receive ring: what the cartridge has received is moved here whenever the ring has room
; for the cartridge's whole buffer (127 characters; ring_top, after each character drawn) and
; while the VDP finishes a command (vdp_idle), so the cartridge is emptied in large gulps, and a
; far end that ignores RS/CS still finds at least RINGSZ - 128 + 127 characters of room; when the
; ring is full the cartridge's buffer fills and its RS/CS control stops the far end.

; ring_top: ring_fill when the ring has room for the cartridge's whole buffer. Keeps every
; register. (G26: emptying the cartridge after every character cost a LOC call
; and two inter-slot calls a character.)
ring_top:
        PUSH    AF
        PUSH    HL
        PUSH    DE
        LD      HL,(ring_cnt)
        LD      DE,RINGSZ-128
        OR      A
        SBC     HL,DE
        POP     DE
        POP     HL
        JR      NC,.full
        POP     AF
        JR      ring_fill
.full:  POP     AF
        RET

; ring_fill: moves every character the cartridge holds into the ring (as many as fit). Keeps
; every register.
ring_fill:
        PUSH    AF
        LD      A,(io_ok)
        OR      A
        JR      Z,.off
        LD      A,(line_fast)       ; with rx_isr rx_isr fills the ring
        OR      A
        JR      NZ,.off
        PUSH    BC
        PUSH    DE
        PUSH    HL
        PUSH    IX
        PUSH    IY
        CALL    ring_fill_
        POP     IY
        POP     IX
        POP     HL
        POP     DE
        POP     BC
.off:   POP     AF
        RET
; ring_fill_ (every character the cartridge holds into the ring) runs in page 3: ram.asm.

; ring_take: A = the oldest character in the ring; carry when the ring is empty. Changes HL, DE.
; Interrupts are off while it takes one (at 38400 and 57600 rx_isr fills the ring), and there
; RTS comes on again once half the ring is free.
ring_take:
        DI
        LD      HL,(ring_cnt)
        LD      A,H
        OR      L
        JR      Z,.none
        DEC     HL
        LD      (ring_cnt),HL
        LD      HL,(ring_tail)
        LD      DE,RING
        ADD     HL,DE
        LD      A,(HL)
        LD      HL,(ring_tail)
        INC     HL
        PUSH    AF
        LD      A,H
        AND     HIGH(RINGSZ-1)
        LD      H,A
        LD      (ring_tail),HL
        LD      A,(line_fast)
        OR      A
        JR      Z,.done
        LD      A,(line_cmd)
        BIT     5,A
        JR      NZ,.done
        LD      HL,(ring_cnt)
        LD      DE,RINGSZ/2
        OR      A
        SBC     HL,DE
        JR      NC,.done
        LD      A,(line_cmd)
        OR      20h                 ; RTS on
        LD      (line_cmd),A
        OUT     (P_STAT),A
.done:  POP     AF
        EI
        OR      A                   ; no carry
        RET
.none:  EI
        SCF
        RET

; io_put: A = a byte to the line. Keeps every register.
io_put:
        PUSH    AF
        PUSH    BC
        PUSH    DE
        PUSH    HL
        PUSH    IX
        PUSH    IY
        CALL    .put
        POP     IY
        POP     IX
        POP     HL
        POP     DE
        POP     BC
        POP     AF
        RET
.put:   LD      C,A
        LD      A,(io_ok)
        OR      A
        RET     Z
        LD      A,(line_fast)       ; with rx_isr straight to the 8251
        OR      A
        JR      NZ,.fast
        LD      DE,E_SNDCHR
        CALL    rs_entry
        LD      A,C
        JP      tramp
.fast:  LD      HL,(JIFFY)          ; the 8251 takes it when its buffer is free (CTS holds the
.tx:    IN      A,(P_STAT)          ; character there); after two seconds without, it is dropped
        RRCA                        ; TxRDY
        JR      C,.out
        LD      DE,(JIFFY)
        EX      DE,HL
        OR      A
        SBC     HL,DE
        EX      DE,HL
        LD      A,E
        CP      120
        JR      C,.tx
        RET
.out:   LD      A,C
        OUT     (P_DATA),A
        RET
