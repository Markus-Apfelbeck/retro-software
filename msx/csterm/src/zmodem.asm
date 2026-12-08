; ZMODEM receive (Chuck Forsberg, "The ZMODEM Inter Application File Transfer Protocol").
;
; - Auto-start: the sender's ZRQINIT header ("**", ZDLE, "B00") in the received stream starts
;   the receiver.
; - ZRINIT announces a receive buffer of ZBUFSZ bytes and no full duplex (no CANFDX, no CANOVIO):
;   the sender ends each window with ZCRCW and waits for ZACK, so the file is written while the
;   line is quiet (the disk turns interrupts off while a sector moves).
; - Headers: hex ("B"), binary with CRC-16 ("A") and binary with CRC-32 ("C"). ZRINIT announces
;   CANFC32; the subpackets after a "C" header carry a CRC-32 (low byte first), else a CRC-16.
; - ZDLE escapes (any byte the sender escapes, ZRUB0/ZRUB1), XON/XOFF dropped from the stream,
;   five CANs abort.
; - The file goes to the default drive through Disk BASIC's BDOS entry (F37Dh): FCB functions
;   F_MAKE, random block write with a record size of 1, F_CLOSE (MSX-DOS 1 compatible). Without
;   a disk system the transfer still runs to its end; the data is checked (a running CRC-16 of
;   the file, zm_fcrc) and not kept.
; - The file goes to drive A: (on the FS-A1GT the default drive under Disk BASIC can be the
;   built-in ROM disk).

ZPAD        EQU '*'
ZDLE        EQU 18h
ZDLEE       EQU ZDLE^40h
ZHEX        EQU 'B'
ZBIN        EQU 'A'
ZBIN32      EQU 'C'
CANFC32     EQU 20h
XON         EQU 11h
ZRQINIT     EQU 0
ZRINIT      EQU 1
ZACK        EQU 3
ZFILE       EQU 4
ZSKIP       EQU 5
ZNAK        EQU 6
ZFIN        EQU 8
ZRPOS       EQU 9
ZDATA       EQU 10
ZEOF        EQU 11
ZCRCE       EQU 'h'
ZCRCG       EQU 'i'
ZCRCQ       EQU 'j'
ZCRCW       EQU 'k'
ZRUB0       EQU 'l'
ZRUB1       EQU 'm'

BDOS_ENTRY  EQU 0F37Dh              ; Disk BASIC's BDOS entry (TH Chapter 3)
JIFFY       EQU 0FC9Eh              ; counts interrupts (60 a second)
F_OPEN      EQU 0Fh
F_CLOSE     EQU 10h
F_MAKE      EQU 16h
F_SETDMA    EQU 1Ah
F_RBWRITE   EQU 26h
F_RBREAD    EQU 27h
ZTIMEOUT    EQU 600                 ; 10 s in interrupts

; zdetect: A = a received byte (kept) -> carry when it completed a ZRQINIT's start.
zdetect:
        PUSH    AF
        LD      HL,zm_match
        LD      E,(HL)
        LD      D,0
        PUSH    HL
        LD      HL,zm_sig
        ADD     HL,DE
        CP      (HL)
        POP     HL
        JR      Z,.next
        LD      (HL),0              ; no: start over (the byte may begin it again)
        CP      ZPAD
        JR      NZ,.no
        INC     (HL)
        JR      .no
.next:  INC     (HL)
        LD      A,(HL)
        CP      zm_sig_end-zm_sig
        JR      NZ,.no
        LD      (HL),0
        POP     AF
        SCF
        RET
.no:    POP     AF
        OR      A
        RET
zm_sig: DB      ZPAD,ZPAD,ZDLE,ZHEX,'0','0'
zm_sig_end:

; ---- receiving bytes

; zgetb: A = the next raw byte; carry on a timeout or after CTRL+STOP (uabort).
zgetb:
        LD      HL,(JIFFY)
        LD      (zm_t0),HL
.wait:  CALL    user_stop
        RET     C
        CALL    io_get
        RET     NC
        LD      HL,(JIFFY)
        LD      DE,(zm_t0)
        OR      A
        SBC     HL,DE
        LD      DE,ZTIMEOUT
        OR      A
        SBC     HL,DE
        JR      C,.wait
        SCF
        RET

; zgetz: the next byte with ZDLE undone, XON/XOFF dropped.
; A = the byte, B = 0; or B = 1 and A = a frame end (ZCRCE..ZCRCW); carry on a timeout or an abort.
zgetz:
        CALL    zgetb
        RET     C
        CP      ZDLE
        JR      Z,.zdle
        LD      C,A
        AND     7Fh
        CP      XON
        JR      Z,zgetz
        CP      13h                 ; XOFF
        JR      Z,zgetz
        LD      A,C
        LD      B,0
        OR      A
        RET
.zdle:  LD      A,1
        LD      (zm_cans),A
.zd2:   CALL    zgetb
        RET     C
        CP      ZDLE
        JR      NZ,.zd3
        LD      HL,zm_cans          ; CAN CAN CAN CAN CAN: the sender gave up
        INC     (HL)
        LD      A,(HL)
        CP      5
        JR      C,.zd2
        SCF
        RET
.zd3:   LD      C,A
        AND     7Fh
        CP      XON
        JR      Z,.zd2
        CP      13h
        JR      Z,.zd2
        LD      A,C
        CP      ZCRCE
        JR      C,.esc
        CP      ZCRCW+1
        JR      NC,.rub
        LD      B,1                 ; a frame end
        OR      A
        RET
.rub:   CP      ZRUB0
        JR      NZ,.rub1
        LD      A,7Fh
        JR      .ok
.rub1:  CP      ZRUB1
        JR      NZ,.esc
        LD      A,0FFh
        JR      .ok
.esc:   XOR     40h
.ok:    LD      B,0
        OR      A
        RET

; crc16: HL = the CRC (CCITT, polynomial 1021h, MSB first), A = a byte -> HL updated, by the
; table (crc16.inc): HL = (HL << 8) ^ table[(HL >> 8) ^ A]. Keeps BC and DE. (G28: the bitwise form cost about 70 us a byte on the R800, 0.15 s a 2 KB window while the
; line waited.)
crc16:
        XOR     H
        PUSH    BC
        LD      C,A
        LD      B,0
        LD      A,L
        LD      HL,crc16_hi
        ADD     HL,BC
        XOR     (HL)                ; the new high byte: the old low byte ^ the entry's high byte
        INC     H                   ; the entry's low byte, 256 bytes on
        LD      L,(HL)
        LD      H,A
        POP     BC
        RET

; hexval: A = a hex digit (lower or upper case) -> A = 0-15; carry if not one.
hexval:
        SUB     '0'
        RET     C
        CP      10
        CCF
        RET     NC
        OR      20h                 ; 'A'-'F' -> 'a'-'f' (after the subtraction: 11h..16h | 20h)
        SUB     'a'-'0'
        RET     C
        CP      6
        CCF
        RET     C
        ADD     A,10
        RET

; zhexbyte: A = two hex digits read -> the byte; carry on a timeout or a bad digit.
zhexbyte:
        CALL    zgetb
        RET     C
        CALL    hexval
        RET     C
        RLCA
        RLCA
        RLCA
        RLCA
        LD      C,A
        PUSH    BC
        CALL    zgetb
        POP     BC
        RET     C
        CALL    hexval
        RET     C
        OR      C
        RET

; zrecv_header: A = the next header's type, its 4 bytes at zm_hdr+1; carry on a timeout, a bad
; CRC, a header kind not taken, or an abort.
zrecv_header:
        LD      HL,(JIFFY)
        LD      (zm_t1),HL
.pad:   CALL    zgetb
        RET     C
        CP      ZPAD
        JR      Z,.pads
        ; anything else before a header: give up after the timeout
        LD      HL,(JIFFY)
        LD      DE,(zm_t1)
        OR      A
        SBC     HL,DE
        LD      DE,ZTIMEOUT
        SBC     HL,DE
        JR      C,.pad
        SCF
        RET
.pads:  CALL    zgetb
        RET     C
        CP      ZPAD
        JR      Z,.pads
        CP      ZDLE
        JR      NZ,.pad
        CALL    zgetb
        RET     C
        CP      ZHEX
        JR      Z,.hex
        CP      ZBIN32
        JR      Z,.b32
        CP      ZBIN
        JR      NZ,.pad
        XOR     A                   ; the subpackets that follow: CRC-16
        LD      (zm_c32),A
        ; binary, CRC-16: type, 4 bytes, CRC high, CRC low (all ZDLE-escaped)
        LD      IX,zm_hdr
        LD      B,7
.bin:   PUSH    BC
        CALL    zgetz
        LD      C,B
        POP     DE
        LD      B,D
        RET     C
        DEC     C
        JR      Z,.bad              ; a frame end inside a header
        LD      (IX+0),A
        INC     IX
        DJNZ    .bin
        JR      .check
.b32:   ; binary, CRC-32: type, 4 bytes, the CRC low byte first (all ZDLE-escaped)
        LD      A,1
        LD      (zm_c32),A
        CALL    zc_init
        LD      IX,zm_hdr
        LD      B,9
.b3:    PUSH    BC
        CALL    zgetz
        LD      C,B
        POP     DE
        LD      B,D
        RET     C
        DEC     C
        JR      Z,.bad              ; a frame end inside a header
        PUSH    BC
        PUSH    AF
        CALL    crc32
        POP     AF
        POP     BC
        LD      (IX+0),A
        LD      A,B
        CP      5
        JR      C,.b4               ; the CRC's bytes are not kept
        INC     IX
.b4:    DJNZ    .b3
        CALL    zc_check
        JR      NZ,.bad
        LD      A,(zm_hdr)
        OR      A
        RET
.hex:   XOR     A
        LD      (zm_c32),A
        LD      IX,zm_hdr
        LD      B,7
.hx:    PUSH    BC
        CALL    zhexbyte
        POP     BC
        RET     C
        LD      (IX+0),A
        INC     IX
        DJNZ    .hx
        ; CR, LF (and an XON) follow; the next header search skips them
.check: LD      HL,0
        LD      IX,zm_hdr
        LD      C,7
.crc:   LD      A,(IX+0)
        INC     IX
        PUSH    BC
        CALL    crc16
        POP     BC
        DEC     C
        JR      NZ,.crc
        LD      A,H                 ; over the CRC itself: 0 when it was right
        OR      L
        JR      NZ,.bad
        LD      A,(zm_hdr)
        OR      A
        RET
.bad:   SCF
        RET

; zrecv_data: a data subpacket into HL (at most BC bytes) -> BC = its length, A = its frame end;
; carry on a bad CRC, a timeout, an abort or too long a subpacket.
zrecv_data:
        LD      (zm_dst),HL
        LD      (zm_room),BC
        LD      HL,0
        LD      (zm_len),HL
        CALL    zc_init
.byte:  CALL    zgetz
        RET     C
        PUSH    BC
        PUSH    AF
        CALL    zc_byte             ; the frame end is in the CRC too
        POP     AF
        POP     BC
        DEC     B
        JR      Z,.end
        LD      HL,(zm_room)
        LD      DE,(zm_len)
        OR      A
        SBC     HL,DE
        JR      Z,.long
        LD      HL,(zm_dst)
        LD      (HL),A
        INC     HL
        LD      (zm_dst),HL
        LD      HL,(zm_len)
        INC     HL
        LD      (zm_len),HL
        JR      .byte
.long:  SCF
        RET
.end:   LD      (zm_end),A
        LD      B,2                 ; the CRC: 2 bytes (high first) or 4 (low first)
        LD      A,(zm_c32)
        OR      A
        JR      Z,.c2
        LD      B,4
.c2:    PUSH    BC
        CALL    zgetz
        POP     BC
        RET     C
        PUSH    BC
        CALL    zc_byte
        POP     BC
        DJNZ    .c2
        CALL    zc_check
        SCF
        RET     NZ
        LD      BC,(zm_len)
        LD      A,(zm_end)
        OR      A
        RET

; zc_init, zc_byte (A), zc_check (Z when right): the CRC of the frame being received, CRC-16 or
; CRC-32 as zm_c32 says. Over the data and the CRC itself, CRC-16 ends at 0 and CRC-32 (kept
; without its final inversion) at the residue DEBB20E3h.
zc_init:
        LD      A,(zm_c32)
        OR      A
        LD      HL,0
        JR      Z,.16
        DEC     HL
        LD      (zm_crc32+2),HL
        LD      (zm_crc32),HL
        RET
.16:    LD      (zm_crc),HL
        RET
zc_byte:
        LD      C,A
        LD      A,(zm_c32)
        OR      A
        LD      A,C
        JR      NZ,crc32
        LD      HL,(zm_crc)
        CALL    crc16
        LD      (zm_crc),HL
        RET
zc_check:
        LD      A,(zm_c32)
        OR      A
        JR      NZ,.32
        LD      HL,(zm_crc)
        LD      A,H
        OR      L
        RET
.32:    LD      HL,zm_crc32
        LD      A,(HL)
        CP      0E3h
        RET     NZ
        INC     HL
        LD      A,(HL)
        CP      20h
        RET     NZ
        INC     HL
        LD      A,(HL)
        CP      0BBh
        RET     NZ
        INC     HL
        LD      A,(HL)
        CP      0DEh
        RET

; crc32: A = a byte -> zm_crc32 (4 bytes, low first) updated, by the table (crc32.inc).
crc32:
        LD      HL,zm_crc32
        XOR     (HL)
        LD      L,A
        LD      H,0
        ADD     HL,HL
        ADD     HL,HL
        LD      DE,crc32_tab
        ADD     HL,DE
        LD      DE,zm_crc32
        LD      A,(zm_crc32+1)
        XOR     (HL)
        LD      (DE),A
        INC     HL
        INC     DE
        LD      A,(zm_crc32+2)
        XOR     (HL)
        LD      (DE),A
        INC     HL
        INC     DE
        LD      A,(zm_crc32+3)
        XOR     (HL)
        LD      (DE),A
        INC     HL
        INC     DE
        LD      A,(HL)
        LD      (DE),A
        RET

        IF      !MEGA
        INCLUDE "crc32.inc"         ; (the MegaROM's is in bank 1, which stays in: csterm.asm)
        ENDIF
        INCLUDE "crc16.inc"         ; (in the MegaROM's bank 0 too: bank 1 has less room, 7 Dec 2026)

; ---- sending

; zsend_hex: A = type, zm_out (4 bytes, P0..P3) -> a hex header ("**", ZDLE, "B", type, 4 bytes,
; CRC, CR, LF with bit 7 set, then XON except after ZACK and ZFIN).
zsend_hex:
        LD      (zm_otype),A
        LD      A,ZPAD
        CALL    io_put
        LD      A,ZPAD
        CALL    io_put
        LD      A,ZDLE
        CALL    io_put
        LD      A,ZHEX
        CALL    io_put
        LD      HL,0
        LD      (zm_crc),HL
        LD      A,(zm_otype)
        CALL    .one
        LD      IX,zm_out
        LD      B,4
.p:     LD      A,(IX+0)
        INC     IX
        PUSH    BC
        CALL    .one
        POP     BC
        DJNZ    .p
        LD      HL,(zm_crc)
        PUSH    HL
        LD      A,H
        CALL    .hex2
        POP     HL
        LD      A,L
        CALL    .hex2
        LD      A,0Dh
        CALL    io_put
        LD      A,8Ah
        CALL    io_put
        LD      A,(zm_otype)
        CP      ZACK
        RET     Z
        CP      ZFIN
        RET     Z
        LD      A,XON
        JP      io_put
.one:   PUSH    AF                  ; a header byte: into the CRC, out as two hex digits
        LD      HL,(zm_crc)
        CALL    crc16
        LD      (zm_crc),HL
        POP     AF
.hex2:  PUSH    AF
        RRCA
        RRCA
        RRCA
        RRCA
        CALL    .dig
        POP     AF
.dig:   AND     0Fh
        ADD     A,'0'
        CP      '9'+1
        JR      C,.d
        ADD     A,'a'-'9'-1
.d:     JP      io_put

; zsend_pos: A = type; the 4 bytes are zm_pos (a position header: ZRPOS, ZACK).
zsend_pos:
        LD      HL,(zm_pos)
        LD      (zm_out),HL
        LD      HL,(zm_pos+2)
        LD      (zm_out+2),HL
        JP      zsend_hex

; zsend_rinit: ZRINIT with the buffer size (P0, P1) and CANFC32 (P3 = ZF0).
zsend_rinit:
        LD      HL,ZBUFSZ
        LD      A,(big_ok)          ; the 16 KB window in page-2 RAM when there is one (big_check)
        OR      A
        JR      Z,.size
        LD      HL,BIGWIN
.size:
        LD      (zm_out),HL
        LD      HL,CANFC32*256
        LD      (zm_out+2),HL
        LD      A,ZRINIT
        JP      zsend_hex

; ---- the receiver

; zm_receive: from the auto-start to ZFIN. The terminal is told what happened in a line of text.
zm_receive:
        XOR     A
        LD      (uabort),A
        LD      A,M_ZSTART
        CALL    ui_msg
        CALL    line_xfer_note      ; at 57600: 38400 is faster for files
        ; a disk system? (Disk BASIC's BDOS entry is a JP once it is up)
        LD      A,(BDOS_ENTRY)
        CP      0C3h
        LD      A,1
        JR      Z,.disk
        XOR     A
.disk:  LD      (zm_disk),A
        XOR     A
        LD      (zm_open),A
        LD      (zm_tries),A
        LD      HL,0
        LD      (zm_pos),HL
        LD      (zm_pos+2),HL
        LD      (zm_buflen),HL
        LD      (zm_fcrc),HL
        LD      (big_len),HL
.rinit: CALL    zsend_rinit
.loop:  CALL    zrecv_header
        JR      NC,.got
        LD      A,(uabort)          ; CTRL+STOP: the sender is told to stop
        OR      A
        JP      NZ,.stop
        LD      HL,zm_tries
        INC     (HL)
        LD      A,(HL)
        CP      10
        JP      NC,.fail
        LD      A,(zm_open)         ; a lost header: ask for the data again, or for the file
        OR      A
        JR      Z,.rinit
        LD      A,ZRPOS
        CALL    zsend_pos
        JR      .loop
.got:   XOR     A
        LD      (zm_tries),A
        LD      A,(zm_hdr)
        CP      ZRQINIT
        JR      Z,.rinit
        CP      ZFILE
        JR      Z,.file
        CP      ZDATA
        JR      Z,.data
        CP      ZEOF
        JP      Z,.eof
        CP      ZFIN
        JP      Z,.fin
        JR      .rinit

.file:  LD      HL,zm_info
        LD      BC,127
        CALL    zrecv_data
        JR      C,.rinit            ; a bad file information: ZRINIT again (the sender repeats ZFILE)
        LD      HL,zm_info
        ADD     HL,BC
        LD      (HL),0
        CALL    zm_make
        JP      C,.fail
        LD      A,1
        LD      (zm_open),A
        LD      HL,0
        LD      (zm_pos),HL
        LD      (zm_pos+2),HL
        LD      (zm_buflen),HL
        LD      (zm_fcrc),HL
        LD      (big_len),HL
        LD      A,ZRPOS
        CALL    zsend_pos
        JR      .loop

.data:  ; the position must be ours, else the sender is asked for ours
        LD      HL,(zm_hdr+1)
        LD      DE,(zm_pos)
        OR      A
        SBC     HL,DE
        JP      NZ,.repos
        LD      HL,(zm_hdr+3)
        LD      DE,(zm_pos+2)
        OR      A
        SBC     HL,DE
        JR      NZ,.repos
.sub:   LD      HL,ZBUF
        LD      DE,(zm_buflen)
        ADD     HL,DE
        PUSH    HL
        LD      HL,ZBUFSZ
        OR      A
        SBC     HL,DE
        LD      B,H
        LD      C,L
        POP     HL
        CALL    zrecv_data
        JR      C,.bad              ; a bad subpacket is dropped; the sender starts again at zm_pos
        PUSH    AF
        LD      HL,(zm_buflen)
        ADD     HL,BC
        LD      (zm_buflen),HL
        LD      HL,(zm_pos)
        ADD     HL,BC
        LD      (zm_pos),HL
        JR      NC,.nc
        LD      HL,(zm_pos+2)
        INC     HL
        LD      (zm_pos+2),HL
.nc:    LD      A,(big_ok)          ; the 16 KB window: ZBUF onto it before the next subpacket
        OR      A                   ; could not fit (a subpacket is at most 1024 bytes)
        JR      Z,.nobig
        LD      HL,(zm_buflen)
        LD      DE,ZBUFSZ-1024+1
        OR      A
        SBC     HL,DE
        JR      C,.nobig
        CALL    big_stage
        JR      NC,.nobig
        POP     AF
        JP      .fail
.nobig: POP     AF
        CP      ZCRCG
        JR      Z,.sub
        CP      ZCRCQ
        JR      NZ,.nq
        LD      A,ZACK
        CALL    zsend_pos
        JR      .sub
.nq:    CP      ZCRCW
        JP      NZ,.loop            ; ZCRCE: the frame ends; ZEOF or more data follow
        CALL    zm_flush
        JP      C,.fail
        LD      A,ZACK
        CALL    zsend_pos
        JP      .loop
.bad:   ; CTRL+STOP: no disk call now (Disk BASIC would take a held CTRL+STOP for its own and
        ; leave to BASIC); the window is dropped and the sender told to stop
        LD      A,(uabort)
        OR      A
        JP      NZ,.stop
        ; what came before it is good: out to the file first, so the window the sender starts
        ; at zm_pos finds the whole buffer free (it counts its window from there)
        CALL    zm_flush
        JP      C,.fail
.repos: CALL    zm_flush
        JP      C,.fail
        LD      A,ZRPOS
        CALL    zsend_pos
        JP      .loop

.eof:   LD      HL,(zm_hdr+1)
        LD      DE,(zm_pos)
        OR      A
        SBC     HL,DE
        JP      NZ,.loop            ; an EOF ahead of our data: ignored, data will follow
        CALL    zm_flush
        JP      C,.fail
        LD      A,(zm_disk)
        OR      A
        JR      Z,.nclose
        LD      DE,zm_fcb
        LD      C,F_CLOSE
        CALL    BDOS
.nclose:
        XOR     A
        LD      (zm_open),A
        CALL    zm_report
        JP      .rinit

.fin:   LD      HL,0
        LD      (zm_out),HL
        LD      (zm_out+2),HL
        LD      A,ZFIN
        CALL    zsend_hex
        LD      B,8                 ; the sender's "OO", over and out (after the CR LF of its ZFIN)
.oo:    PUSH    BC
        CALL    zgetb
        POP     BC
        JR      C,.over
        CP      'O'
        JR      Z,.o2
        DJNZ    .oo
        JR      .over
.o2:    CALL    zgetb
.over:  LD      A,1
        LD      (zm_done),A
        RET

.stop:  CALL    zm_cancel8          ; (what the sender still had on its way is not shown as text)
.fail:  LD      A,M_FAIL
        CALL    ui_msg
        LD      A,(zm_open)
        OR      A
        RET     Z
        LD      A,(zm_disk)
        OR      A
        RET     Z
.held:  CALL    BREAKX              ; the file closed once CTRL+STOP is up (as above)
        JR      C,.held
        LD      DE,zm_fcb
        LD      C,F_CLOSE
        JP      BDOS

; zm_cancel8: the ZMODEM document's abort to the other side, eight CANs and eight backspaces, then
; the line purged (download, upload, and the 32 KB form's answer to a ZMODEM receiver).
zm_cancel8:
        LD      B,8
.can:   LD      A,ZDLE
        CALL    io_put
        DJNZ    .can
        LD      B,8
.bs:    LD      A,8
        CALL    io_put
        DJNZ    .bs
        JP      zm_purge

; BDOS: C = the function (DE, HL as it takes them) through Disk BASIC's entry. The entry is
; meant for code a BASIC program put in its own RAM (TH Chapter 3), so page 2 is RAM again for
; the call (this cartridge has it otherwise), then the cartridge comes back there. This code is in
; page 1, which stays.
BDOS:
        PUSH    HL
        PUSH    DE
        PUSH    BC
        CALL    line_hold           ; the sender held while the disk keeps interrupts off (rs232.asm)
        LD      A,(ramslot3)
        LD      H,80h
        CALL    ENASLT
        EI
        POP     BC
        POP     DE
        POP     HL
        CALL    BDOS_ENTRY
        PUSH    AF
        PUSH    HL
        PUSH    BC
        LD      A,(ourslot)
        LD      H,80h
        CALL    ENASLT
        EI
        ; the turbo R's disk system does its floppy work on the Z80 and stays there: the
        ; program's own CPU back (measured on the FS-A1GT: Z80 after F_MAKE)
        LD      A,(cpumode)
        CP      0FFh
        JR      Z,.cpu
        OR      80h                 ; the turbo LED as the CPU
        CALL    CHGCPU
.cpu:   CALL    line_go
        POP     BC
        POP     HL
        POP     AF
        RET

; zm_close: the file closed, if one is open on a disk.
zm_close:
        LD      A,(zm_open)
        OR      A
        RET     Z
        XOR     A
        LD      (zm_open),A
        LD      A,(zm_disk)
        OR      A
        RET     Z
        LD      DE,zm_fcb
        LD      C,F_CLOSE
        CALL    BDOS
        LD      (zm_rc+2),A
        ; MSX-DOS 2 keeps the directory in its buffers after the close: the disk reset (0Dh,
        ; in MSX-DOS 1 and 2) writes them out
        LD      C,0Dh
        JP      BDOS

; zm_purge: after CTRL+STOP the line is read and dropped until it has been quiet for a second,
; five seconds at most (a sender that ignores the CANs cannot hold the terminal).
zm_purge:
        LD      HL,(JIFFY)
        LD      (zm_t0),HL          ; the start
.q:     LD      HL,(JIFFY)
        LD      (zm_t1),HL          ; quiet since
.p:     LD      HL,(JIFFY)
        LD      DE,(zm_t0)
        OR      A
        SBC     HL,DE
        LD      DE,300
        OR      A
        SBC     HL,DE
        RET     NC
        CALL    io_get
        JR      NC,.q
        LD      HL,(JIFFY)
        LD      DE,(zm_t1)
        OR      A
        SBC     HL,DE
        LD      DE,60
        OR      A
        SBC     HL,DE
        JR      C,.p
        RET

; zm_flush: the window (ZBUF, zm_buflen bytes) to the file; carry on a disk error.
zm_flush:
        LD      A,(big_ok)
        OR      A
        JR      Z,.small
        CALL    big_stage           ; the 16 KB window: ZBUF onto it, then the window to the file
        RET     C
        JP      big_write
.small: LD      HL,(zm_buflen)
        LD      A,H
        OR      L
        RET     Z
        CALL    zm_fcrc_buf
        LD      A,(zm_disk)
        OR      A
        JR      Z,.done             ; no disk system: the data is checked, not kept
        LD      DE,ZBUF
        LD      C,F_SETDMA
        CALL    BDOS
        LD      HL,(zm_buflen)
        LD      DE,zm_fcb
        LD      C,F_RBWRITE
        CALL    BDOS
        LD      (zm_rc+1),A
        OR      A
        SCF
        RET     NZ
.done:  LD      HL,0
        LD      (zm_buflen),HL
        OR      A
        RET

; zm_fcrc_buf: the file's running CRC-16 (zm_fcrc; shown, and checked by the tests) over ZBUF's
; zm_buflen bytes.
zm_fcrc_buf:
        LD      BC,(zm_buflen)
        LD      DE,ZBUF
        LD      HL,(zm_fcrc)
.fc:    LD      A,(DE)
        INC     DE
        CALL    crc16
        DEC     BC
        LD      A,B
        OR      C
        JR      NZ,.fc
        LD      (zm_fcrc),HL
        RET

; ---- the 16 KB receive window (G28): in the MegaROM, whose page 2 holds only
; data (bank 1), the window is page 2 of the RAM slot (8000h-BFFFh, BASIC's program area, unused
; while CSTERM runs; Disk BASIC's own work stays below HIMEM in page 3). ZBUF stays the receive
; buffer: each time it has less room than a subpacket, its bytes go onto the window's end, and
; the window goes to the file in one BDOS call at the sender's ZCRCW, on a bad subpacket or a new
; position, and at ZEOF. ZRINIT announces 16 KB, so the sender waits for ZACK after 16 KB instead
; of 2 KB: a disk call costs about 0.5 s however much it writes. Page 2 is RAM only inside
; big_stage's copy and the BDOS wrapper, so every way out (CTRL+STOP, an error, a lost line)
; finds bank 1 there. The 32 KB form's page 2 holds code: it keeps the 2 KB window.

; big_check: at the start: page 2 of the RAM slot (BIGPROBE: another slot, for the checks) keeps
; 55h and AAh at 8000h and BF00h without changing page 3 at C000h and FF00h (a 16 KB machine's
; RAM seen twice); big_ok 1 when it does (MegaROM only). Changes AF, BC, DE, HL.
big_check:
        XOR     A
        LD      (big_ok),A
        IF      MEGA
        IF      BIGPROBE < 0
        LD      A,(ramslot3)
        ELSE
        LD      A,BIGPROBE
        ENDIF
        LD      H,80h
        CALL    ENASLT              ; (interrupts off)
        LD      HL,8000h
        CALL    .cell
        JR      NZ,.back
        LD      HL,0BF00h
        CALL    .cell
        JR      NZ,.back
        LD      A,1
        LD      (big_ok),A
.back:  LD      A,(ourslot)         ; bank 1 in page 2 again
        LD      H,80h
        CALL    ENASLT
        EI
        ENDIF
        RET
        IF      MEGA
.cell:  LD      B,(HL)              ; (HL) keeps 55h and AAh, page 3 4000h on stays; Z when so
        PUSH    HL
        LD      DE,4000h
        ADD     HL,DE
        LD      C,(HL)              ; page 3's byte
        EX      DE,HL               ; DE = its address
        POP     HL
        LD      (HL),55h
        LD      A,(HL)
        CP      55h
        JR      NZ,.r
        LD      A,(DE)
        CP      C
        JR      NZ,.r
        LD      (HL),0AAh
        LD      A,(HL)
        CP      0AAh
        JR      NZ,.r
        LD      A,(DE)
        CP      C
.r:     LD      (HL),B
        RET
        ENDIF

; big_stage: ZBUF's zm_buflen bytes (their CRC-16 into zm_fcrc first) onto the window's end; a
; window too full for them goes to the file first. Carry: a disk error.
big_stage:
        LD      HL,(zm_buflen)
        LD      A,H
        OR      L
        RET     Z
        CALL    zm_fcrc_buf
        LD      HL,(big_len)
        LD      DE,(zm_buflen)
        ADD     HL,DE
        LD      DE,BIGWIN+1
        OR      A
        SBC     HL,DE
        JR      C,.fits
        CALL    big_write
        RET     C
.fits:  LD      A,(ramslot3)        ; page 2: the RAM; interrupts on for the copy (no interrupt
        LD      H,80h               ; routine looks at page 2; the copy of 2 KB takes about 6 ms,
        CALL    ENASLT              ; a dozen characters at 19200)
        EI
        LD      HL,(big_len)
        LD      DE,8000h
        ADD     HL,DE
        EX      DE,HL
        LD      HL,ZBUF
        LD      BC,(zm_buflen)
        LDIR
        LD      A,(ourslot)         ; page 2: bank 1 again
        LD      H,80h
        CALL    ENASLT
        EI
        LD      HL,(big_len)
        LD      DE,(zm_buflen)
        ADD     HL,DE
        LD      (big_len),HL
        LD      HL,0
        LD      (zm_buflen),HL
        OR      A
        RET

; big_write: the window's big_len bytes to the file from 8000h (the BDOS wrapper puts the RAM in
; page 2 for the call). Carry: a disk error.
big_write:
        LD      HL,(big_len)
        LD      A,H
        OR      L
        RET     Z
        LD      A,(zm_disk)
        OR      A
        JR      Z,.done
        LD      DE,8000h
        LD      C,F_SETDMA
        CALL    BDOS
        LD      HL,(big_len)
        LD      DE,zm_fcb
        LD      C,F_RBWRITE
        CALL    BDOS
        LD      (zm_rc+1),A
        OR      A
        SCF
        RET     NZ
.done:  LD      HL,0
        LD      (big_len),HL
        OR      A
        RET

; zm_make: the file named in zm_info (its path's last part, cut to 8.3, upper case) made on
; drive A:; carry when it can't be. zm_openf: the same file opened (the upload); its size is at
; zm_fcb+10h then.
zm_make:
        LD      C,F_MAKE
        JR      zm_fcbcall
zm_openf:
        LD      C,F_OPEN
zm_fcbcall:                         ; C = the BDOS function, kept to the call
        LD      HL,zm_fcb
        LD      B,37
.clr:   LD      (HL),0
        INC     HL
        DJNZ    .clr
        LD      HL,zm_fcb+1
        LD      B,11
.sp:    LD      (HL),' '
        INC     HL
        DJNZ    .sp
        ; the last part of the path
        LD      HL,zm_info
        LD      DE,zm_info
.find:  LD      A,(HL)
        INC     HL
        OR      A
        JR      Z,.found
        CP      '/'
        JR      Z,.slash
        CP      '\\'
        JR      NZ,.find
.slash: LD      D,H
        LD      E,L
        JR      .find
.found: EX      DE,HL               ; HL = the name
        LD      DE,zm_fcb+1
        LD      B,8
.name:  LD      A,(HL)
        OR      A
        JR      Z,.made
        INC     HL
        CP      '.'
        JR      Z,.ext
        CALL    .char
        DEC     B
        JR      NZ,.name
.skip:  LD      A,(HL)              ; a longer name: up to its dot
        OR      A
        JR      Z,.made
        INC     HL
        CP      '.'
        JR      NZ,.skip
.ext:   LD      DE,zm_fcb+9
        LD      B,3
.e:     LD      A,(HL)
        OR      A
        JR      Z,.made
        INC     HL
        CALL    .char
        DJNZ    .e
.made:  LD      A,1                 ; drive A: (the FS-A1GT's default drive can be its ROM disk)
        LD      (zm_fcb),A
        LD      A,(zm_disk)
        OR      A
        RET     Z                   ; no disk system: nothing to make (NC)
        PUSH    BC
        LD      C,19h               ; the current drive (for the checks)
        CALL    BDOS
        LD      (zm_rc+3),A
        POP     BC
        LD      DE,zm_fcb
        CALL    BDOS
        LD      (zm_rc),A           ; the BDOS's answers, kept for the checks
        INC     A                   ; FFh: no
        SCF
        RET     Z
        LD      HL,1
        LD      (zm_fcb+0Eh),HL     ; the record size: 1 byte
        LD      HL,0
        LD      (zm_fcb+21h),HL     ; the random record: 0
        LD      (zm_fcb+23h),HL
        OR      A
        RET
.char:  CP      'a'
        JR      C,.c1
        CP      'z'+1
        JR      NC,.c1
        SUB     20h
.c1:    CP      21h                 ; spaces and controls become "_"
        JR      NC,.c2
        LD      A,'_'
.c2:    LD      (DE),A
        INC     DE
        RET

; zm_report: "[NAME.EXT n bytes received]" (or "... not kept" without a disk), in the language.
zm_report:
        LD      A,M_GOT
        CALL    ui_msg
        CALL    zm_print_name
        LD      A,' '
        CALL    term_put_raw
        CALL    zm_print_pos
        LD      A,(zm_disk)
        OR      A
        LD      A,M_BYTES
        JR      NZ,.kept
        LD      A,M_NODISK
.kept:  JP      ui_msg

; zm_print_name: the file's 8.3 name from the FCB through the terminal.
zm_print_name:
        LD      HL,zm_fcb+1
        LD      B,11
.c:     LD      A,B
        CP      3
        JR      NZ,.nd
        LD      A,(HL)
        CP      ' '
        JR      Z,.nd
        PUSH    HL
        PUSH    BC
        LD      A,'.'
        CALL    term_put_raw
        POP     BC
        POP     HL
.nd:    LD      A,(HL)
        INC     HL
        CP      ' '
        JR      Z,.sk
        PUSH    HL
        PUSH    BC
        CALL    term_put_raw
        POP     BC
        POP     HL
.sk:    DJNZ    .c
        RET

; zm_print: HL = a 0-ended text, through the terminal.
zm_print:
        LD      A,(HL)
        OR      A
        RET     Z
        INC     HL
        PUSH    HL
        CALL    term_put_raw
        POP     HL
        JR      zm_print

; zm_div10: the 32-bit number at zm_t0 (low word) and zm_t1 (high word) divided by 10 in place;
; A = the remainder. Keeps C, DE.
zm_div10:
        PUSH    DE
        LD      HL,zm_t1+1          ; from the highest byte down: remainder * 256 + byte, / 10
        LD      B,4
        XOR     A
.byte:  PUSH    BC
        LD      E,(HL)              ; A:E = the remainder and the byte (A < 10)
        LD      B,8
        LD      D,0                 ; the quotient byte
.bit:   SLA     E
        RLA
        SLA     D
        CP      10
        JR      C,.n
        SUB     10
        INC     D
.n:     DJNZ    .bit
        LD      (HL),D
        POP     BC
        DEC     HL
        DJNZ    .byte
        POP     DE
        RET

; zm_print_pos: zm_pos (32 bits) in decimal through the terminal.
zm_print_pos:
        LD      HL,(zm_pos)
        LD      (zm_t0),HL
        LD      HL,(zm_pos+2)
        LD      (zm_t1),HL
        LD      B,0                 ; digits pushed
.div:   PUSH    BC
        CALL    zm_div10            ; A = the remainder
        POP     BC
        ADD     A,'0'
        PUSH    AF
        INC     B
        LD      HL,(zm_t0)
        LD      A,H
        OR      L
        LD      HL,(zm_t1)
        OR      H
        OR      L
        JR      NZ,.div
.out:   POP     AF
        PUSH    BC
        CALL    term_put_raw
        POP     BC
        DJNZ    .out
        RET

; zm_print_num: HL in decimal through the terminal.
zm_print_num:
        LD      B,0                 ; digits pushed
        LD      DE,10
.div:   PUSH    BC
        CALL    div10               ; HL = HL / 10, A = remainder
        POP     BC
        ADD     A,'0'
        PUSH    AF
        INC     B
        LD      A,H
        OR      L
        JR      NZ,.div
.out:   POP     AF
        PUSH    BC
        CALL    term_put_raw
        POP     BC
        DJNZ    .out
        RET

; div10: HL = HL / 10, A = HL mod 10.
div10:
        XOR     A
        LD      B,16
.d:     ADD     HL,HL
        RLA
        CP      10
        JR      C,.n
        SUB     10
        INC     L
.n:     DJNZ    .d
        RET

