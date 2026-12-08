; ZMODEM send, the upload's second protocol, in the MegaROM form only (csterm.asm; project decision
; 7 Dec 2026: the 32 KB form has no room for it and answers a ZMODEM receiver as xm_upload says)
; (G10; Chuck Forsberg, "The ZMODEM Inter Application File Transfer Protocol"). xm_upload starts it when the receiver's first sign
; is a ZRINIT header (a receiver such as rz sends it when it starts); "C" or NAK there is XMODEM.
; - ZFILE (a binary header) with the file information subpacket: "NAME.EXT", 0, the length in
;   decimal, 0; the receiver answers ZRPOS (where to start), ZSKIP (not wanted) or ZRINIT again.
; - From the position: ZDATA, then subpackets of up to 1 KB, ZCRCG inside a window and ZCRCW at
;   its end (the sender waits for ZACK); the window is the receiver's buffer, at most 2 KB (one
;   read of the file into ZBUF). ZRPOS or silence at a window's end: from that position again.
;   The last subpacket ends with ZCRCE, then ZEOF; the receiver's ZRINIT means the file is done.
; - Binary headers and subpackets carry CRC-16 (CRC-32 is the sender's choice and not needed);
;   ZDLE, DLE, XON, XOFF and their bit-7 forms are escaped, every control character too when the
;   receiver's ZRINIT asks for it (ESCCTL).
; - ZFIN, the receiver's ZFIN, "OO". CTRL+STOP: eight CANs and eight backspaces.

ESCCTL      EQU 40h
ZBIN_CRC    EQU 'A'

; zu_send: the open file (zm_fcb) to the receiver whose ZRINIT is in zm_hdr.
zu_send:
        LD      A,(zm_hdr+4)        ; ZF0: the receiver's capabilities
        AND     ESCCTL
        LD      (xm_chk),A          ; every control character escaped
        LD      HL,(zm_hdr+1)       ; its buffer (0: no limit) -> the window, at most ZBUFSZ
        LD      A,H
        OR      L
        JR      Z,.big
        LD      DE,ZBUFSZ+1
        OR      A
        SBC     HL,DE
        ADD     HL,DE
        JR      C,.win
.big:   LD      HL,ZBUFSZ
.win:   LD      (zm_room),HL
        LD      A,10
        LD      (zm_tries),A
.file:  CALL    zu_zero
        LD      A,ZFILE
        CALL    zu_binhdr
        CALL    zu_finfo
.fans:  CALL    zrecv_header
        JR      C,.fagain
        CP      ZRPOS
        JR      Z,.pos
        CP      ZSKIP
        JP      Z,.fin
        CP      ZRINIT
        JR      NZ,.fans
.fagain:
        LD      A,(uabort)
        OR      A
        JP      NZ,zu_cancel
        LD      HL,zm_tries
        DEC     (HL)
        JP      Z,zu_cancel
        JR      .file
.pos:   LD      A,10
        LD      (zm_tries),A
.repos: LD      HL,(zm_hdr+1)       ; the position asked for: the file read from there
        LD      (zm_pos),HL
        LD      (zm_fcb+21h),HL
        LD      HL,(zm_hdr+3)
        LD      (zm_pos+2),HL
        LD      A,L
        LD      (zm_fcb+23h),A
        XOR     A
        LD      (zm_fcb+24h),A
.window:
        LD      DE,ZBUF             ; the next window from the file
        LD      C,F_SETDMA
        CALL    BDOS
        LD      HL,(zm_room)
        LD      DE,zm_fcb
        LD      C,F_RBREAD
        CALL    BDOS
        LD      (zm_buflen),HL      ; what is left of the window to send
        LD      (zm_len),HL         ; what the window read (less than asked: the file ends in it)
        LD      A,H
        OR      L
        JP      Z,.eof              ; nothing more: ZEOF
        LD      HL,(zm_pos)         ; ZDATA at the window's position
        LD      (zm_out),HL
        LD      HL,(zm_pos+2)
        LD      (zm_out+2),HL
        LD      A,ZDATA
        CALL    zu_binhdr
        LD      HL,ZBUF
        LD      (zm_dst),HL
.sub:   LD      HL,(zm_buflen)      ; a subpacket: up to 1 KB of what is left of the window
        LD      DE,1024
        CALL    xu_min
        LD      B,H
        LD      C,L
        LD      HL,(zm_buflen)
        OR      A
        SBC     HL,BC
        LD      (zm_buflen),HL
        LD      A,ZCRCG             ; more of the window: ZCRCG
        JR      NZ,.end
        LD      HL,(zm_len)         ; the window's last: ZCRCW, or ZCRCE when the file ends in it
        LD      DE,(zm_room)
        OR      A
        SBC     HL,DE
        LD      A,ZCRCW
        JR      NC,.end
        LD      A,ZCRCE
.end:   LD      (zm_otype),A
        LD      HL,(zm_dst)
        PUSH    BC
        CALL    zu_subpkt           ; HL = the data, BC = its length, zm_otype = the frame end
        POP     BC
        LD      HL,(zm_dst)
        ADD     HL,BC
        LD      (zm_dst),HL
        LD      HL,(zm_pos)
        ADD     HL,BC
        LD      (zm_pos),HL
        JR      NC,.nc
        LD      HL,(zm_pos+2)
        INC     HL
        LD      (zm_pos+2),HL
.nc:    CALL    user_stop           ; CTRL+STOP: looked at after every subpacket
        JP      C,zu_cancel
        LD      A,(zm_otype)
        CP      ZCRCG
        JR      Z,.sub
        CP      ZCRCE
        JR      Z,.eof
.ack:   CALL    zrecv_header        ; ZCRCW: the receiver's ZACK, then the next window
        JR      C,.again
        CP      ZACK
        JP      Z,.window
        CP      ZRPOS
        JP      Z,.repos
        JR      .ack
.again: LD      A,(uabort)          ; nothing: the window again from its start
        OR      A
        JP      NZ,zu_cancel
        LD      HL,zm_tries
        DEC     (HL)
        JP      Z,zu_cancel
        LD      HL,(zm_out)
        LD      (zm_hdr+1),HL
        LD      HL,(zm_out+2)
        LD      (zm_hdr+3),HL
        JP      .repos
.eof:   LD      HL,(zm_pos)         ; ZEOF at the file's end
        LD      (zm_out),HL
        LD      HL,(zm_pos+2)
        LD      (zm_out+2),HL
        LD      A,ZEOF
        CALL    zu_binhdr
.eans:  CALL    zrecv_header
        JR      C,.eagain
        CP      ZRINIT
        JR      Z,.fin
        CP      ZRPOS
        JP      Z,.repos
        JR      .eans
.eagain:
        LD      A,(uabort)
        OR      A
        JP      NZ,zu_cancel
        LD      HL,zm_tries
        DEC     (HL)
        JP      Z,zu_cancel
        JR      .eof
.fin:   CALL    zu_zero             ; ZFIN, the receiver's ZFIN, then "OO"
        LD      A,ZFIN
        CALL    zsend_hex
        CALL    zrecv_header
        LD      A,'O'
        CALL    io_put
        LD      A,'O'
        CALL    io_put
        CALL    zm_close
        LD      A,M_GOT             ; "[NAME.EXT n bytes sent]"
        CALL    ui_msg
        CALL    zm_print_name
        LD      A,' '
        CALL    term_put_raw
        CALL    zm_print_pos
        LD      A,M_SENT
        JP      ui_msg

; zu_cancel: CTRL+STOP or too many tries: eight CANs and eight backspaces, the line purged, the
; file closed, the transfer said to have stopped.
zu_cancel:
        CALL    zm_cancel8
.held:  CALL    BREAKX
        JR      C,.held
        CALL    zm_close
        LD      A,M_FAIL
        JP      ui_msg

; zu_zero: zm_out = 0.
zu_zero:
        LD      HL,0
        LD      (zm_out),HL
        LD      (zm_out+2),HL
        RET

; zu_binhdr: a binary header with CRC-16: ZPAD, ZDLE, "A", the type (A), zm_out, the CRC (high
; byte first), all after "A" escaped.
zu_binhdr:
        PUSH    AF
        LD      A,ZPAD
        CALL    io_put
        LD      A,ZDLE
        CALL    io_put
        LD      A,ZBIN_CRC
        CALL    io_put
        POP     AF
        LD      HL,0
        CALL    zu_crcbyte
        LD      DE,zm_out
        LD      B,4
.b:     LD      A,(DE)
        INC     DE
        CALL    zu_crcbyte
        DJNZ    .b
        JR      zu_crcout

; zu_subpkt: a data subpacket: BC bytes from HL escaped, ZDLE and the frame end (zm_otype), the
; CRC-16 over both (high byte first, escaped).
zu_subpkt:
        EX      DE,HL               ; DE = the data
        LD      HL,0                ; the CRC
.d:     LD      A,B
        OR      C
        JR      Z,.e
        LD      A,(DE)
        INC     DE
        PUSH    BC
        CALL    zu_crcbyte
        POP     BC
        DEC     BC
        JR      .d
.e:     LD      A,ZDLE
        CALL    io_put
        LD      A,(zm_otype)
        CALL    io_put
        CALL    crc16
zu_crcout:
        LD      A,H
        PUSH    HL
        CALL    zu_byte
        POP     HL
        LD      A,L
        JP      zu_byte

; zu_crcbyte: A into the CRC (HL) and out escaped. Keeps DE; B kept.
zu_crcbyte:
        PUSH    AF
        CALL    crc16
        POP     AF
        PUSH    HL
        CALL    zu_byte
        POP     HL
        RET

; zu_byte: A out, ZDLE-escaped where it must be: ZDLE, DLE, XON, XOFF and their bit-7 forms, and
; every control character when the receiver asked (xm_chk = ESCCTL). Keeps BC, DE.
zu_byte:
        LD      L,A
        AND     7Fh
        CP      ZDLE
        JR      Z,.esc
        CP      10h
        JR      Z,.esc
        CP      11h
        JR      Z,.esc
        CP      13h
        JR      Z,.esc
        CP      20h
        JR      NC,.plain
        LD      A,(xm_chk)
        OR      A
        JR      NZ,.esc
.plain: LD      A,L
        JP      io_put
.esc:   LD      A,ZDLE
        CALL    io_put
        LD      A,L
        XOR     40h
        JP      io_put

; zu_finfo: the file information subpacket (ZCRCW): the 8.3 name from the FCB as "NAME.EXT", 0,
; the length (zm_fcb+10h, 32 bits) in decimal, 0; built in zm_info.
zu_finfo:
        LD      DE,zm_info
        LD      HL,zm_fcb+1
        LD      B,8
.n:     LD      A,(HL)
        INC     HL
        CP      ' '
        JR      Z,.nx
        LD      (DE),A
        INC     DE
.nx:    DJNZ    .n
        LD      A,(HL)              ; an extension: the dot first
        CP      ' '
        JR      Z,.noext
        LD      A,'.'
        LD      (DE),A
        INC     DE
        LD      B,3
.x:     LD      A,(HL)
        INC     HL
        CP      ' '
        JR      Z,.xx
        LD      (DE),A
        INC     DE
.xx:    DJNZ    .x
.noext: XOR     A
        LD      (DE),A
        INC     DE
        PUSH    DE                  ; the length's digits, last first, then turned round
        LD      HL,(zm_fcb+10h)
        LD      (zm_t0),HL          ; (the 32-bit length, divided by 10 in place)
        LD      HL,(zm_fcb+12h)
        LD      (zm_t1),HL
        LD      C,0                 ; the digits
.dig:   CALL    zm_div10            ; A = the remainder
        ADD     A,'0'
        LD      (DE),A
        INC     DE
        INC     C
        LD      HL,(zm_t0)
        LD      A,H
        OR      L
        LD      HL,(zm_t1)
        OR      H
        OR      L
        JR      NZ,.dig
        XOR     A
        LD      (DE),A
        INC     DE
        PUSH    DE
        POP     IX                  ; IX = past the end
        POP     HL                  ; HL = the first digit
        PUSH    IX
        DEC     DE
        DEC     DE                  ; DE = the last digit
.rev:   LD      A,C
        CP      2
        JR      C,.done
        LD      A,(DE)
        LD      B,(HL)
        LD      (HL),A
        LD      A,B
        LD      (DE),A
        INC     HL
        DEC     DE
        DEC     C
        DEC     C
        JR      .rev
.done:  POP     HL                  ; the subpacket: zm_info to past the length's 0
        LD      DE,zm_info
        OR      A
        SBC     HL,DE
        LD      B,H
        LD      C,L
        LD      A,ZCRCW
        LD      (zm_otype),A
        LD      HL,zm_info
        JP      zu_subpkt
