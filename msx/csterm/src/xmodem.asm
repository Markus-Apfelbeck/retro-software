; XMODEM receive, CRC mode, with 1 KB blocks (XMODEM-1K) taken as they come
; (Chuck Forsberg, "XMODEM/YMODEM Protocol Reference", 1988):
; - the receiver asks with "C" (CRC-16) every 3 seconds; after three without an answer it asks
;   with NAK (the arithmetic checksum) up to seven times more, and checks blocks that way;
; - a block: SOH (128 bytes) or STX (1024), the block number, its complement, the data, the CRC
;   high byte first; ACK when good, NAK when not, ACK again for a repeated block (its ACK was lost);
; - EOT ends the file (ACKed), CAN CAN cancels; 10 errors in a row and the receiver cancels.
; The data collects in ZMODEM's window (ZBUF); a full window is written before its last block is
; ACKed, so the sender waits while the disk is busy. The file keeps the sender's 1Ah padding of
; the last block (XMODEM sends no length).

SOH         EQU 01h
STX         EQU 02h
EOT         EQU 04h
ACK         EQU 06h
NAK         EQU 15h
CAN         EQU 18h

; xm_menu: SELECT was pressed: asks for a file name, then receives it by XMODEM.
xm_menu:
        XOR     A
        LD      (uabort),A
        LD      A,M_XASK
        CALL    ui_msg
        CALL    xm_readname
        RET     C                   ; ESC: nothing
        LD      A,(BDOS_ENTRY)
        CP      0C3h
        LD      A,1
        JR      Z,.disk
        XOR     A
.disk:  LD      (zm_disk),A
        CALL    zm_make
        JP      C,xm_fail
        LD      A,1
        LD      (zm_open),A
        JP      xm_receive

; xm_readname: a file name typed into zm_info (up to 12 characters; ESC gives up with carry).
; An empty name is XMODEM.BIN (xm_readname_d: the name at HL).
xm_readname:
        LD      HL,xm_default
xm_readname_d:
        PUSH    HL
        LD      HL,zm_info
        LD      B,12
        CALL    read_line
        POP     HL
        RET     C
        LD      A,B
        OR      A
        JR      NZ,.named
        LD      DE,zm_info
.def:   LD      A,(HL)
        LD      (DE),A
        INC     HL
        INC     DE
        OR      A
        JR      NZ,.def
.named: LD      HL,xm_crlf
        CALL    zm_print
        OR      A
        RET

; xm_receive: the transfer into the file made by xm_menu.
xm_receive:
        CALL    line_xfer_note      ; at 57600: 38400 is faster for files
        LD      A,1
        LD      (xm_blk),A
        XOR     A
        LD      (xm_errs),A
        LD      (xm_started),A
        LD      HL,0
        LD      (zm_pos),HL
        LD      (zm_pos+2),HL
        LD      (zm_buflen),HL
        LD      (zm_fcrc),HL
        LD      (xm_sum),A
        LD      A,10
        LD      (xm_tries),A
.ask:   LD      A,(xm_tries)
        CP      8                   ; three "C"s unanswered: the checksum
        JR      NC,.askc
        LD      A,1
        LD      (xm_sum),A
        LD      A,NAK
        JR      .asks
.askc:  LD      A,'C'
.asks:  CALL    io_put
.next:  CALL    xm_wait_start
        JR      NC,.got
        LD      A,(uabort)
        OR      A
        JP      NZ,xm_fail
        ; nothing came: ask again (before the first block) or NAK
        LD      A,(xm_started)
        OR      A
        JP      NZ,.nak
        LD      HL,xm_tries
        DEC     (HL)
        JR      NZ,.ask
        JP      xm_fail
.got:   CP      EOT
        JP      Z,.eot
        CP      CAN
        JP      Z,xm_fail
        ; SOH or STX: the block's size
        LD      HL,128
        CP      SOH
        JR      Z,.size
        LD      HL,1024
.size:  LD      (zm_room),HL
        LD      A,1
        LD      (xm_started),A
        CALL    zgetb               ; the block number and its complement
        JP      C,.nak
        LD      (xm_num),A
        CALL    zgetb
        JP      C,.nak
        LD      B,A
        LD      A,(xm_num)
        CPL
        CP      B
        JP      NZ,.nak
        ; the data straight into the window, CRC as it comes
        LD      HL,ZBUF
        LD      DE,(zm_buflen)
        ADD     HL,DE
        LD      (zm_dst),HL
        LD      HL,0
        LD      (zm_crc),HL
        XOR     A
        LD      (xm_chk),A
        LD      BC,(zm_room)
.data:  PUSH    BC
        CALL    zgetb
        POP     BC
        JP      C,.nak
        LD      HL,(zm_dst)
        LD      (HL),A
        INC     HL
        LD      (zm_dst),HL
        LD      HL,xm_chk           ; the checksum: the bytes' sum
        PUSH    AF
        ADD     A,(HL)
        LD      (HL),A
        POP     AF
        PUSH    BC
        LD      HL,(zm_crc)
        CALL    crc16
        LD      (zm_crc),HL
        POP     BC
        DEC     BC
        LD      A,B
        OR      C
        JR      NZ,.data
        LD      A,(xm_sum)
        OR      A
        JR      Z,.crcm
        CALL    zgetb               ; checksum mode: one byte, the sum
        JR      C,.nak
        LD      HL,xm_chk
        CP      (HL)
        JR      NZ,.nak
        JR      .good
.crcm:  LD      B,2
.crc:   PUSH    BC
        CALL    zgetb
        POP     BC
        JR      C,.nak
        PUSH    BC
        LD      HL,(zm_crc)
        CALL    crc16
        LD      (zm_crc),HL
        POP     BC
        DJNZ    .crc
        LD      A,H
        OR      L
        JR      NZ,.nak
.good:  ; a good block: the expected one, or the one before again (its ACK was lost)
        LD      A,(xm_blk)
        LD      B,A
        LD      A,(xm_num)
        CP      B
        JR      Z,.take
        INC     A
        CP      B
        JR      Z,.ack              ; a repeat: ACK, keep nothing
        JR      .nak
.take:  LD      HL,(zm_buflen)
        LD      DE,(zm_room)
        ADD     HL,DE
        LD      (zm_buflen),HL
        LD      HL,(zm_pos)
        ADD     HL,DE
        LD      (zm_pos),HL
        LD      HL,xm_blk
        INC     (HL)
        XOR     A
        LD      (xm_errs),A
        ; no more room than one 1 KB block? the window goes out now, while the sender waits: at
        ; 3072 bytes for 128- and 1024-byte blocks alike, a whole number of sectors
        LD      HL,(zm_buflen)
        LD      DE,ZBUFSZ-1024
        OR      A
        SBC     HL,DE
        JR      C,.ack
        CALL    zm_flush
        JP      C,xm_fail
.ack:   LD      A,ACK
        CALL    io_put
        JP      .next
.nak:   LD      A,(uabort)          ; CTRL+STOP: cancelled
        OR      A
        JP      NZ,xm_fail
        CALL    xm_purge
        LD      HL,xm_errs
        INC     (HL)
        LD      A,(HL)
        CP      10
        JP      NC,xm_fail
        LD      A,(xm_started)
        OR      A
        LD      A,NAK
        JR      NZ,.send
        LD      A,(xm_sum)          ; before the first block: ask again the way we asked
        OR      A
        LD      A,NAK
        JR      NZ,.send
        LD      A,'C'
.send:  CALL    io_put
        JP      .next
.eot:   CALL    zm_flush
        JP      C,xm_fail
        LD      A,ACK
        CALL    io_put
        CALL    zm_close
        CALL    zm_report
        LD      A,1
        LD      (zm_done),A
        RET

; xm_wait_start: A = the next block's first byte (SOH, STX, EOT, CAN); other bytes are skipped;
; carry when 3 seconds pass without one (before the first block) or 10 (after).
xm_wait_start:
        LD      HL,(JIFFY)
        LD      (zm_t1),HL
.w:     CALL    user_stop
        RET     C
        CALL    io_get
        JR      C,.none
        CP      SOH
        RET     Z
        CP      STX
        RET     Z
        CP      EOT
        RET     Z
        CP      CAN
        RET     Z
        JR      .w
.none:  LD      HL,(JIFFY)
        LD      DE,(zm_t1)
        OR      A
        SBC     HL,DE
        LD      DE,180              ; 3 s
        LD      A,(xm_started)
        OR      A
        JR      Z,.short
        LD      DE,600              ; 10 s
.short: OR      A
        SBC     HL,DE
        JR      C,.w
        SCF
        RET

; xm_purge: the line is read until it has been quiet for a second (after a bad block).
xm_purge:
        LD      HL,(JIFFY)
        LD      (zm_t1),HL
.p:     CALL    io_get
        JR      NC,xm_purge
        LD      HL,(JIFFY)
        LD      DE,(zm_t1)
        OR      A
        SBC     HL,DE
        LD      DE,60
        OR      A
        SBC     HL,DE
        JR      C,.p
        RET

; ---- XMODEM send (G10: SHIFT+F4, the period terminal's upload key)
; xm_upload: a file name asked for, the file opened on drive A:, then sent by XMODEM, or by
; ZMODEM when the receiver's first sign is a ZRINIT header (zup.asm); 10 s of silence and "rz" CR
; and ZRQINIT go out once (they start an rz waiting at a shell). ZMODEM send is in the MegaROM
; form only (project decision, 7 Dec 2026): the 32 KB form sends no "rz", and answers a ZRINIT
; with the ZMODEM abort (eight CANs, eight backspaces) and M_ZMEGA ("ZMODEM send: MegaROM only");
; the file is closed, and SHIFT+F4 to an XMODEM receiver sends it. XMODEM: 128-byte
; blocks (SOH), with CRC-16 when the receiver starts with "C", the arithmetic checksum when it
; starts with NAK (60 s for either); each block waits 10 s for ACK; NAK or silence sends it again
; (10 tries); CAN ends it; the last block is padded with 1Ah (XMODEM sends no length); EOT ends the
; file, sent again until ACKed (10 tries). The file is read 2 KB at a time into ZBUF.
xm_upload:
        XOR     A
        LD      (uabort),A
        LD      A,M_UPLOAD
        CALL    ui_msg
        CALL    xm_readname
        RET     C                   ; ESC: nothing
        LD      A,(BDOS_ENTRY)      ; a disk system?
        CP      0C3h
        JR      NZ,.nofile
        LD      A,1
        LD      (zm_disk),A
        CALL    zm_openf
        JR      NC,.open
.nofile:
        LD      A,M_NOFILE
        JP      ui_msg
.open:  LD      A,1
        LD      (zm_open),A
        CALL    line_xfer_note      ; at 57600: 38400 is faster for files
        LD      HL,0
        LD      (zm_pos),HL         ; the bytes sent
        LD      (zm_pos+2),HL
        LD      (zm_buflen),HL      ; the bytes in ZBUF
        LD      (zm_dst),HL         ; the next block's place in ZBUF
        LD      A,1
        LD      (xm_blk),A
        LD      HL,(JIFFY)          ; the receiver's start
        LD      (zm_t0),HL
        XOR     A
        LD      (zm_tries),A        ; "rz" and ZRQINIT not sent yet
.start: CALL    user_stop
        JP      C,xm_fail
        CALL    io_get
        JR      C,.quiet
        LD      B,0
        CP      'C'
        JR      Z,.mode
        INC     B
        CP      NAK
        JR      Z,.mode
        CP      CAN
        JP      Z,xm_fail
        CP      ZPAD                ; a ZMODEM receiver's ZRINIT: ZMODEM (zup.asm)
        JR      NZ,.start
        LD      HL,(JIFFY)
        LD      (zm_t0),HL
        CALL    zrecv_header
        JR      C,.start
        CP      ZRINIT
        IF      MEGA
        JP      Z,zu_send
        ELSE
        JR      Z,.zmega
        ENDIF
        JR      .start
.quiet: LD      HL,(JIFFY)
        LD      DE,(zm_t0)
        OR      A
        SBC     HL,DE
        IF      MEGA
        LD      A,(zm_tries)        ; 10 s of silence: "rz" and ZRQINIT, for an rz at a shell
        OR      A
        JR      NZ,.long
        PUSH    HL
        LD      DE,600
        OR      A
        SBC     HL,DE
        POP     HL
        JR      C,.start
        LD      A,1
        LD      (zm_tries),A
        LD      A,'r'
        CALL    io_put
        LD      A,'z'
        CALL    io_put
        LD      A,0Dh
        CALL    io_put
        CALL    zu_zero
        XOR     A                   ; ZRQINIT
        CALL    zsend_hex
        JR      .start
        ENDIF
.long:  LD      DE,3600             ; 60 s
        OR      A
        SBC     HL,DE
        JR      C,.start
        JP      xm_fail
        IF      !MEGA
.zmega: CALL    zm_cancel8          ; a ZMODEM receiver: stopped, and an XMODEM one asked for
        CALL    zm_close
        LD      A,M_ZMEGA
        JP      ui_msg
        ENDIF
.mode:  LD      A,B
        LD      (xm_sum),A
.block: CALL    xu_fill             ; ZBUF holds the next block (carry: the file is all sent)
        JR      C,.eot
        JP      NZ,xm_fail          ; a disk error
        LD      A,10
        LD      (xm_tries),A
.send:  CALL    xu_block
.wait:  CALL    xu_answer
        JR      C,.again
        CP      ACK
        JR      Z,.acked
        CP      CAN
        JP      Z,xm_fail
        CP      NAK
        JR      NZ,.wait            ; anything else: not an answer
.again: LD      A,(uabort)
        OR      A
        JP      NZ,xm_fail
        LD      HL,xm_tries
        DEC     (HL)
        JP      Z,xm_fail
        JR      .send
.acked: LD      HL,(zm_buflen)      ; the block's own bytes (the rest was padding)
        LD      DE,(zm_dst)
        OR      A
        SBC     HL,DE
        LD      DE,128
        CALL    xu_min
        LD      DE,(zm_pos)
        ADD     HL,DE
        LD      (zm_pos),HL
        JR      NC,.nc
        LD      HL,(zm_pos+2)
        INC     HL
        LD      (zm_pos+2),HL
.nc:    LD      HL,(zm_dst)
        LD      DE,128
        ADD     HL,DE
        LD      (zm_dst),HL
        LD      HL,xm_blk
        INC     (HL)
        JR      .block
.eot:   LD      A,10
        LD      (xm_tries),A
.e1:    LD      A,EOT
        CALL    io_put
        CALL    xu_answer
        JR      C,.e2
        CP      ACK
        JR      Z,.done
.e2:    LD      A,(uabort)
        OR      A
        JP      NZ,xm_fail
        LD      HL,xm_tries
        DEC     (HL)
        JR      NZ,.e1
        JP      xm_fail
.done:  CALL    zm_close
        LD      A,M_GOT             ; "[NAME.EXT n bytes sent]"
        CALL    ui_msg
        CALL    zm_print_name
        LD      A,' '
        CALL    term_put_raw
        CALL    zm_print_pos
        LD      A,M_SENT
        JP      ui_msg

; xu_fill: ZBUF+zm_dst holds 128 bytes to send: the next 2 KB of the file read when the last are
; sent, a short end padded with 1Ah. Carry: nothing left; NZ (no carry): a disk error.
xu_fill:
        LD      HL,(zm_buflen)
        LD      DE,(zm_dst)
        OR      A
        SBC     HL,DE
        JR      Z,.read
        JR      C,.read
        JR      .pad
.read:  LD      DE,ZBUF
        LD      C,F_SETDMA
        CALL    BDOS
        LD      HL,ZBUFSZ
        LD      DE,zm_fcb
        LD      C,F_RBREAD          ; HL = the bytes read (records of 1 byte); A = 1 at the end
        CALL    BDOS
        LD      (zm_buflen),HL
        LD      DE,0
        LD      (zm_dst),DE
        LD      A,H
        OR      L
        SCF
        RET     Z                   ; nothing more
.pad:   LD      HL,(zm_dst)         ; 1Ah after the file's end, to the block's end, when the
        LD      DE,128              ; file ends inside the block
        ADD     HL,DE               ; HL = the block's end
        LD      DE,(zm_buflen)      ; DE = the file's end in ZBUF
        PUSH    HL
        OR      A
        SBC     HL,DE
        POP     HL
        JR      C,.ok               ; the block is all file
        JR      Z,.ok
.p:     LD      A,E
        CP      L
        JR      NZ,.p1
        LD      A,D
        CP      H
        JR      Z,.ok
.p1:    PUSH    HL
        LD      HL,ZBUF
        ADD     HL,DE
        LD      (HL),1Ah
        POP     HL
        INC     DE
        JR      .p
.ok:    XOR     A                   ; Z, no carry
        RET

; xu_min: HL = the smaller of HL and DE (unsigned).
xu_min:
        PUSH    HL
        OR      A
        SBC     HL,DE
        POP     HL
        RET     C
        EX      DE,HL
        RET

; xu_block: SOH, the block number and its complement, 128 bytes from ZBUF+zm_dst, then the
; CRC-16 (high byte first) or the checksum.
xu_block:
        LD      A,SOH
        CALL    io_put
        LD      A,(xm_blk)
        CALL    io_put
        CPL
        CALL    io_put
        LD      HL,(zm_dst)
        LD      DE,ZBUF
        ADD     HL,DE
        EX      DE,HL               ; DE = the block
        LD      HL,0                ; the CRC
        LD      C,0                 ; the checksum
        LD      B,128
.b:     LD      A,(DE)
        INC     DE
        CALL    io_put
        PUSH    AF
        ADD     A,C
        LD      C,A
        POP     AF
        CALL    crc16
        DJNZ    .b
        LD      A,(xm_sum)
        OR      A
        LD      A,C
        JP      NZ,io_put
        LD      A,H
        CALL    io_put
        LD      A,L
        JP      io_put

; xu_answer: A = ACK, NAK or CAN from the receiver; carry after 10 s without one, or CTRL+STOP.
xu_answer:
        LD      HL,(JIFFY)
        LD      (zm_t1),HL
.w:     CALL    user_stop
        RET     C
        CALL    io_get
        JR      C,.none
        CP      ACK
        RET     Z
        CP      NAK
        RET     Z
        CP      CAN
        RET     Z
        JR      .w
.none:  LD      HL,(JIFFY)
        LD      DE,(zm_t1)
        OR      A
        SBC     HL,DE
        LD      DE,600              ; 10 s
        OR      A
        SBC     HL,DE
        JR      C,.w
        SCF
        RET

xm_fail:
        LD      A,CAN
        CALL    io_put
        LD      A,CAN
        CALL    io_put
        CALL    zm_close
        LD      A,M_FAIL
        JP      ui_msg

xm_bs:          DB      8," ",8,0
xm_crlf:        DB      "\r\n",0
xm_default:     DB      "XMODEM.BIN",0
cap_default:    DB      "CAPTURE.TXT",0
