; Disk capture (G9): CTRL+F3 asks for a file name, makes the file on drive A:, and
; from then on every byte received goes to it as it came (escape sequences included, as the period
; terminals' printer echo took them), until CTRL+F3 again, or a transfer starts (it needs ZBUF and
; the FCB), or the disk refuses. The key line shows D while it is on.
; - The bytes collect in the part of ZBUF that MSX-JE's work area and window leave (ZBUF +
;   je_size up to JE_WIN; about 1.4 KB on the FS-A1GT) and go to the file in one BDOS call
;   (random block write, records of 1 byte) when it is full, and at the end.
; - The disk keeps interrupts off for up to 188 ms at a stretch while it writes (§3.9, G28): on a
;   card that passed the line check rx_isr takes the line for the capture (line_fast 3), so every
;   disk call turns RTS off first (rs232.asm line_hold) and the far end waits; another card's
;   routine has no RTS of its own to give, and characters can be lost while the disk writes.
; Uses zm_fcb, zm_info, zm_open, zm_disk, zm_pos (the bytes so far) and zm_buflen (in the buffer).

; cap_toggle: CTRL+F3.
cap_toggle:
        LD      A,(cap_on)
        OR      A
        JP      NZ,cap_stop
        XOR     A
        LD      (uabort),A
        LD      A,M_CAPASK
        CALL    ui_msg
        LD      HL,cap_default      ; an empty name: CAPTURE.TXT
        CALL    xm_readname_d
        RET     C
        LD      A,(BDOS_ENTRY)      ; a disk system?
        CP      0C3h
        JR      NZ,.fail
        LD      A,1
        LD      (zm_disk),A
        CALL    je_off              ; MSX-JE off: its work area's end is fixed while it is off
        CALL    zm_make
        JR      NC,.made
.fail:  LD      A,M_CAPFAIL
        JP      ui_msg
.made:  LD      A,1
        LD      (zm_open),A
        LD      (cap_on),A
        LD      HL,0
        LD      (zm_pos),HL
        LD      (zm_pos+2),HL
        LD      (zm_buflen),HL
        CALL    line_cap_on         ; rx_isr for it, on a checked card (rs232.asm)
        JP      status_draw

; cap_buf: HL = the buffer's start, DE = its size.
cap_buf:
        LD      HL,(je_size)
        LD      DE,ZBUF
        ADD     HL,DE
        PUSH    HL
        EX      DE,HL
        LD      HL,JE_WIN
        OR      A
        SBC     HL,DE
        EX      DE,HL
        POP     HL
        RET

; cap_put: A = a received byte into the capture (cap_on). Keeps AF.
cap_put:
        PUSH    AF
        PUSH    BC
        PUSH    DE
        PUSH    HL
        LD      C,A
        CALL    cap_buf
        PUSH    DE                  ; the size
        LD      DE,(zm_buflen)
        ADD     HL,DE
        LD      (HL),C
        INC     DE
        LD      (zm_buflen),DE
        LD      HL,(zm_pos)         ; the bytes so far
        INC     HL
        LD      (zm_pos),HL
        LD      A,H
        OR      L
        JR      NZ,.nc
        LD      HL,(zm_pos+2)
        INC     HL
        LD      (zm_pos+2),HL
.nc:    POP     HL                  ; full: to the file
        OR      A
        SBC     HL,DE
        CALL    Z,cap_flush
        POP     HL
        POP     DE
        POP     BC
        POP     AF
        RET

; cap_flush: the buffer to the file; a disk that refuses ends the capture.
cap_flush:
        LD      HL,(zm_buflen)
        LD      A,H
        OR      L
        RET     Z
        CALL    cap_buf
        EX      DE,HL
        LD      C,F_SETDMA
        CALL    BDOS
        LD      HL,(zm_buflen)
        LD      DE,zm_fcb
        LD      C,F_RBWRITE
        CALL    BDOS
        LD      (zm_rc+1),A
        LD      HL,0
        LD      (zm_buflen),HL
        OR      A
        RET     Z
        XOR     A                   ; the disk refused: the capture ends
        LD      (cap_on),A
        CALL    zm_close
        CALL    line_cap_off
        CALL    status_draw
        LD      A,M_CAPFAIL
        JP      ui_msg

; cap_stop: CTRL+F3 again, or a transfer starting: what is left to the file, the file closed,
; "[NAME.EXT n bytes captured]".
cap_stop:
        LD      A,(cap_on)
        OR      A
        RET     Z
        CALL    cap_flush
        LD      A,(cap_on)          ; (a refusing disk has ended it already)
        OR      A
        RET     Z
        XOR     A
        LD      (cap_on),A
        CALL    zm_close
        CALL    line_cap_off
        CALL    status_draw
        LD      A,M_GOT
        CALL    ui_msg
        CALL    zm_print_name
        LD      A,' '
        CALL    term_put_raw
        CALL    zm_print_pos
        LD      A,M_CAPPED
        JP      ui_msg
