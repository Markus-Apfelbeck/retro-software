; CSTERM, the project's terminal program for the MSX.
; Copyright (c) 2026 the project; MIT licence (LICENSE).
;
; This file builds both cartridge forms:
;   MEGA 0: 32 KB, pages 1 and 2 (4000h-BFFFh), plain ROM;
;   MEGA 1: 128 KB, an ASCII16 MegaROM (two 16 KB windows: 4000h-7FFFh selected by a write to
;           6000h-67FFh, 8000h-BFFFh by a write to 7000h-77FFh). Bank 0 holds the header and the
;           whole core and stays in the first window; the second window holds bank 1 (the
;           messages, the key line's texts and, in the checks' replay build, the bytes to show).
; Symbols given on the command line (-D), all required:
;   MEGA        0 the 32 KB form, 1 the 128 KB MegaROM
;   CHARSET     0 Shift-JIS, 1 single-byte (CP437 boards)
;   FIELD_SWAP  0 even glyph lines on page 0, 1 on page 1
;   REPLAY      0 the serial line; 1: the bytes to show come from replay.bin in this ROM instead of the serial line
;               (the tests' path until the RS-232C cartridge is in the machine)
;   BIGPROBE    -1: the 16 KB receive window's check looks at page 3's RAM slot (the release);
;               a slot number: there instead (the checks' way to a slot without page-2 RAM)
;   BAUD        9600 or 19200: the line's speed at the start (CTRL+F4 gives 9600-57600; rs232.asm)
;   PETFONT     0 no PETSCII; 1 PETSCII (pet.asm) with petfont.bin, a C64 character ROM image (4 KB)
;               the build supplies (bank 2 of the MegaROM; after the program in the 32 KB form);
;               CHARSET 2 then starts in PETSCII

        INCLUDE "msx.inc"

; ---- RAM (page 3); the BIOS's own work area starts at F380h, the disk system's below it
RAM         EQU 0C000h
grid        EQU RAM                 ; the character grid, 80 x 24 cells of 2 bytes (docs/GRID.md)
V           EQU grid+80*24*2
pstate      EQU V+0
cur_x       EQU V+1
cur_y       EQU V+2
wrapnext    EQU V+3
sav_x       EQU V+4
sav_y       EQU V+5
attr_bold   EQU V+6
attr_rev    EQU V+7
attr_fg     EQU V+8
attr_bg     EQU V+9
cur_on      EQU V+10
charset     EQU V+11
sjis_lead   EQU V+12
npar        EQU V+13
pmark       EQU V+14
scrbase     EQU V+15
fillbyte    EQU V+16
dt_col      EQU V+17
k_col       EQU V+18
cc_col      EQU V+19
cc_cnt      EQU V+20
cc_row      EQU V+21
ourslot     EQU V+22
done        EQU V+23
dt_line     EQU V+24                ; 2
dt_rows     EQU V+26                ; 2
rp_ptr      EQU V+28                ; 2
pairs       EQU V+30                ; 4
params      EQU V+34                ; 8
cmdblk      EQU V+42                ; 11
cmd15       EQU V+53                ; 15
cellbuf     EQU V+68                ; 24
kbuf        EQU V+92                ; 32
kleft       EQU V+124               ; 16
kright      EQU V+140               ; 16
io_ok       EQU V+156
cursor_vis  EQU V+157
rsslot      EQU V+158               ; 2: low byte 0, high byte the card's slot (for IY)
rstab       EQU V+160               ; 2: the jump table EXBTBL
rs_ret      EQU V+162               ; 2: HL as EXTBIO returned it
tramp       EQU V+164               ; 4 (+1 below): CALL CALSLT / EI / RET, in page 3
ext_area    EQU V+169               ; 16: EXTBIO's RETURN information (4 bytes a channel)
rsparam     EQU V+185               ; 13: INIT's parameter table
rsfcb       EQU V+198               ; 9 + 2 x 127: OPEN's FCB and receive buffer (8000h or above)
rx_count    EQU V+198+9+254         ; 2: bytes received (for the checks)
ramslot3    EQU rx_count+2
dev_end     EQU rx_count+3          ; 2
dev_list    EQU rx_count+5          ; 16: EXTBIO D = 0's device numbers
rs_err      EQU dev_list+16         ; 2: STAT's error bits seen (bit 11 parity ... 15 overflow)
rs_stat     EQU dev_list+18         ; STAT's low byte, last read
curbank     EQU dev_list+19         ; the bank in the second window (MegaROM)
ZV          EQU dev_list+20         ; ZMODEM's variables
zm_match    EQU ZV+0
zm_cans     EQU ZV+1
zm_end      EQU ZV+2
zm_otype    EQU ZV+3
zm_open     EQU ZV+4
zm_tries    EQU ZV+5
zm_done     EQU ZV+6
zm_t0       EQU ZV+7                 ; 2
zm_t1       EQU ZV+9                 ; 2
zm_dst      EQU ZV+11                ; 2
zm_room     EQU ZV+13                ; 2
zm_crc      EQU ZV+15                ; 2
zm_len      EQU ZV+17                ; 2
zm_buflen   EQU ZV+19                ; 2
zm_hdr      EQU ZV+21                ; 7: type, P0-P3, CRC
zm_out      EQU ZV+28                ; 4
zm_pos      EQU ZV+32                ; 4
zm_fcb      EQU ZV+36                ; 37
zm_info     EQU ZV+73                ; 128: ZFILE's file information
boot_f37d   EQU ZV+201
boot_phyd   EQU ZV+202
boot_himem  EQU ZV+203              ; 2
zm_disk     EQU ZV+205
zm_fcrc     EQU ZV+206              ; 2: the received file's CRC-16
xm_blk      EQU ZV+208
xm_errs     EQU ZV+209
xm_started  EQU ZV+210
xm_num      EQU ZV+211
xm_tries    EQU ZV+212
xm_sum      EQU ZV+213
xm_chk      EQU ZV+214
box_g       EQU ZV+215
box_h       EQU ZV+216
box_v       EQU ZV+217
zm_rc       EQU ZV+218              ; 4: F_MAKE, the last block write, F_CLOSE, the current drive
ring_head   EQU ZV+222              ; 2
ring_tail   EQU ZV+224              ; 2
ring_cnt    EQU ZV+226              ; 2
cpumode     EQU ZV+228              ; the turbo R's CPU mode at the start (FFh: not a turbo R)
lang        EQU ZV+229              ; 0 English, 1 Japanese, 2 German, 3 French
status_tail EQU ZV+230
cur_attr    EQU ZV+231              ; the attribute characters get now (the grid's)
ph_char     EQU ZV+232
pf_lead     EQU ZV+233              ; 2: the trail byte, then the lead byte
uh_col      EQU ZV+235
zm_c32      EQU ZV+236              ; 1: the subpackets carry a CRC-32
zm_crc32    EQU ZV+237              ; 4: the running CRC-32, low byte first
wo_t0       EQU ZV+241              ; 2: wait_ok's start
wo_last     EQU ZV+243              ; wait_ok: the byte before
kflags      EQU ZV+244              ; literal, echo, printer (ui.asm KF_*)
kana_pend   EQU ZV+245              ; a hiragana's Shift-JIS trail byte held for a ﾞ or ﾟ (0: none)
kana_t      EQU ZV+246              ; 2: when it was typed
stat_bank   EQU ZV+248              ; the key line's bank shown: 0 plain, 1 SHIFT, 2 CTRL
uabort      EQU ZV+249              ; CTRL+STOP seen in a dial or transfer
nl_t        EQU ZV+250              ; 2: when "no RS-232C line" was last said
tim_old     EQU ZV+252              ; 5: H.TIMI as it was, called after the timer hook (ui.asm)
je_tramp    EQU ZV+257              ; 5: RST 30h, MSX-JE's slot and entry, RET (je.asm)
je_size     EQU ZV+262              ; 2: its work area's size
je_ok       EQU ZV+264              ; MSX-JE found, with the virtual terminal and room
je_on       EQU ZV+265              ; CTRL+SPACE: on
je_conv     EQU ZV+266              ; a conversion under way
je_xfer     EQU ZV+267              ; a transfer holds ZBUF: MSX-JE is not called
je_st       EQU ZV+268              ; Dispatch's last status
je_x        EQU ZV+269              ; the STB's cursor in the window
je_cur      EQU ZV+270              ; the shown cursor's column (1 on; 0: none)
je_req      EQU ZV+271              ; CTRL+SPACE taken from the key buffer by the timer hook
je_held     EQU ZV+272              ; CTRL+SPACE down at the last scan (the timer hook)
strow       EQU ZV+273              ; the key line's screen row: 24, or 25 under PETSCII
pet_case    EQU ZV+274              ; PETSCII: 0 upper case and graphics, 1 lower and upper case
pet_rvs     EQU ZV+275              ; PETSCII: reverse on
pet_fg      EQU ZV+276              ; PETSCII: the colour, 0-15 (the C64's order)
attr_ul     EQU ZV+277              ; SGR 4: underline (drawn in the cell's bottom line; not in the grid)
attr_hid    EQU ZV+278              ; SGR 8: hidden (drawn in the background colour)
vdp_free    EQU ZV+279              ; 1: the last VDP command is known finished (an HMMC the R800 fed to its end)
run_col     EQU ZV+280              ; the pending run of characters (vdp.asm run_flush): its first column,
run_n       EQU ZV+281              ; its length (0: none),
run_row     EQU dt_rows             ; its row: shares dt_rows, which draw_two sets only after run_flush
RAMEND      EQU ZV+282
ZBUF        EQU 0D200h              ; the transfers' window: D200h-D9FFh
ZBUFSZ      EQU 2048
RING        EQU 0DA00h              ; the receive ring: DA00h-DAFFh
RINGSZ      EQU 256                 ; a power of two, at least 256 (ring_top waits for room for 128)
RAMCODE     EQU 0DB00h              ; the busiest loops, copied here at the start: DB00h-DBEFh (ram.asm)
LINEV       EQU 0DBF0h              ; the line's variables after the page-3 code: DBF0h-DBFFh
RXSTOP      EQU 16                  ; rx_isr turns RTS off when this many places or fewer are left
line_idx    EQU LINEV               ; the line's speed: 0 9600, 1 19200, 2 38400, 3 57600 (CTRL+F4)
line_card   EQU LINEV+1             ; the card check (rs232.asm line_check): 0 not run, 1 passed, 2 failed
st_note     EQU LINEV+2             ; a message the key line shows until the next key (0: none)
line_cmd    EQU LINEV+3             ; at 38400 and 57600: the 8251's command (TxEN, DTR, RxE, RTS)
line_new    EQU LINEV+4             ; at 38400 and 57600: errors rx_isr saw since io_get looked (STAT's high byte)
line_old    EQU LINEV+5             ; 5: H.KEYI as rx_isr found it, run when it takes no character
big_ok      EQU LINEV+10            ; 1: the 16 KB receive window in page-2 RAM (zmodem.asm big_check)
big_len     EQU LINEV+11            ; 2: the bytes it holds
BIGWIN      EQU 4000h               ; its size: page 2, 8000h-BFFFh
line_fast   EQU LINEV+13            ; rx_isr takes the line: 0 no (the extended BIOS), 1 at 38400 and
                                    ; 57600, 2 for a transfer at 9600 or 19200, 3 for the disk capture
                                    ; (rs232.asm line_hook)
cap_on      EQU LINEV+14            ; the disk capture is on (cap.asm)
LINE_START  EQU (BAUD == 19200)     ; line_idx at the start
        ASSERT  RING+RINGSZ <= RAMCODE, "the ring runs into the page-3 code"
        ASSERT  RINGSZ >= 256, "ring_top needs room for the cartridge's 127 characters"
        ASSERT  RAMEND <= ZBUF, "the variables run into the transfers' window"
        ASSERT  crc16_lo == crc16_hi+256, "crc16 finds an entry's low byte 256 bytes on"
        IF      !PETFONT
        ASSERT  CHARSET < 2, "CHARSET 2 (PETSCII) needs PETFONT 1"
        ENDIF
STACK_LOW   EQU 0DC00h              ; the stack (from HIMEM down) must stay above this: HIMEM >= DE00h

; ---- the cartridge header (TH Chapter 5: ROM cartridges)
        IF      MEGA
        BANK    0
        ENDIF
        ORG     4000h
        DB      "AB"
        DW      init                ; INIT
        DW      0                   ; STATEMENT
        DW      0                   ; DEVICE
        DW      0                   ; TEXT
        DS      6,0

; init: runs while the BIOS looks at the slots. The RS-232C cartridge may sit in a later slot and
; not be ready yet, and the disk system's BDOS entry (F37Dh) comes later still: on the turbo R it is
; not there yet when H.STKE runs (measured on the FS-A1GT: F37Dh becomes JP only after it). So the
; terminal starts from H.READ, which BASIC calls once everything is up and it waits for a line.
init:
        CALL    getslot1
        LD      (H_READ+1),A
        LD      HL,start
        LD      (H_READ+2),HL
        LD      A,0C9h
        LD      (H_READ+4),A
        LD      A,0F7h              ; RST 30h: CALLF slot, address
        LD      (H_READ),A
        RET

; getslot1: A = the slot of page 1 (this cartridge's while its code runs), in the BIOS's form
; F000SSPP (TH Chapter 5, the ENAP2 example).
getslot1:
        CALL    RSLREG
        RRCA
        RRCA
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
        AND     0Ch
        OR      C
        RET

; start: from H.READ, with this cartridge in page 1; page 2 is switched to it too.
start:
        DI
        LD      A,(0F37Dh)          ; for the checks: the BDOS entry, HIMEM and the H.PHYD hook now
        LD      (boot_f37d),A
        LD      HL,(HIMEM)
        LD      (boot_himem),HL
        LD      A,(0FFA7h)
        LD      (boot_phyd),A
        LD      SP,(HIMEM)          ; our own stack: the program never returns to BASIC
        LD      A,0C9h
        LD      (H_READ),A          ; once
        CALL    getslot1
        LD      (ourslot),A
        LD      H,80h
        CALL    ENASLT
        IF      MEGA
        LD      A,1
        CALL    bank_sel            ; the data bank in the second window
        ENDIF
        EI
        JP      main

        IF      MEGA
; bank_sel: A = the bank for the second window (8000h-BFFFh). Runs from bank 0 (first window).
bank_sel:
        LD      (7000h),A
        LD      (curbank),A
        RET
        ENDIF

; ---- the program (pages 1 and 2)

main:
        LD      HL,ram_rom          ; the page-3 code (ram.asm) to DB00h
        LD      DE,RAMCODE
        LD      BC,ram_end-ram_rom
        LDIR
        LD      A,07h               ; the grid: spaces, white on black
        LD      (cur_attr),A
        LD      HL,grid
        LD      B,0                 ; 256 cells ...
        CALL    grid_blank
        LD      B,0
        CALL    grid_blank
        LD      B,0
        CALL    grid_blank
        LD      B,0
        CALL    grid_blank
        LD      B,0
        CALL    grid_blank
        LD      B,0
        CALL    grid_blank
        LD      B,0
        CALL    grid_blank
        LD      B,80*24-7*256       ; ... and the rest: 1920 cells
        CALL    grid_blank
        XOR     A
        LD      (done),A
        LD      H,A
        LD      L,A
        LD      (rx_count),HL
        LD      (rs_err),HL
        LD      (zm_match),A
        LD      (zm_done),A
        LD      A,0FFh              ; the CPU the program runs on (turbo R): the R800, back after disk calls
        LD      (cpumode),A
        LD      A,(MSXVER)
        CP      3
        JR      NZ,.notr
        LD      A,82h               ; the R800 in DRAM mode, the turbo LED on (a 1-key boot runs the Z80)
        CALL    CHGCPU
        CALL    GETCPU
        LD      (cpumode),A
.notr:  CALL    glyph_init
        CALL    screen_init
        CALL    term_init
        CALL    ui_init
        LD      A,24
        LD      (strow),A
        LD      A,CHARSET
        LD      (charset),A
        LD      A,LINE_START        ; the speed -D BAUD opens at
        LD      (line_idx),A
        XOR     A
        LD      (line_card),A
        LD      (st_note),A
        LD      (line_fast),A
        LD      (cap_on),A
        IF      CHARSET == 2
        CALL    pet_enter
        ELSE
        CALL    status_draw
        ENDIF
        CALL    io_init
        CALL    big_check
        CALL    tim_install
        CALL    je_init
        XOR     A
        LD      (cursor_vis),A
        LD      (uabort),A
        IF      !REPLAY
        LD      A,(io_ok)           ; no RS-232C line: say so
        OR      A
        CALL    Z,ui_noline
        ENDIF
.loop:  CALL    io_get
        JR      C,.quiet
        PUSH    AF
        XOR     A
        LD      (done),A            ; busy: the grid is changing
        LD      HL,(rx_count)
        INC     HL
        LD      (rx_count),HL
        CALL    cursor_off
        POP     AF
        PUSH    AF
        CALL    term_put
        POP     AF
        PUSH    AF
        LD      A,(kflags)          ; printer echo: what is received goes to the printer too
        AND     KF_PRT
        CALL    NZ,prt_echo
        POP     AF
        PUSH    AF
        LD      A,(cap_on)          ; the disk capture: and to the file (cap.asm)
        OR      A
        JR      Z,.nocap
        POP     AF
        PUSH    AF
        CALL    cap_put
.nocap: POP     AF
        CALL    ring_top            ; what came in while it was drawn, out of the cartridge
        CALL    zdetect             ; a ZMODEM sender starting: receive
        JR      NC,.loop
        CALL    xfer_take           ; MSX-JE off: the transfer needs ZBUF
        CALL    zm_receive
        CALL    xfer_free
        JR      .loop
.quiet: CALL    run_flush           ; the line is quiet: the pending run on the screen
        LD      A,(kflags)          ; characters lost and not yet said: the key line says it
        AND     KF_LOST+KF_LOSTN
        CP      KF_LOST
        CALL    Z,lost_show
        LD      A,(je_req)          ; CTRL+SPACE, taken out of the key buffer by the timer hook
        OR      A
        JR      Z,.nreq
        XOR     A
        LD      (je_req),A
        CALL    cursor_off
        CALL    je_toggle
        JR      .loop
.nreq:  CALL    CHSNS               ; a key: a command, or to the line
        JR      Z,.idle
        CALL    lost_clear          ; a key ends the data-lost notice
        LD      A,(je_on)           ; MSX-JE on: its keys go to it
        OR      A
        JR      Z,.key
        CALL    cursor_off
        CALL    je_key
        JR      NC,.loop
.key:   CALL    CHGET
        PUSH    AF
        CALL    cursor_off
        POP     AF
        CALL    ui_key
        JP      .loop
.idle:  CALL    ui_idle
        LD      A,(cur_on)
        OR      A
        JR      Z,.noc
        LD      A,(cursor_vis)
        OR      A
        JR      NZ,.noc
        CALL    cursor_xor
        LD      A,1
        LD      (cursor_vis),A
.noc:   LD      A,1
        LD      (done),A
        EI
        HALT
        JP      .loop

; lost_show: the key line's data-lost notice on (the line lost characters: rs232.asm io_get).
; lost_clear: off at a key press, the labels back.
lost_show:
        LD      A,(kflags)
        OR      KF_LOSTN
        LD      (kflags),A
        JP      status_draw
lost_clear:
        LD      HL,st_note          ; (and a note, such as the line speed's)
        LD      A,(kflags)
        AND     KF_LOST
        OR      (HL)
        RET     Z
        LD      (HL),0
        LD      A,(kflags)
        AND     0FFh-KF_LOST-KF_LOSTN
        LD      (kflags),A
        JP      status_draw

; cursor_off: the cursor away before anything is drawn.
cursor_off:
        LD      A,(cursor_vis)
        OR      A
        RET     Z
        XOR     A
        LD      (cursor_vis),A
        JP      cursor_xor

; prt_echo: A = a received byte to the printer; a printer that is not ready ends the echo.
prt_echo:
        PUSH    AF
        CALL    LPTSTT
        JR      Z,.off
        POP     AF
        CALL    LPTOUT
        RET     NC
        PUSH    AF
.off:   POP     AF
        LD      HL,kflags
        LD      A,(HL)
        AND     ~KF_PRT
        LD      (HL),A
        JP      status_draw

; status_draw: the key line on screen row 25 (reversed: black on white): the program, the
; character set, the line's speed, the flags (L literal, E echo, P printer), then the function
; keys' labels of the bank SHIFT or CTRL selects, or a notice until the next key.
ST_SPEED    EQU 14                  ; the key line's columns: the speed,
ST_FLAGS    EQU 20                  ; the flags (L E P, and D for the disk capture),
ST_LABELS   EQU 25                  ; the labels or a notice (msg/gen.py: at most 80 - 25 columns)
status_draw:
        LD      DE,0*256+7
        IF      PETFONT
        LD      A,(charset)         ; PETSCII's palette: the C64's light grey
        CP      2
        JR      NZ,.sc
        LD      E,15
.sc:
        ENDIF
        CALL    set_colours
        LD      A,(strow)
        LD      C,A
        LD      B,1
        CALL    fill_rows
        LD      B,0                 ; the column
        LD      HL,status_text
        CALL    .str
        LD      HL,st_sjis          ; the character set now in force (CTRL+F1 switches it)
        LD      A,(charset)
        OR      A
        JR      Z,.cs
        LD      HL,st_cp437
        IF      PETFONT
        CP      2
        JR      NZ,.cs
        LD      HL,st_pet
        ENDIF
.cs:    CALL    .str
        LD      A,(line_idx)        ; the line's speed (CTRL+F4)
        LD      L,A
        ADD     A,A
        ADD     A,L
        ADD     A,A                 ; x 6
        LD      E,A
        LD      D,0
        LD      HL,st_rate
        ADD     HL,DE
        LD      B,ST_SPEED
        CALL    .str
        LD      B,ST_FLAGS
        LD      HL,st_flags
        LD      A,(kflags)
        LD      C,A
.fl:    LD      A,(HL)
        OR      A
        JR      Z,.fe
        INC     HL
        RRC     C
        JR      NC,.fn
        PUSH    HL
        PUSH    BC
        CALL    .ch
        POP     BC
        POP     HL
.fn:    INC     B
        JR      .fl
.fe:    LD      A,(cap_on)          ; D: the disk capture (B: the column after P)
        OR      A
        JR      Z,.nod
        LD      A,'D'
        PUSH    BC
        CALL    .ch
        POP     BC
.nod:   LD      A,(je_on)           ; MSX-JE on: its window in brackets, not the labels
        OR      A
        JR      Z,.bank
        LD      B,JE_WINX-1
        LD      HL,st_jel
        CALL    .str
        LD      B,JE_WINX+JE_WINW
        LD      HL,st_jer
        CALL    .str
        CALL    je_wdraw
        LD      DE,0*256+7
        CALL    set_colours
        LD      B,JE_WINX+JE_WINW+1
        JR      .tail
.bank:  LD      B,ST_LABELS
        PUSH    BC                  ; the bank's labels in the language
        LD      A,(st_note)         ; or a note, until a key (at 57600 it explains a loss)
        OR      A
        JR      NZ,.lbl
        LD      A,(kflags)          ; or the data-lost notice, until a key
        AND     KF_LOST
        LD      A,M_LOST
        JR      NZ,.lbl
        LD      A,(stat_bank)
        ADD     A,M_KEYS0
.lbl:   ADD     A,A
        LD      L,A
        LD      H,0
        LD      A,(lang)
        CALL    msg_addr
        POP     BC
        CALL    .str
.tail:  LD      HL,status_flags
        CALL    .str
        JP      apply_colours
.str:   LD      A,(HL)              ; HL = a 0-ended text at column B; B moves on
        OR      A
        RET     Z
        INC     HL
        LD      C,A
        LD      A,B                 ; nothing past column 80
        CP      80
        RET     NC
        LD      A,C
        PUSH    HL
        PUSH    BC
        CALL    .ch
        POP     BC
        POP     HL
        INC     B
        JR      .str
.ch:    PUSH    BC                  ; A = a character at column B (BC, HL not kept)
        CALL    st_glyph
        POP     BC
        LD      A,(strow)
        LD      C,A
        LD      A,B
        JP      draw_half
; st_glyph: A = a key line character -> HL = its 8 lines. The German and French labels' accented
; letters (code page 437's 80h-A5h) are composed as the terminal composes them (cp437_glyph), so
; they show on a Japanese machine too; everything else, the Japanese labels' half-width katakana
; (A6h-DFh) included, comes from the machine's font. msg/gen.py keeps the labels to these ranges.
st_glyph:
        CP      80h
        JP      C,font_glyph
        CP      0A6h
        JP      NC,font_glyph
        LD      C,A
        LD      A,(lang)
        CP      2
        LD      A,C
        JP      C,font_glyph
        JP      cp437_glyph
st_flags:
        DB      "LEP",0
st_jel: DB      "[",0
st_jer: DB      "]",0
st_sjis:
        DB      "SJIS ",0
st_cp437:
        DB      "CP437",0
st_pet: DB      "PET  ",0
st_rate:                            ; line_rates' as the key line shows them, 6 bytes each
        DB      " 9600",0,"19200",0,"38400",0,"57600",0

        IF      !MEGA
        INCLUDE "status.inc"
        ENDIF

; ---- the line

        IF      REPLAY
; The replay driver: the bytes of replay.bin, then "no more"; what is sent goes nowhere.
io_init:
        LD      HL,replay
        LD      (rp_ptr),HL
        RET
; io_get: carry when nothing is waiting, else A = the next byte. Keeps BC, DE, HL.
io_get:
        PUSH    DE
        PUSH    HL
        CALL    .get
        POP     HL
        POP     DE
        RET
.get:   LD      HL,(rp_ptr)
        LD      DE,replay_end
        OR      A
        SBC     HL,DE
        SCF
        RET     Z
        ADD     HL,DE
        LD      A,(HL)
        INC     HL
        LD      (rp_ptr),HL
        OR      A                   ; no carry
        RET
io_put:
        RET
ring_fill:
ring_top:
        RET
io_dtr:
        RET
io_break:
        RET
ui_speed:
line_xfer_note:
line_xfer_on:
line_xfer_off:
line_hold:
line_go:
line_cap_on:
line_cap_off:
        RET
        ELSE
        INCLUDE "rs232.asm"
        ENDIF

        IF      !MEGA
        INCLUDE "msg.inc"
        ENDIF
        INCLUDE "ui.asm"
        INCLUDE "je.asm"
        INCLUDE "zmodem.asm"
        INCLUDE "xmodem.asm"
        IF      MEGA
        INCLUDE "zup.asm"           ; ZMODEM send: the MegaROM form only (project decision, 7 Dec 2026)
        ENDIF
        INCLUDE "cap.asm"
        INCLUDE "vdp.asm"
        INCLUDE "glyph.asm"
        INCLUDE "n8tab.inc"
        INCLUDE "box.asm"
        IF      !MEGA
        INCLUDE "cp437.inc"
        ENDIF
        INCLUDE "term.asm"
        INCLUDE "ram.asm"
core_end:                           ; (the checks report the room left from core_end, bank1_end, prog_end)

        IF      MEGA
        ASSERT  $ <= 8000h, "the core is larger than bank 0 (16 KB)"
        DS      8000h-$,0FFh
; ---- bank 1: data, in the second window while the terminal runs
        BANK    1
        ORG     8000h
        ENDIF

        IF      REPLAY
replay:
        INCBIN  "replay.bin"
replay_end:
        ENDIF

        IF      MEGA
        INCLUDE "msg.inc"           ; the messages and the key line's texts: bank 1 stays in while
        INCLUDE "status.inc"        ; the terminal runs
        INCLUDE "cp437.inc"         ; code page 437's drawn and composed glyphs (data only), likewise
        INCLUDE "crc32.inc"         ; and its CRC-32 table (zmodem.asm crc32)
        INCLUDE "kanji_extra.inc"   ; the own kanji glyphs and their tables (glyph.asm kx_*), likewise
        ENDIF

        IF      PETFONT
        INCLUDE "pet.asm"           ; PETSCII (pet_glyph, which brings in bank 2, is in bank 0)
        ENDIF

        IF      MEGA
bank1_end:
        ASSERT  $ <= 0C000h, "bank 1 is full"
        DS      0C000h-$,0FFh
; ---- bank 2: PETSCII's font (a C64 character ROM image the build supplies), else free
        BANK    2
        ORG     8000h
        IF      PETFONT
petfont:
        INCBIN  "petfont.bin"
        ASSERT  $ == 9000h, "petfont.bin is not 4096 bytes"
        DS      3000h,0FFh
        ELSE
        DS      4000h,0FFh
        ENDIF
; ---- banks 3-7: for the transfers, the ANSI-art mode and the fonts
        BANK    3
        ORG     8000h
        DS      4000h,0FFh
        BANK    4
        ORG     8000h
        DS      4000h,0FFh
        BANK    5
        ORG     8000h
        DS      4000h,0FFh
        BANK    6
        ORG     8000h
        DS      4000h,0FFh
        BANK    7
        ORG     8000h
        DS      4000h,0FFh
        ELSE
        IF      PETFONT
petfont:                            ; PETSCII's font (a C64 character ROM image the build supplies)
        INCBIN  "petfont.bin"
        ASSERT  $-petfont == 1000h, "petfont.bin is not 4096 bytes"
        ENDIF
prog_end:
        ASSERT  $ <= 0C000h, "the program is larger than 32 KB"
        DS      0C000h-$,0FFh
        ENDIF
