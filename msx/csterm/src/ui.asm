; The user interface: the language, the keys, the key line, the help, dialling and hanging up.
;
; - The language follows the machine: Japanese where the main ROM's character set (byte 002Bh,
;   bits 0-3) is 0, else by its keyboard (byte 002Ch, bits 0-3: 2 France French, 4 Germany German,
;   others English; MSX2 Technical Handbook, Figure 2.19). F5 goes English -> Deutsch -> Francais
;   -> Japanese -> English. Every message is in msg.inc (generated from msg/messages.txt): English
;   and Japanese in Shift-JIS, German and French in code page 437, each printed through the
;   terminal in its own character set whatever the line uses (the accented letters come from
;   code page 437's path: the machine's own letter and CSTERM's accent, cp437_glyph).
; - The keys follow the period's standard terminal (the MSX MODEM / RS-232C extended BASIC's
;   CALL COMTERM, MSX-Datapack Vol. 2 pp. 113-115 and 164-167): SHIFT+F1 literal mode, SHIFT+F2
;   local echo, SHIFT+F3 printer echo, SHIFT+F4 upload, SHIFT+F5 download, STOP sends a BREAK,
;   CTRL+STOP stops a dial or a transfer. CSTERM's own commands sit on the unshifted keys: F1 help,
;   F2 dial, F3 hang up, F4 receive, F5 language; CTRL+F1 switches the character set, CTRL+F2 what a
;   received DEL does (ignored, the default, or a backspace: the Datapack's B and N, Vol. 2 p. 115,
;   p. 165), CTRL+F3 the disk capture (cap.asm), CTRL+F4 the line's speed
;   (rs232.asm ui_speed).
; - In the prompts for a number or a file name the FS-A1GT's 実行 (execute) key confirms as RETURN does
;   and its 取消 (cancel) key gives up as ESC does (the built-in software's roles, FS-A1GT technical
;   guide p. 9). They give no character: they are read from the keyboard's row 11 (bits 1 and 3,
;   the technical guide's key matrix, p. 33) with SNSMAT; a keyboard without them reads that row as
;   FFh.
; - Each function key's string (FNKSTR) is FFh and the key's number (1-10; SHIFT+F1-F5 are 6-10),
;   the form MSX-JE expects of an application's keys (Datapack Vol. 2 p. 482). No single key
;   gives FFh, so no kana key can be taken for a command (in hiragana mode む-よ are F1h-F6h).
; - In Shift-JIS, a hiragana key (the MSX character set's 86h-9Fh and E0h-FDh) goes to the line
;   as the full-width Shift-JIS hiragana; it is held until the next key, or half a second, so that
;   a following ﾞ or ﾟ (DEh, DFh) makes it voiced. Half-width katakana (A6h-DFh) go as they are.
; - The cursor keys go to the line as ANSI cursor sequences (ESC [ A-D), HOME as ESC [ H, INS as
;   ESC [ 2 ~. SELECT gives 18h, the same code as CTRL+X, and goes to the line like it.

FNKSTR      EQU 0F87Fh              ; the ten function keys' strings, 16 bytes each (TH Appendix 4)
CHARSET_ID  EQU 002Bh               ; the main ROM's character set in bits 0-3 (TH Chapter 5)
KEYB_ID     EQU 002Ch               ; the main ROM's keyboard in bits 0-3 (TH Figure 2.19)
SNSMAT      EQU 0141h               ; A = a keyboard row -> A = its bits, 0 = pressed (TH Appendix 1)
BEEP        EQU 00C0h               ; (TH Appendix 1)
LPTOUT      EQU 00A5h               ; A to the printer; carry when given up (TH Appendix 1)
LPTSTT      EQU 00A8h               ; A = 0 and Z when the printer is not ready (TH Appendix 1)
INTFLG      EQU 0FC9Bh              ; 03h after CTRL+STOP, 04h after STOP (TH Appendix 4)
KILBUF      EQU 0156h               ; empties the key buffer (TH Appendix 1): CTRL+STOP leaves a 03h there
KF_LIT      EQU 1                   ; kflags: literal mode
KF_ECHO     EQU 2                   ; local echo
KF_PRT      EQU 4                   ; printer echo
KF_LOST     EQU 8                   ; the line lost data (STAT: overrun or buffer overflow): the key line says so
KF_LOSTN    EQU 16                  ; ... and it is on the key line now
KF_DELBS    EQU 32                  ; a received DEL (7Fh) is a backspace (CTRL+F2); else it is ignored
ROW_A1      EQU 11                  ; the FS-A1GT's keyboard row with 実行 (bit 1) and 取消 (bit 3)
FK_PREFIX   EQU 0FFh

ui_init:
        LD      A,(CHARSET_ID)
        AND     0Fh
        LD      A,1                 ; a Japanese machine: Japanese
        JR      Z,.l
        LD      A,(KEYB_ID)         ; else by the keyboard: France French, Germany German, else English
        AND     0Fh
        LD      C,3
        CP      2
        JR      Z,.c
        DEC     C
        CP      4
        JR      Z,.c
        LD      C,0
.c:     LD      A,C
.l:     LD      (lang),A
        XOR     A
        LD      (kflags),A
        LD      (kana_pend),A
        LD      (stat_bank),A
        LD      HL,FNKSTR
        LD      B,160
.clr:   LD      (HL),A
        INC     HL
        DJNZ    .clr
        LD      HL,FNKSTR           ; F1-F10: FFh, 1-10
        LD      A,1
        LD      B,10
        LD      DE,15
.k:     LD      (HL),FK_PREFIX
        INC     HL
        LD      (HL),A
        INC     A
        ADD     HL,DE
        DJNZ    .k
        RET

; getslot3: A = the slot of page 3 (the RAM this program's work area is in), the BIOS's form.
; The RS-232C driver and MSX-JE's discovery (EXTBIO's B) both use it.
; F344h holds it only once the disk system is ready, after H.STKE; so it is worked out here.
getslot3:
        CALL    RSLREG
        RLCA
        RLCA
        AND     3
        LD      C,A
        LD      B,0
        LD      HL,EXPTBL
        ADD     HL,BC
        LD      A,(HL)
        AND     80h
        OR      C
        LD      C,A
        INC     HL
        INC     HL
        INC     HL
        INC     HL
        LD      A,(HL)
        RRCA
        RRCA
        RRCA
        RRCA
        AND     0Ch                 ; page 3's secondary slot (bits 7-6 of the register)
        OR      C
        RET

; tim_install: the timer hook that tells CTRL+F1 from F1 (and CTRL+F2-F4 from F2-F4). The BIOS gives F1's
; string (FFh, 1) with and without CTRL, and a busy screen can read it long after CTRL is up; so on each
; interrupt, while the last scan has CTRL and F1 down, a 1 just put into the key buffer becomes 11
; (CTRL+F1); with CTRL and F2, F3 or F4 down a 2, 3 or 4 becomes 12, 13 or 14. A key
; read before that interrupt is told by CTRL still being down (ui_key). H.TIMI calls tim_rom through
; the inter-slot call (RST 30h, as a cartridge's hooks do), then the hook it found. Called after the
; line is opened: the RS-232C BIOS sets H.TIMI for itself then (measured 5 December 2026: a hook set
; before the line was opened never ran with the cartridge in).
tim_install:
        DI
        LD      HL,H_TIMI
        LD      DE,tim_old
        LD      BC,5
        LDIR
        LD      A,(ourslot)
        LD      (H_TIMI+1),A
        LD      HL,tim_rom
        LD      (H_TIMI+2),HL
        LD      A,0C9h
        LD      (H_TIMI+4),A
        LD      A,0F7h              ; RST 30h: CALLF slot, address
        LD      (H_TIMI),A
        EI
        RET

; tim_rom: H.TIMI (interrupts off, A = the VDP's status for the hooks after ours). Keeps all.
; At 38400 and 57600 bit/s it turns interrupts on: the BIOS's timer interrupt keeps them off for
; up to about 430 us (measured on the emulated FS-A1GT, 6 December 2026: the key scan after
; H.TIMI), longer than a character at those speeds (260 and 174 us), and the 8251 holds one
; character; so the card's receive interrupt may come in (H.KEYI) while the BIOS scans the keys.
tim_rom:
        PUSH    AF
        LD      A,(line_fast)
        OR      A
        JR      Z,.di
        EI
.di:    PUSH    HL
        LD      A,(NEWKEY+6)        ; row 6: bit 1 CTRL, bit 5 F1, bit 6 F2 (0 = down)
        BIT     1,A
        JR      NZ,.up
        BIT     5,A
        LD      L,1
        CALL    Z,.f1
        LD      A,(NEWKEY+6)
        BIT     6,A
        LD      L,2
        CALL    Z,.f1
        LD      A,(NEWKEY+6)        ; bit 7 F3
        BIT     7,A
        LD      L,3
        CALL    Z,.f1
        LD      A,(NEWKEY+7)        ; row 7: bit 0 F4
        BIT     0,A
        LD      L,4
        CALL    Z,.f1
        IF      PETFONT
        CALL    .dig
        ENDIF
        LD      A,(NEWKEY+8)        ; row 8: bit 0 SPACE
        RRA
        JR      C,.up
        CALL    .sp                 ; CTRL+SPACE down
        LD      A,1
        JR      .held
.up:    XOR     A
.held:  LD      (je_held),A
        POP     HL
        POP     AF
        JP      tim_old
.f1:    LD      A,L                 ; L = the key's number (1 F1, 2 F2, 3 F3, 4 F4): the last byte put into
        LD      HL,(PUTPNT)         ; the buffer that number?
        PUSH    AF
        CALL    .back
        POP     AF
        CP      (HL)
        RET     NZ
        PUSH    HL
        CALL    .back
        LD      A,(HL)              ; after FFh (no key gives FFh)
        POP     HL
        INC     A
        RET     NZ
        LD      A,(HL)
        ADD     A,10                ; 11 CTRL+F1, 12 CTRL+F2, 13 CTRL+F3, 14 CTRL+F4
        LD      (HL),A
        RET
        IF      PETFONT
.dig:   LD      A,(charset)         ; PETSCII: CTRL and a digit just put and not yet read: the
        CP      2                   ; digit becomes 80h-89h (pet_key: the C64's colour keys),
        RET     NZ                  ; however late a busy screen reads it
        PUSH    DE
        LD      HL,(PUTPNT)
        LD      DE,(GETPNT)
        OR      A
        SBC     HL,DE
        ADD     HL,DE
        POP     DE
        RET     Z
        CALL    .back
        LD      A,(HL)
        SUB     '0'
        CP      10
        RET     NC
        OR      80h
        LD      (HL),A
        RET
        ENDIF
.sp:    PUSH    DE                  ; CTRL+SPACE: a space just put and not yet read is taken
        LD      HL,(PUTPNT)         ; out (MSX-JE on or off at the press, not the space when
        LD      DE,(GETPNT)         ; a busy screen reads it); a space read before this
        OR      A                   ; interrupt is told by CTRL still being down (ui_key)
        SBC     HL,DE
        ADD     HL,DE
        POP     DE
        RET     Z
        CALL    .back
        LD      A,(HL)
        CP      20h
        RET     NZ
        LD      (PUTPNT),HL
        LD      A,(je_held)         ; once a press: the key's repeats are only taken out
        OR      A
        RET     NZ
        INC     A
        LD      (je_req),A
        RET
.back:  DEC     HL                  ; HL - 1 in the 40-byte ring KEYBUF
        LD      A,L
        CP      LOW (KEYBUF-1)
        RET     NZ
        LD      A,H
        CP      HIGH (KEYBUF-1)
        RET     NZ
        LD      HL,KEYBUF+39
        RET

; ui_msg: A = a message's number: printed through the terminal in the language chosen.
ui_msg:
        LD      L,A
        LD      H,0
        ADD     HL,HL
        LD      A,(charset)         ; PETSCII has no kana, kanji or accented letters: English
        CP      2
        LD      A,0
        JR      Z,.t
        LD      A,(lang)
.t:     PUSH    AF
        CALL    msg_addr
        POP     AF
        CP      2                   ; German and French: code page 437
        LD      A,0
        JR      C,ui_print
        INC     A
; ui_print: HL = a 0-ended text, A = its character set (0 Shift-JIS, 1 code page 437): through the
; terminal whatever the line's character set (under PETSCII its ASCII part, as PETSCII: pet_local).
ui_print:
        LD      B,A
        LD      A,(charset)
        CP      2
        JP      Z,zm_print
        PUSH    AF
        LD      A,B
        LD      (charset),A
        CALL    zm_print
        POP     AF
        LD      (charset),A
        RET

; msg_addr: A = a language (0-3), HL = a message's number x 2 -> HL = its text (BC, DE not kept).
msg_addr:
        ADD     A,A
        LD      E,A
        LD      D,0
        EX      DE,HL
        LD      BC,msg_tab
        ADD     HL,BC
        LD      A,(HL)
        INC     HL
        LD      H,(HL)
        LD      L,A
        ADD     HL,DE
        LD      A,(HL)
        INC     HL
        LD      H,(HL)
        LD      L,A
        RET

; ui_key: A = a key from the keyboard: a command is done, anything else goes to the line.
ui_key:
        CP      20h                 ; CTRL+SPACE: MSX-JE on or off
        JR      NZ,.nsp
        LD      A,6
        CALL    SNSMAT
        AND     2
        JP      Z,je_toggle
        LD      A,20h
.nsp:   CP      FK_PREFIX
        JP      NZ,ui_text
        CALL    CHGET               ; the key's number follows at once
        DEC     A
        CP      14
        RET     NC
        LD      HL,.cmds
        ADD     A,A
        LD      E,A
        LD      D,0
        ADD     HL,DE
        LD      E,(HL)
        INC     HL
        LD      D,(HL)
        EX      DE,HL
        JP      (HL)
.cmds:  DW      .f1,.f2,.f3,.f4,.lang
        DW      .lit,.echo,.prt,.up,.xm
        DW      .cset               ; 11: CTRL+F1, as the timer hook marks it
        DW      .del                ; 12: CTRL+F2
        DW      cap_toggle          ; 13: CTRL+F3, likewise (cap.asm)
        DW      ui_speed            ; 14: CTRL+F4, likewise (rs232.asm)
.f3:    LD      A,6                 ; F3 read before the hook saw it: CTRL still down?
        CALL    SNSMAT
        AND     2
        JP      Z,cap_toggle
        JP      ui_hangup
.f2:    LD      A,6                 ; F2 read before the hook saw it: CTRL still down?
        CALL    SNSMAT
        AND     2
        JP      NZ,ui_dial
.del:   LD      HL,kflags           ; what a received DEL does: ignored <-> a backspace, and said
        LD      A,(HL)
        XOR     KF_DELBS
        LD      (HL),A
        AND     KF_DELBS
        LD      A,M_DELIGN
        JR      Z,.dm
        LD      A,M_DELBS
.dm:    JP      ui_msg
.f4:    LD      A,6                 ; F4 read before the hook saw it: CTRL still down?
        CALL    SNSMAT
        AND     2
        JP      Z,ui_speed
        JP      .xm
.f1:    LD      A,6                 ; F1 read before the hook saw it: CTRL still down?
        CALL    SNSMAT
        AND     2
        JR      Z,.cset
        LD      A,M_HELP
        JP      ui_msg
.cset:  LD      A,(charset)         ; Shift-JIS -> code page 437 (-> PETSCII) -> Shift-JIS, shown in the key line
        INC     A
        CP      2+PETFONT
        JR      C,.c1
        XOR     A
.c1:    LD      B,A
        IF      PETFONT
        LD      A,(charset)
        CP      2
        LD      A,B
        LD      (charset),A
        JP      Z,pet_leave         ; PETSCII -> Shift-JIS: the 80 x 24 screen again
        CP      2
        JR      NZ,.c2
        CALL    kana_flush
        JP      pet_enter
.c2:
        ENDIF
        LD      A,B
        LD      (charset),A
        CALL    kana_flush
        LD      A,(pstate)          ; a Shift-JIS lead byte waiting for its pair is dropped
        CP      ST_SJIS2
        JP      NZ,status_draw
        XOR     A
        LD      (pstate),A
        JP      status_draw
.lang:  LD      A,(lang)            ; English -> Deutsch -> Francais -> Japanese -> English
        LD      E,A
        LD      D,0
        LD      HL,.next
        ADD     HL,DE
        LD      A,(HL)
        LD      (lang),A
        CALL    status_draw
        LD      A,M_LANG
        JP      ui_msg
.next:  DB      2,0,3,1
.lit:   XOR     A                   ; whatever sequence was under way is dropped
        LD      (pstate),A
        LD      A,KF_LIT
        JR      .flag
.echo:  LD      A,KF_ECHO
        JR      .flag
.prt:   LD      A,(kflags)
        AND     KF_PRT
        JR      NZ,.prtoff
        CALL    LPTSTT              ; on only with a printer that is ready
        JR      NZ,.ptog
        LD      A,M_NOPRT
        JP      ui_msg
.prtoff:
.ptog:  LD      A,KF_PRT
.flag:  LD      HL,kflags
        XOR     (HL)
        LD      (HL),A
        JP      status_draw
.up:    CALL    xfer_take           ; MSX-JE off: the transfer needs ZBUF (SHIFT+F4)
        CALL    xm_upload
        JP      xfer_free
.xm:    CALL    xfer_take           ; MSX-JE off: the transfer needs ZBUF
        CALL    xm_menu
        JP      xfer_free

; ui_text: A = a key that is not a command: to the line (and to the screen with local echo).
ui_text:
        LD      C,A
        LD      A,(kana_pend)       ; a hiragana waiting: voiced by this key, or sent before it
        OR      A
        JR      Z,.nopend
        LD      B,A
        LD      A,C
        PUSH    BC
        CALL    kana_voice
        POP     BC
        JR      NC,.voiced
        PUSH    BC
        CALL    kana_flush
        POP     BC
        JR      .nopend
.voiced:
        LD      C,A                 ; the voiced trail byte
        XOR     A
        LD      (kana_pend),A
        LD      A,82h
        CALL    key_out
        LD      A,C
        JP      key_out
.nopend:
        LD      A,(charset)
        IF      PETFONT
        CP      2                   ; PETSCII: the C64's key codes
        JP      Z,pet_key
        ENDIF
        OR      A
        JR      NZ,.plain
        LD      A,C
        CALL    hira_sjis           ; a hiragana in Shift-JIS: held for a ﾞ or ﾟ
        JR      C,.plain
        LD      (kana_pend),A
        LD      HL,(JIFFY)
        LD      (kana_t),HL
        RET
.plain: LD      A,C
        LD      HL,.cur
        LD      B,6
.c:     CP      (HL)
        JR      Z,.seq
        INC     HL
        INC     HL
        DJNZ    .c
        JP      key_out
.seq:   INC     HL                  ; ESC [ and the sequence's last character(s)
        LD      A,1Bh
        CALL    key_out
        LD      A,'['
        CALL    key_out
        LD      A,(HL)
        CP      '2'
        JP      NZ,key_out
        CALL    key_out
        LD      A,'~'
        JP      key_out
.cur:   DB      1Eh,'A',1Fh,'B',1Ch,'C',1Dh,'D',0Bh,'H',12h,'2'

; key_out: A = a byte from the keyboard to the line, and to the screen with local echo; without
; a line, a message (once every 2 s). Keeps BC, HL.
key_out:
        PUSH    BC
        PUSH    HL
        LD      C,A
        LD      A,(io_ok)
        OR      A
        JR      Z,.noline
        LD      A,C
        CALL    io_put
        LD      A,(kflags)
        AND     KF_ECHO
        JR      Z,.ret
        LD      A,C
        CALL    term_put
.ret:   POP     HL
        POP     BC
        RET
.noline:
        IF      !REPLAY
        LD      HL,(JIFFY)
        LD      DE,(nl_t)
        OR      A
        SBC     HL,DE
        LD      DE,120
        SBC     HL,DE
        JR      C,.ret
        CALL    ui_noline
        ENDIF
        JR      .ret

; ui_noline: says that there is no RS-232C line.
ui_noline:
        LD      HL,(JIFFY)
        LD      (nl_t),HL
        LD      A,M_NOLINE
        JP      ui_msg

; hira_sjis: A = a key -> A = the Shift-JIS trail byte (after 82h) of its hiragana, or carry
; when it is not one. The MSX character set's hiragana (86h-8Fh, 91h-9Fh, E0h-FDh) stand where
; the half-width katakana stand in JIS X 0201 (A6h-AFh, B1h-BFh, C0h-DDh): HX-34 book p. 157,
; measured on the FS-A1GT (や F4h, あ 91h, り F8h, ぬ E7h).
hira_sjis:
        LD      C,A
        SUB     86h
        JR      C,.no
        LD      HL,hira_86
        CP      0Ah
        JR      C,.t
        LD      A,C
        SUB     91h
        JR      C,.no
        LD      HL,hira_91
        CP      0Fh
        JR      C,.t
        LD      A,C
        SUB     0E0h
        JR      C,.no
        LD      HL,hira_e0
        CP      1Eh
        JR      NC,.no
.t:     LD      E,A
        LD      D,0
        ADD     HL,DE
        LD      A,(HL)
        OR      A
        RET
.no:    LD      A,C
        SCF
        RET
hira_86: DB     0F0h,9Fh,0A1h,0A3h,0A5h,0A7h,0E1h,0E3h,0E5h,0C1h          ; を ぁ ぃ ぅ ぇ ぉ ゃ ゅ ょ っ
hira_91: DB     0A0h,0A2h,0A4h,0A6h,0A8h,0A9h,0ABh,0ADh,0AFh,0B1h,0B3h,0B5h,0B7h,0B9h,0BBh ; あ-そ
hira_e0: DB     0BDh,0BFh,0C2h,0C4h,0C6h,0C8h,0C9h,0CAh,0CBh,0CCh,0CDh,0D0h,0D3h,0D6h,0D9h ; た-ほ
         DB     0DCh,0DDh,0DEh,0DFh,0E0h,0E2h,0E4h,0E6h,0E7h,0E8h,0E9h,0EAh,0EBh,0EDh,0F1h ; ま-ん

; kana_voice: B = a held hiragana's trail byte, A = the next key -> A = the voiced (ﾞ, DEh) or
; half-voiced (ﾟ, DFh) trail byte; carry when the key does not voice it. か-ち take ﾞ at odd
; trail bytes A9h-BFh, つ て と at C2h C4h C6h; は-ほ (CDh D0h D3h D6h D9h) take ﾞ (+1) and ﾟ (+2).
kana_voice:
        CP      0DEh
        JR      Z,.dak
        CP      0DFh
        JR      NZ,.no
        LD      A,B                 ; ﾟ: は行 only
        CALL    .ha
        RET     C
        ADD     A,2
        RET
.dak:   LD      A,B
        CALL    .ha
        JR      NC,.one
        LD      A,B
        CP      0C2h
        JR      Z,.one
        CP      0C4h
        JR      Z,.one
        CP      0C6h
        JR      Z,.one
        CP      0A9h
        JR      C,.no
        CP      0C0h
        JR      NC,.no
        BIT     0,A
        JR      Z,.no
.one:   LD      A,B
        INC     A
        OR      A
        RET
.ha:    LD      HL,.hrow            ; A one of は ひ ふ へ ほ: no carry
        LD      C,5
.h:     CP      (HL)
        RET     Z
        INC     HL
        DEC     C
        JR      NZ,.h
.no:    SCF
        RET
.hrow:  DB      0CDh,0D0h,0D3h,0D6h,0D9h

; kana_flush: a held hiragana out to the line.
kana_flush:
        LD      A,(kana_pend)
        OR      A
        RET     Z
        LD      C,A
        XOR     A
        LD      (kana_pend),A
        LD      A,82h
        CALL    key_out
        LD      A,C
        JP      key_out

; ui_idle: in the main loop when nothing is waiting: a held hiragana goes after half a second;
; STOP sends a BREAK (CTRL+STOP has nothing to stop here); the key line follows SHIFT and CTRL.
ui_idle:
        LD      A,(kana_pend)
        OR      A
        JR      Z,.stop
        LD      HL,(JIFFY)
        LD      DE,(kana_t)
        OR      A
        SBC     HL,DE
        LD      DE,30
        SBC     HL,DE
        CALL    NC,kana_flush
.stop:  LD      A,(INTFLG)
        OR      A
        JR      Z,.bank
        LD      C,A
        XOR     A
        LD      (INTFLG),A
        LD      A,C
        CP      4
        JR      NZ,.kil
        IF      PETFONT
        LD      A,(charset)         ; PETSCII: STOP is the C64's RUN/STOP (03h)
        CP      2
        JR      NZ,.brk
        LD      A,03h
        CALL    key_out
        JR      .kil
.brk:
        ENDIF
        CALL    io_break
.kil:   CALL    KILBUF              ; CTRL+STOP's 03h is not a key for the line
.bank:  LD      A,6
        CALL    SNSMAT
        LD      C,2                 ; CTRL: bank 2; SHIFT: bank 1; else 0
        BIT     1,A
        JR      Z,.b
        DEC     C
        BIT     0,A
        JR      Z,.b
        DEC     C
.b:     LD      A,(stat_bank)
        CP      C
        RET     Z
        LD      A,C
        LD      (stat_bank),A
        JP      status_draw

; user_stop: carry when CTRL+STOP was pressed (now or before, in this dial or transfer).
user_stop:
        LD      A,(uabort)
        OR      A
        SCF
        RET     NZ
        LD      A,(INTFLG)
        CP      3
        JR      NZ,.no
        XOR     A
        LD      (INTFLG),A
        INC     A
        LD      (uabort),A
        CALL    KILBUF
        SCF
        RET
.no:    OR      A
        RET

; ui_dial: asks for a number; sends AT*CS (the display's character set) and waits for the answer,
; then ATDT, the number and RETURN. CTRL+F1 changes the display at once; the modem follows at the
; next dial (in a call the modem cannot be told without leaving the call for its command mode).
; ESC or CTRL+STOP gives up, while the number is typed or while the modem's answer is awaited.
ui_dial:
        XOR     A
        LD      (uabort),A
        LD      A,M_DIAL
        CALL    ui_msg
        LD      HL,zm_info
        LD      B,24
        CALL    read_line
        JR      C,.none
        LD      A,B
        OR      A
        JR      Z,.none
        ; first the modem is told the guest's character set (the display's) by its name, as the
        ; modem's AT*CS takes it: UTF8<>SJIS for Shift-JIS, UTF8>CP437 for code page 437 (the
        ; modem pairs it with the board's own set); its answer is shown, and the number is dialled
        ; after OK, ERROR (a modem without *CS) or 2 s of silence. Neither name holds "OK" or the
        ; "OR" wait_ok ends at, so the modem's echo does not end the wait.
        LD      HL,xm_crlf          ; the modem's echo on a line of its own
        CALL    zm_print
        LD      HL,.cssj
        LD      A,(charset)
        OR      A
        JR      Z,.cs
        LD      HL,.cs437
        IF      PETFONT
        CP      2                   ; PETSCII: no conversion, the modem's own screens in PETSCII
        JR      NZ,.cs
        LD      HL,.cspet
        ENDIF
.cs:    CALL    .send
        CALL    wait_ok
        JR      C,.none             ; CTRL+STOP: no dial
        LD      HL,.atdt
        CALL    .send
        LD      HL,zm_info
        CALL    .send
        LD      A,0Dh
        CALL    io_put
        OR      A
        RET
.none:  LD      HL,xm_crlf
        CALL    zm_print
        OR      A
        RET
.send:  LD      A,(HL)
        OR      A
        RET     Z
        CALL    io_put
        INC     HL
        JR      .send
.atdt:  DB      "ATDT",0
.cssj:  DB      "AT*CS=UTF8<>SJIS",0Dh,0
.cs437: DB      "AT*CS=UTF8>CP437",0Dh,0
        IF      PETFONT
.cspet: DB      "AT*CS=NONE*E=PETSCII*COLS=40*ROWS=25",0Dh,0
        ENDIF

; wait_ok: what the modem answers goes to the screen until its OK or ERROR, or 2 s; carry after
; CTRL+STOP.
wait_ok:
        LD      HL,(JIFFY)
        LD      (wo_t0),HL
        XOR     A
        LD      (wo_last),A
.l:     CALL    user_stop
        RET     C
        CALL    ring_fill
        CALL    io_get
        JR      C,.t
        PUSH    AF
        CALL    term_put
        POP     AF
        LD      B,A                 ; this byte, after the one before: "OK", or the end of "ERROR"
        LD      A,(wo_last)
        LD      C,A
        LD      A,B
        LD      (wo_last),A
        LD      A,C
        CP      'O'
        JR      NZ,.l
        LD      A,B
        CP      'K'
        RET     Z
        CP      'R'
        RET     Z
        JR      .l
.t:     LD      HL,(JIFFY)
        LD      DE,(wo_t0)
        OR      A
        SBC     HL,DE
        LD      DE,120              ; 2 s in interrupts
        SBC     HL,DE
        JR      C,.l
        OR      A
        RET

; ui_hangup: DTR off for half a second (the modem hangs up: its &D2 setting), then on again.
ui_hangup:
        XOR     A
        CALL    io_dtr
        LD      B,30
.w:     EI
        HALT
        DJNZ    .w
        LD      A,1
        CALL    io_dtr
        LD      A,M_HANGUP
        CALL    ui_msg
        OR      A
        RET

; read_line: a line typed into HL (at most B characters; BS edits; RETURN or 実行 ends, with the
; line 0-ended and B = its length; ESC or 取消 gives up with carry).
read_line:
        LD      C,B                 ; the most
        LD      B,0
.key:   PUSH    HL
        PUSH    BC
        CALL    user_stop           ; CTRL+STOP: as ESC
        JR      C,.stop
        CALL    CHSNS
        JR      NZ,.get
        CALL    a1_key              ; 実行 or 取消 (no character: the keyboard's row 11)
        JR      NZ,.a1
        EI
        HALT
        POP     BC
        POP     HL
        JR      .key
.a1:    POP     BC
        POP     HL
        CP      2                   ; 実行: as RETURN
        JR      Z,.end
        SCF                         ; 取消: as ESC
        RET
.stop:  POP     BC
        POP     HL
        SCF
        RET
.get:   CALL    CHGET
        POP     BC
        POP     HL
        CP      FK_PREFIX           ; a function key: its number is dropped too (FFh, or 01h
        JR      Z,.fk               ; with MSX-JE's F1-F5)
        CP      1
        JR      NZ,.nf
.fk:
        PUSH    HL
        PUSH    BC
        CALL    CHGET
        POP     BC
        POP     HL
        JR      .key
.nf:    CP      1Bh
        SCF
        RET     Z
        CP      0Dh
        JR      Z,.end
        CP      08h
        JR      Z,.bs
        CP      21h
        JR      C,.key
        CP      7Fh                 ; ASCII only (numbers, file names)
        JR      NC,.key
        LD      E,A
        LD      A,B
        CP      C
        JR      NC,.key
        LD      (HL),E
        INC     HL
        INC     B
        PUSH    HL
        PUSH    BC
        LD      A,E
        CALL    term_put_raw
        POP     BC
        POP     HL
        JR      .key
.bs:    LD      A,B
        OR      A
        JR      Z,.key
        DEC     HL
        DEC     B
        PUSH    HL
        PUSH    BC
        LD      HL,xm_bs
        CALL    zm_print
        POP     BC
        POP     HL
        JR      .key
.end:   LD      (HL),0
        OR      A
        RET

; a1_key: the FS-A1GT's 実行 or 取消 pressed (row 11 via SNSMAT; a keyboard without them reads FFh):
; NZ and A = 2 for 実行, 8 for 取消, once the key is let go (a press is one answer, not one per
; interrupt); Z when neither is down. BC, DE, HL not kept.
a1_key:
        LD      A,ROW_A1
        CALL    SNSMAT
        CPL
        AND     0Ah                 ; bit 1 実行, bit 3 取消 (1 = down after the CPL)
        RET     Z
        AND     2                   ; 実行 wins when both are down
        JR      NZ,.w
        LD      A,8
.w:     PUSH    AF
.up:    EI
        HALT
        LD      A,ROW_A1
        CALL    SNSMAT
        CPL
        AND     0Ah
        JR      NZ,.up
        POP     AF
        OR      A                   ; NZ
        RET
