; je.asm: Japanese input through MSX-JE, the standard front end (the FS-A1GT has it in ROM),
; by its virtual-terminal interface (MSX-Datapack Vol. 2, part 7 ch. 5, pp. 473-497).
;
; CTRL+SPACE turns it on and off (the MSX MODEM terminal's key, pp. 166-167). While it is on,
; MSX-JE takes the character keys and F1-F5 (as 01h,31h-35h, p. 482); the terminal keeps the
; control codes, SHIFT+F1-F5 (FFh strings) and CTRL+SPACE. What MSX-JE shows comes as an STB
; (p. 485), drawn in a 28-column window on the key line; what it commits (GetResult, Shift-JIS)
; goes to the line as if typed.
;
; RAM: MSX-JE's work area, the window's cells and the saved F1-F5 strings share the transfers'
; 2 KB window (ZBUF). A transfer first turns MSX-JE off (xfer_take), and je_call refuses to call
; MSX-JE while a transfer holds the window (je_xfer): the two never overlap.

JE_FKEYS    EQU ZBUF+ZBUFSZ-80      ; F1-F5's strings while MSX-JE has them (p. 483)
JE_WINW     EQU 28                  ; the default window: 14 full-width characters (p. 496)
JE_WIN      EQU JE_FKEYS-2*JE_WINW  ; the window's bytes, then their reverse marks
JE_REV      EQU JE_WIN+JE_WINW
JE_ROOM     EQU JE_WIN-ZBUF         ; the most the work area can have
JE_WINX     EQU ST_LABELS+1         ; the window's first column on the key line (its [ in the labels' first)
        ASSERT  JE_ROOM >= 512, "MSX-JE's work area does not fit in the transfers' window"

; je_init: finds MSX-JE (EXTBIO D=16, E=0, p. 476) and asks the size of its work area (Inquiry).
; je_ok = 1 when it has the virtual-terminal interface and its work area fits.
je_init:
        XOR     A
        LD      (je_ok),A
        LD      (je_on),A
        LD      (je_conv),A
        LD      (je_xfer),A
        LD      (je_req),A
        LD      A,(HOKVLD)
        RRA
        RET     NC
        CALL    getslot3
        LD      B,A
        LD      HL,ZBUF             ; the RETURN information (4 bytes a module)
        LD      DE,16*256+0
        PUSH    HL
        CALL    EXTBIO
        POP     DE
        OR      A
        SBC     HL,DE
        RET     Z                   ; no module answered
        LD      A,(ZBUF)            ; the capability vector: bit 0 MSX-JE, bit 1 the virtual
        AND     3                   ; terminal (0 = present, p. 479)
        RET     NZ
        LD      A,0F7h              ; the call: RST 30h, slot, entry, RET (in page 3)
        LD      (je_tramp),A
        LD      A,(ZBUF+1)
        LD      (je_tramp+1),A
        LD      HL,(ZBUF+2)
        LD      (je_tramp+2),HL
        LD      A,0C9h
        LD      (je_tramp+4),A
        LD      A,1                 ; Inquiry: HL = MAX, DE = MIN (p. 489)
        CALL    je_call
        RET     C
        PUSH    DE
        LD      DE,JE_ROOM+1
        OR      A
        SBC     HL,DE
        ADD     HL,DE
        POP     DE
        JR      C,.size             ; MAX fits: MAX
        LD      HL,JE_ROOM          ; else MIN must fit: all there is
        EX      DE,HL
        OR      A
        SBC     HL,DE
        RET     NC                  ; MIN > JE_ROOM: no MSX-JE (HL = MIN - room - 1 >= 0)
        EX      DE,HL
.size:  LD      (je_size),HL
        LD      A,1
        LD      (je_ok),A
        RET

; je_call: A = an MSX-JE function, BC and DE its parameters; HL = the work area is given.
; Carry (and nothing called) while a transfer holds the window. Only SP is kept (p. 480).
je_call:
        LD      L,A
        LD      A,(je_xfer)
        OR      A
        SCF
        RET     NZ
        LD      A,L
        LD      HL,ZBUF
        CALL    je_tramp
        PUSH    AF
        PUSH    HL
        LD      A,(cpumode)         ; the turbo R's CPU, as the program set it
        CP      0FFh
        JR      Z,.cpu
        OR      80h
        PUSH    BC
        PUSH    DE
        CALL    CHGCPU
        POP     DE
        POP     BC
.cpu:   POP     HL
        POP     AF
        OR      A
        RET

; je_toggle: CTRL+SPACE: MSX-JE on (Invoke, Clear; F1-F5 saved first) or off.
je_toggle:
        LD      A,(je_on)
        OR      A
        JR      NZ,je_off
        LD      A,(je_ok)
        OR      A
        LD      A,M_NOJE
        JP      Z,ui_msg
        LD      A,(charset)         ; its text is Shift-JIS
        OR      A
        LD      A,M_JECS
        JP      NZ,ui_msg
        LD      HL,FNKSTR
        LD      DE,JE_FKEYS
        LD      BC,80
        LDIR
        LD      DE,(je_size)
        LD      A,2                 ; Invoke
        CALL    je_call
        RET     C
        LD      A,4                 ; Clear (sets F1-F5 for MSX-JE)
        CALL    je_call
        LD      A,1
        LD      (je_on),A
        XOR     A
        LD      (je_conv),A
        CALL    je_wclear
        JP      status_draw

; je_off: MSX-JE off (Release; F1-F5 back as they were); nothing when it is off.
je_off:
        LD      A,(je_on)
        OR      A
        RET     Z
        LD      A,3                 ; Release
        CALL    je_call
        XOR     A
        LD      (je_on),A
        LD      (je_conv),A
        LD      HL,JE_FKEYS
        LD      DE,FNKSTR
        LD      BC,80
        LDIR
        JP      status_draw

; xfer_take: a transfer is about to use ZBUF: MSX-JE off first. xfer_free: it is done.
xfer_take:
        CALL    cap_stop            ; a disk capture ends first (the transfer needs ZBUF and the FCB)
        CALL    je_off
        LD      A,1
        LD      (je_xfer),A
        JP      line_xfer_on        ; at 9600 and 19200 rx_isr takes the line for it (rs232.asm)
xfer_free:
        XOR     A
        LD      (je_xfer),A
        JP      line_xfer_off

; je_key: a key waits and MSX-JE is on. NC: MSX-JE took it; carry: the terminal's.
je_key:
        LD      HL,(GETPNT)
        LD      C,(HL)
        LD      A,(je_conv)
        OR      A
        JR      NZ,.disp            ; converting: MSX-JE's (it leaves FFh and CTRL+C, p. 483)
        LD      A,C
        CP      1                   ; F1-F5 (01h,31h-35h) and the 01h graphics
        JR      Z,.disp
        CP      20h                 ; control codes: the terminal's
        RET     C
        CP      7Fh
        SCF
        RET     Z
        CP      0FFh                ; SHIFT+F1-F5
        SCF
        RET     Z
        CP      20h                 ; CTRL+SPACE: the terminal's (MSX-JE off)
        JR      NZ,.disp
        LD      A,6
        CALL    SNSMAT
        AND     2
        SCF
        RET     Z
.disp:  LD      HL,(GETPNT)
        PUSH    HL
        CALL    je_dispatch
        POP     DE
        LD      A,(je_conv)
        OR      A
        RET     NZ                  ; (NC)
        CALL    CHSNS               ; not converting, and the same key still waits: ignored by
        RET     Z                   ; MSX-JE, so the terminal's
        LD      HL,(GETPNT)
        OR      A
        SBC     HL,DE
        RET     NZ
        SCF
        RET

; je_dispatch: Dispatch (p. 493): the STB drawn, the result sent, the end noted; after a
; partial commit at once again (p. 494).
je_dispatch:
        LD      A,6
        CALL    je_call
        RET     C
        LD      (je_st),A
        BIT     0,A
        CALL    NZ,je_stb
        LD      A,(je_st)
        BIT     1,A
        JR      Z,.nores
        LD      A,7                 ; GetResult: Shift-JIS, 00h-ended
        CALL    je_call
        RET     C
        CALL    je_send
        LD      A,(je_st)
        BIT     2,A
        JR      Z,je_dispatch       ; a partial commit: the rest is shown again
.nores: LD      A,(je_st)
        BIT     2,A
        JR      NZ,.end
        AND     3
        RET     Z                   ; 000: no key, or ignored
        LD      A,1
        LD      (je_conv),A
        RET
.end:   XOR     A
        LD      (je_conv),A
        CALL    je_wclear
        JP      je_wdraw

; je_send: HL = the committed text, sent to the line as if typed.
je_send:
        LD      A,(HL)
        OR      A
        RET     Z
        INC     HL
        CALL    key_out
        JR      je_send

; je_wclear: the window empty, no reverse, no cursor.
je_wclear:
        XOR     A
        LD      (je_x),A
        LD      (je_cur),A
        JP      je_erase

; je_stb: HL = an STB (p. 485): the window's cells changed, then drawn.
je_stb:
.l:     LD      A,(HL)
        INC     HL
        OR      A
        JP      Z,je_wdraw
        CP      20h
        JR      NC,.ch
        CP      05h                 ; ^E: erase from the cursor
        JR      Z,.e
        CP      08h                 ; ^H: one back, then erase
        JR      Z,.h
        CP      0Ch                 ; ^L: to the start, erase
        JR      Z,.ff
        CP      12h                 ; ^R n: n cells reversed
        JR      Z,.r
        CP      18h                 ; ^X n: the cursor's column (1 on; 0: no cursor)
        JR      Z,.x
        CP      10h                 ; the others: skipped, from 10h with their byte
        JP      C,.l
        INC     HL
        JP      .l
.ch:    LD      C,A
        LD      A,(je_x)
        CP      JE_WINW
        JP      NC,.l
        PUSH    HL
        CALL    je_cell
        LD      (HL),C
        LD      DE,JE_WINW
        ADD     HL,DE
        LD      (HL),0
        POP     HL
        LD      A,(je_x)
        INC     A
        LD      (je_x),A
        JP      .l
.h:     LD      A,(je_x)
        OR      A
        JR      Z,.e
        DEC     A
        LD      (je_x),A
        JR      .e
.ff:    XOR     A
        LD      (je_x),A
.e:     PUSH    HL
        CALL    je_erase
        POP     HL
        JP      .l
.r:     LD      B,(HL)
        INC     HL
        PUSH    HL
        LD      A,(je_x)
.rl:    CP      JE_WINW
        JR      NC,.rd
        PUSH    AF
        CALL    je_cell
        LD      DE,JE_WINW
        ADD     HL,DE
        LD      (HL),1
        POP     AF
        INC     A
        DJNZ    .rl
.rd:    POP     HL
        JP      .l
.x:     LD      A,(HL)
        INC     HL
        LD      (je_cur),A
        OR      A
        JP      Z,.l
        DEC     A
        LD      (je_x),A
        JP      .l

; je_erase: the cells from je_x to the end blank, not reversed.
je_erase:
        LD      A,(je_x)
.l:     CP      JE_WINW
        RET     NC
        PUSH    AF
        CALL    je_cell
        LD      (HL),20h
        LD      DE,JE_WINW
        ADD     HL,DE
        LD      (HL),0
        POP     AF
        INC     A
        JR      .l

; je_cell: A = a cell -> HL = its byte in JE_WIN. Keeps BC.
je_cell:
        LD      E,A
        LD      D,0
        LD      HL,JE_WIN
        ADD     HL,DE
        RET

; je_wdraw: the window on the key line: reversed cells and the cursor's cell in the other colours.
je_wdraw:
        LD      A,(je_on)
        OR      A
        RET     Z
        LD      B,0
.l:     LD      A,B
        CP      JE_WINW
        JP      NC,apply_colours
        CALL    je_cell
        PUSH    HL
        LD      DE,JE_WINW
        ADD     HL,DE
        LD      A,(je_cur)          ; the cursor's cell (1 on) shows reversed too
        DEC     A
        CP      B
        LD      A,(HL)
        JR      NZ,.rv
        XOR     1
.rv:    LD      DE,0*256+7          ; the key line's colours, or reversed
        OR      A
        JR      Z,.col
        LD      DE,7*256+0
.col:   PUSH    BC
        CALL    set_colours
        POP     BC
        POP     HL
        LD      D,(HL)              ; a Shift-JIS pair: one full-width character
        LD      A,B
        CP      JE_WINW-1
        JR      NC,.half
        LD      A,D
        CP      81h
        JR      C,.half
        CP      0A0h
        JR      C,.lead
        CP      0E0h
        JR      C,.half
        CP      0FDh
        JR      NC,.half
.lead:  INC     HL
        LD      E,(HL)
        LD      A,E
        CP      40h
        JR      C,.half0
        CP      7Fh
        JR      Z,.half0
        CP      0FDh
        JR      NC,.half0
        PUSH    BC
        CALL    full_glyph
        POP     BC
        JR      C,.geta
        LD      A,B
        ADD     A,JE_WINX
        LD      C,24
        LD      HL,kleft
        PUSH    BC
        CALL    draw_two
        POP     BC
        LD      A,B
        ADD     A,JE_WINX+1
        LD      C,24
        LD      HL,kright
        PUSH    BC
        CALL    draw_two
        POP     BC
        INC     B
        INC     B
        JP      .l
.geta:  LD      A,B
        ADD     A,JE_WINX
        LD      C,24
        LD      HL,geta
        PUSH    BC
        CALL    draw_half
        POP     BC
        LD      A,B
        ADD     A,JE_WINX+1
        LD      C,24
        LD      HL,geta
        PUSH    BC
        CALL    draw_half
        POP     BC
        INC     B
        INC     B
        JP      .l
.half0: DEC     HL
.half:  LD      A,(HL)
        PUSH    BC
        CALL    font_glyph
        POP     BC
        LD      A,B
        ADD     A,JE_WINX
        LD      C,24
        PUSH    BC
        CALL    draw_half
        POP     BC
        INC     B
        JP      .l
