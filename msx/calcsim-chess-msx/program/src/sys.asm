;==============================================================================
; sys.asm - the machine layer: slots, the interrupt, keys, mouse, joystick,
; the CPU switch and the sound cues
;
; Purpose. Everything that touches MSX hardware other than the VDP: loading
; the engine file through Disk BASIC, switching pages 0 and 1 between ROM and
; RAM, finding the program's mapper segment, the frame interrupt, the
; keyboard matrix and its queue, the MSX mouse and the joystick, the turbo R's
; Z80/R800 switch, and the sound cues on the PSG and, where present, the
; YM2413 (MSX-MUSIC).
;
; The central constraint. The engine keeps its tables in the mapper and maps
; a segment into page 2 (8000h-BFFFh) during a search, where this program
; lives. So the part of the interrupt that runs during a search is copied to
; page 0 below the engine (ISR0 at 0070h) and touches only page 3 and the
; engine's tick; everything else waits until page 2 is the program's again.
;
; Dated lessons.
;   - 11 Dec 2026: during ENG_INIT's table clear the FS-A1GT spent over 300
;     frames in one engine call, and keys typed meanwhile were lost. The key
;     queue (KQSCAN) now lives in page 0 too and runs during any engine call
;     except the search itself, so no press is lost or merged with the next.
;     Measured: three DOWN presses 12 frames apart while a menu opened gave
;     level 2 before the queue, level 4 with it.
;   - 11 Dec 2026: the BIOS's EXTBIO call is made here, while the main ROM is
;     still in page 0 (SEGPRE), never by the engine, after an inter-slot call
;     through RST 30h crashed with RAM in page 0.
;
; Sources: ASCII Corporation, MSX2 Technical Handbook (Tokyo: ASCII, 1987):
; ch. 2 (slots, the BIOS's system variables, the memory mapper), ch. 3
; (MSX-DOS system calls, the FCB), ch. 5 (PSG, keyboard, joystick ports, the
; mouse protocol) and Appendix 6 (the I/O map); ASCII Corporation,
; MSX-Datapack, vol. 3 (Tokyo: ASCII, 1991) for the turbo R BIOS calls CHGCPU
; and GETCPU; MSX-Datapack, vol. 2, part 3, and Yamaha's YM2413 (OPLL) data
; sheet (1986) for MSX-MUSIC.
;==============================================================================

;------------------------------------------------------------------------------
; ENGLOAD: read CHESSENG.BIN (the engine, assembled for 0100h) from the disk
; through Disk BASIC's BDOS entry, in chunks of ENGCHK bytes into ENGBUF, each
; copied to 0100h with RAM switched into pages 0 and 1 for the copy.
; [MSX2 TH ch. 3: 0Fh open, 1Ah set DTA, 27h random block read, 10h close]
;   Clobbers: all registers (BDOS or BIOS calls).
;------------------------------------------------------------------------------
ENGLOAD:
        ld      hl,FCB                  ; a clean FCB: drive 0 (default), the name
        ld      b,40
.cl:    ld      (hl),0
        inc     hl
        djnz    .cl
        ld      hl,ENGNAM
        ld      de,FCB+1
        ld      bc,11
        ldir
        ld      de,FCB
        ld      c,0Fh
        call    BDOS
        or      a
        ret     nz                      ; no engine file: ENGOK stays 0 (random-move stub)
        ld      hl,1                    ; record size 1: counts are bytes
        ld      (FCB+14),hl
        ld      hl,0
        ld      (FCB+33),hl
        ld      (FCB+35),hl
        ld      hl,0100h                ; target of the next chunk
.chunk: push    hl
        ld      de,ENGBUF
        ld      c,1Ah
        call    BDOS
        ld      de,FCB
        ld      hl,ENGCHK
        ld      c,27h
        call    BDOS                    ; HL = bytes read
        ld      b,h
        ld      c,l
        pop     de                      ; DE = target
        ld      a,b
        or      c
        jr      z,.done
        push    bc
        di
        call    RAMIN                   ; pages 0 and 1: RAM
        ld      hl,ENGBUF
        push    de
        ldir
        pop     hl
        call    ROMIN                   ; pages 0 and 1: main ROM and BASIC again
        ei
        pop     bc
        add     hl,bc                   ; next target
        ld      a,b
        cp      HIGH ENGCHK             ; a full chunk: there may be more
        jr      z,.chunk
.done:  ld      de,FCB
        ld      c,10h
        call    BDOS
        ld      a,1                     ; the program may now call the engine; without the file
        ld      (ENGOK),a               ; the title says so and stops (title.asm)
        ret
ENGNAM: DB      "CHESSENGBIN"

;------------------------------------------------------------------------------
; RAMIN / ROMIN: pages 0 and 1 to the RAM slots (RAMAD0, RAMAD1) or back to the
; main ROM's slot (BASIC in page 1). Interrupts must be off: with RAM in page 0
; the BIOS's interrupt routine is gone. All registers but AF kept.
;------------------------------------------------------------------------------
        IFDEF   CART
RAMIN:  jp      RAMINP                  ; (2026.3 r4) in page 3 (fshim.asm), for a loader's start
        ELSE
RAMIN:  push    bc
        ld      a,(RAM0)                ; RAMAD0/RAMAD1, as the disk ROM found them at boot
        ld      c,0
        call    SETSLT
        ld      a,(RAM1)
        ld      c,1
        call    SETSLT
        pop     bc
        ret
        ENDIF
; ROMIN: pages 0 and 1 back to the main ROM's slot (see RAMIN above).
ROMIN:  push    bc
        ld      a,(ROMSLT)              ; the main ROM's slot for page 0, BASIC's for page 1
        ld      c,0
        call    SETSLT
        ld      a,(ROMSLT)
        ld      c,1
        call    SETSLT
        pop     bc
        ret

;------------------------------------------------------------------------------
; SETSLT: page C (0-2) to slot A (bit 7 expanded, bits 3-2 secondary, bits 1-0
; primary). The secondary slot register of primary slot P is the byte at FFFFh
; while page 3 is in P; it reads back inverted. SLTTBL keeps the BIOS's copy.
; Runs from page 2; no stack use while page 3 is switched.
;------------------------------------------------------------------------------
SETSLT: push    de
        push    hl
        ld      d,a                     ; D = slot id
        ld      a,c                     ; E = 2 * page (bit position)
        add     a,a
        ld      e,a
        bit     7,d
        jr      z,.prim
        ; the secondary register of primary slot P = D & 3
        ld      a,d
        and     3
        ld      l,a                     ; L = P
        rrca                            ; P into bits 7-6
        rrca
        ld      h,a                     ; H = P << 6
        ld      a,d                     ; secondary number into the page's bit pair
        rrca
        rrca
        and     3
        ld      b,e
        inc     b
.s1:    dec     b
        jr      z,.s2
        add     a,a
        jr      .s1
.s2:    ld      d,a                     ; D = S << (2 * page)
        ld      a,3                     ; mask of the page's bit pair
        ld      b,e
        inc     b
.s3:    dec     b
        jr      z,.s4
        add     a,a
        jr      .s3
.s4:    cpl
        ld      c,a                     ; C = NOT mask
        in      a,(PSLOT)
        ld      b,a                     ; B = primary register as it was
        and     3Fh
        or      h
        out     (PSLOT),a               ; page 3 -> slot P (no stack from here)
        ld      a,(0FFFFh)
        cpl                             ; the secondary register reads back inverted (MSX2 TH
        and     c                       ; ch. 2): CPL, then the page's bit pair replaced
        or      d
        ld      (0FFFFh),a
        ld      d,a                     ; D = new secondary register value
        ld      a,b
        out     (PSLOT),a               ; page 3 back
        ld      h,HIGH SLTTBL           ; SLTTBL + P = the BIOS's copy
        ld      a,LOW SLTTBL
        add     a,l
        ld      l,a
        ld      (hl),d
        ; restore the slot id's primary part for the primary register below
        ld      a,l
        sub     LOW SLTTBL
        ld      d,a
.prim:  ld      a,d
        and     3                       ; primary P into the page's bit pair
        ld      b,e
        inc     b
.p1:    dec     b
        jr      z,.p2
        add     a,a
        jr      .p1
.p2:    ld      d,a
        ld      a,3
        ld      b,e
        inc     b
.p3:    dec     b
        jr      z,.p4
        add     a,a
        jr      .p3
.p4:    cpl
        ld      c,a
        in      a,(PSLOT)
        and     c
        or      d
        out     (PSLOT),a
        pop     hl
        pop     de
        ret

;------------------------------------------------------------------------------
; TAKEOVR: RAM into pages 0 and 1 for good, our interrupt at 0038h.
;
; The memory contract with the engine (api.asm): inside a search the
; engine maps its transposition table's segment into page 2 (8000h-BFFFh),
; where this program lives. So the part of the interrupt that runs during a
; search is copied to page 0 (ISR0 at 0070h, below the engine's 0100h) and
; touches only page 3 and the engine's own cells; it enters page 2 (ISRUI)
; only while THINKF is 0. 0066h gets a RETN (no NMI is expected on an MSX).
; SEGPRB finds the program's page-2 segment for ENG_INIT's D.
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
TAKEOVR:
        di
        call    RAMIN
        ld      hl,ISR0SRC              ; the page-0 interrupt
        ld      de,ISR0
        ld      bc,ISR0END - ISR0
        ldir                            ; the page-0 part of the interrupt, assembled for 0070h
        ld      a,0C3h                  ; JP ISR0 at 0038h
        ld      (0038h),a
        ld      hl,ISR0
        ld      (0039h),hl
        ld      hl,45EDh                ; RETN at 0066h
        ld      (0066h),hl
        call    SEGPRB
        ld      hl,TDUMMY               ; ticks go nowhere until ENGSTART asks ENG_TIMER
        ld      (TIMERP),hl
        im      1                       ; interrupt mode 1: RST 38h, our JP ISR0
        ei
        ret

;------------------------------------------------------------------------------
; SEGPRB: the mapper segments of pages 1 and 2 (interrupts off, page 1 = RAM).
; The mapper's segment registers (ports FCh-FFh) cannot be read back on an
; MSX2, so: a marker is written to 4000h; then each segment 0-255 is mapped
; into page 1 in turn and compared, (a) at 4000h with the marker (page 1's own
; segment) and (b) at SEGSIG - 4000h with SEGSIG itself (the segment that holds
; this program, i.e. page 2's). Only reads while a foreign segment is mapped;
; page 1's segment and its 16 bytes are put back. On RAM without a mapper the
; writes to FDh do nothing: page 1 answers at 0, page 2 is not found
; (UISEG = 0FFh: the engine must keep page 2 untouched).
; [MSX2 Technical Handbook, ch. 2, the memory mapper and its ports FCh-FFh]
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
SEGPRB: ld      hl,4000h
        ld      de,SEGSAV               ; 16 bytes of page 1 saved, a marker written in their place
        ld      bc,16
        ldir
        ld      hl,SEGSIG
        ld      de,4000h
        ld      bc,16
        ldir
        ld      a,0FFh
        ld      (UISEG),a
        ld      (P1SEG),a
        ld      b,0
.l:     ld      a,b
        out     (0FDh),a                ; segment B into page 1 (port FDh), reads only
        ld      a,(P1SEG)
        inc     a
        jr      nz,.s1
        ld      hl,4000h
        call    SEGCMP
        jr      nz,.s1
        ld      a,b
        ld      (P1SEG),a
.s1:    ld      a,(UISEG)
        inc     a
        jr      nz,.s2
        ld      hl,SEGSIG - 4000h
        call    SEGCMP
        jr      nz,.s2
        ld      a,b
        ld      (UISEG),a
.s2:    ld      a,(UISEG)               ; both found: done
        inc     a
        jr      z,.n
        ld      a,(P1SEG)
        inc     a
        jr      nz,.d
.n:     inc     b                       ; at most 256 segments (a 4 MB mapper)
        jr      nz,.l
.d:     ld      a,(P1SEG)               ; page 1 back (always found: the marker is there)
        out     (0FDh),a
        ld      hl,SEGSAV
        ld      de,4000h
        ld      bc,16
        ldir
        ret
; SEGCMP: Z if the 16 bytes at HL equal SEGSIG
;   Clobbers: AF, C, DE, HL.
SEGCMP: ld      de,SEGSIG
        ld      c,16
.c:     ld      a,(de)
        cp      (hl)
        ret     nz
        inc     hl
        inc     de
        dec     c
        jr      nz,.c
        ret
SEGSIG: DB      "CHESSMSX UI p.2", 0A5h

;------------------------------------------------------------------------------
; ISR0: the VDP's frame interrupt (50 or 60 Hz), assembled for 0070h and
; copied there by TAKEOVR. Reading S#0 acknowledges it. Counts frames for the
; program and ticks for the engine (its TIMER); during a search it only looks
; at SPACE (move now). Nothing else per frame: the search keeps the CPU
; ("strength before comfort", main.asm). Page 3 and the engine's cells only:
; page 2 may hold the engine's table (THINKF 1 or 2). Keeps every register
; (AF and HL saved; ISRUI saves what it uses).
;------------------------------------------------------------------------------
ISR0SRC:
        DISP    0070h
ISR0:   push    af
        in      a,(VDPC)                ; S#0 (R#15 is always 0 outside DI)
        push    hl
        IFNDEF  BARE
        ld      hl,(FRAMES)
        inc     hl
        ld      (FRAMES),hl
        ENDIF
        ld      hl,(TIMERP)             ; the engine's tick counter (ENG_TIMER)
        inc     (hl)
        jr      nz,.t
        inc     hl
        inc     (hl)
.t:
        IFDEF   BARE                    ; the A/B build: only the engine's tick (main.asm)
        jr      ISR0X
        ENDIF
        ld      a,(THINKF)
        or      a
        jp      z,ISRUI                 ; page 2 is the program's: the rest is there
        dec     a
        jr      nz,ISR0K                ; 2: an engine call: the key queue only
        in      a,(PPIC)                ; row 8: SPACE is bit 0
        and     0F0h
        or      8
        out     (PPIC),a
        in      a,(PPIB)
        rra
        call    nc,A_ABORT              ; SPACE down: the engine stops at its next node
ISR0X:  pop     hl
        pop     af
        ei
        ret
; THINKF 2 (an engine call, ENG_INIT's table clear among them: 300+ frames on
; the FS-A1GT): the key queue still fills (KQSCAN lives here, in page 0, and
; touches only the ports and page 3), so keys typed meanwhile are not lost.
; Part of ISR0 (AF and HL saved there).
ISR0K:
        IFNDEF  BARE
        call    KQSCAN
        ENDIF
        jr      ISR0X
; KQSCAN: scan the keyboard matrix row by row (PPI port C selects the row, port
; B reads it) and queue every key that went down since the last scan.
KQSCAN: push    bc
        push    de
        ld      hl,KQPRV
        ld      b,0
.r:     in      a,(PPIC)                ; select row B: PPI port C bits 0-3, the upper bits
        and     0F0h                    ; (CAPS lamp, click, cassette) kept
        or      b
        out     (PPIC),a
        in      a,(PPIB)                ; 0 = down
        ld      c,a
        ld      a,(hl)
        ld      (hl),c
        ld      d,a                     ; D = before (1 = up)
        ld      a,c
        cpl
        and     d                       ; the keys that went down
        jr      z,.n
        ld      d,a
        ld      a,b                     ; E = row x 8
        add     a,a
        add     a,a
        add     a,a
        ld      e,a
.b:     srl     d                       ; each bit that went down queues its key code
        call    c,KQPUT
        inc     e
        ld      a,d
        or      a
        jr      nz,.b
.n:     inc     hl
        inc     b
        ld      a,b
        cp      11                      ; rows 0-10: the whole MSX matrix
        jr      nz,.r
        pop     de
        pop     bc
        ret
; KQPUT: queue key E (dropped when the queue is full)
;   Clobbers: AF.
        IF AVGLV
; The entry is the key code x 2 + 1 with SHIFT up, + 0 with SHIFT down: SHIFT as it is in this scan, not when the
; program takes the key out (calcsim #4603). The entry lies at the new write index. Port B is read again for row 6
; because KQPRV's copy of it is a scan old while the rows before it are scanned.
KQPUT:  push    hl
        ld      hl,KQW
        ld      a,(hl)
        inc     a                       ; a ring of 16 entries: write index + 1 mod 16
        and     15
        dec     l                       ; KQR
        cp      (hl)                    ; full (it would meet the read index): the key is dropped
        jr      z,.f
        inc     l
        ld      (hl),a
        add     a,LOW KQ
        ld      l,a                     ; HL = the entry
        in      a,(PPIC)                ; row 6, as KQSCAN selects a row (it selects its next one itself)
        and     0F0h
        or      6
        out     (PPIC),a
        in      a,(PPIB)
        rra                             ; carry = SHIFT up
        ld      a,e
        adc     a,a
        ld      (hl),a
.f:     pop     hl
        ret
        ASSERT  KQR = KQ + 16 && KQW = KQR + 1 && HIGH KQ = HIGH KQW, "KQPUT counts in L alone"
        ELSE
KQPUT:  push    hl
        ld      a,(KQW)
        ld      l,a
        inc     a                       ; a ring of 16 entries: write index + 1 mod 16
        and     15
        ld      h,a
        ld      a,(KQR)
        cp      h                       ; full (it would meet the read index): the key is dropped
        jr      z,.f
        ld      a,h
        ld      (KQW),a
        ld      h,0
        push    de
        ld      de,KQ
        add     hl,de
        pop     de
        ld      (hl),e
.f:     pop     hl
        ret
        ENDIF
ISR0END:
        ENT
        ; 8 bytes are left here with the average levels (ISR0END = 00F8h)
        ASSERT  ISR0END <= 0100h, "the page-0 interrupt reaches the engine"

; ISRUI: the frame interrupt's rest outside engine calls (page 2 is the program's):
; the key queue and the mouse buttons (port 1, PSG R#14 bits 4-5), latched for
; MSPOLL, so a short click while the program draws is not lost [MSX2 TH 5.6].
; Runs inside ISR0, which keeps AF and HL; the rest it uses is saved here.
ISRUI:  call    KQSCAN
        ld      a,15                    ; PSG R#15 bit 6 selects port 1 for R#14
        out     (PSGA),a
        in      a,(PSGR)
        ld      l,a
        and     0BFh
        out     (PSGW),a
        ld      a,14
        out     (PSGA),a
        in      a,(PSGR)
        cpl                             ; the buttons read 0 when pressed: bits 4-5 after CPL
        and     30h
        ld      h,a
        ld      a,15
        out     (PSGA),a
        ld      a,l                     ; R#15 as it was (the joystick code expects it)
        out     (PSGW),a
        ld      a,(MSLAT)
        or      h
        ld      (MSLAT),a
        pop     hl
        pop     af
        ei
        ret

;------------------------------------------------------------------------------
; The key queue. Between searches the frame interrupt scans the keyboard
; matrix and queues every key that went down (row x 8 + bit), so a press is
; never lost or merged with the next while the program draws for many frames
; (a menu, the help page), nor during the engine's short calls and ENG_INIT
; (ISR0K). During a search nothing is scanned (KQPRV keeps the state from
; before it, so a key held at its end still counts as new). KQSCAN and KQPUT
; are assembled into the page-0 block with ISR0 (they must run while page 2
; holds an engine segment).
; KGET takes the oldest key (0FFh: none) and leaves in KGSH whether SHIFT was down
; when the key went down; KQFLUSH empties the queue.
; [MSX2 Technical Handbook, ch. 5: the keyboard matrix through PPI ports A9h/AAh]
;------------------------------------------------------------------------------
        IFDEF   BARE
; The A/B build has no queue (its interrupt only counts the tick): KGET is the
; first command key that went down at the last KSCAN, as before the queue.
;   Clobbers: AF, DE, HL.
KGET:   push    hl
        push    bc
        push    de
        IF AVGLV
        ld      a,(KEYNOW+6)            ; bit 0: SHIFT, 0 = down
        ld      (KGSH),a
        ENDIF
        ld      hl,KLIST
.b:     ld      a,(hl)
        inc     hl
        cp      0FFh
        jr      z,.bx
        push    hl
        push    af
        call    KNEW
        pop     de
        pop     hl
        jr      z,.b
        ld      a,d
.bx:    pop     de
        pop     bc
        pop     hl
        ret
        ELSE
; KGET: the oldest queued key in A (0FFh: none), interrupts off while the ring's
; indices are read.
KGET:   di
        push    hl
        ld      a,(KQR)                 ; read index = write index: the queue is empty (0FFh)
        ld      hl,KQW
        cp      (hl)
        ld      a,0FFh
        jr      z,.x
        ld      a,(KQR)
        ld      l,a
        inc     a                       ; the ring's next entry, mod 16
        and     15
        ld      (KQR),a
        IF AVGLV
        ld      l,a                     ; KQPUT writes at the new index
        ENDIF
        ld      h,0
        push    de
        ld      de,KQ
        add     hl,de
        pop     de
        ld      a,(hl)
        IF AVGLV
        ld      (KGSH),a                ; bit 0: SHIFT, 0 = down
        srl     a                       ; the key code
        ENDIF
.x:     pop     hl
        ei
        ret
        ENDIF
        IF AVGLV
KGSH:   DB      1               ; the last key KGET took: bit 0 = 0 if SHIFT was down with it
        ENDIF
; KQFLUSH: empty the key queue (read index := write index).
KQFLUSH:
        di
        ld      a,(KQW)
        ld      (KQR),a                 ; read index := write index: everything typed is dropped
        ei
        ret

;------------------------------------------------------------------------------
; CPUSET: turbo R only: switch to mode A (0 Z80, 1 R800 ROM) through the BIOS's
; CHGCPU, with the main ROM in page 0 for the call.
;   Clobbers: all registers (BDOS or BIOS calls).
;------------------------------------------------------------------------------
CPUSET: ld      b,a
        ld      a,(MSXV)
        cp      3                       ; an MSX2 or MSX2+ has no CPU switch
        ret     c
        di
        call    ROMIN                   ; CHGCPU is a main-ROM entry: the ROM must be in page 0
        ld      a,b
        or      80h                     ; and the turbo LED
        call    CHGCPU
        call    GETCPU
        and     3
        ld      (CPUM),a
        di
        call    RAMIN
        ei
        ret

;------------------------------------------------------------------------------
; KSCAN: read the keyboard matrix rows 0-10 into KEYNOW, the old ones into
; KEYPRV.
;   Clobbers: AF, BC, DE, HL.
;------------------------------------------------------------------------------
KSCAN:  ld      hl,KEYNOW
        ld      de,KEYPRV
        ld      bc,11
        ldir
        ld      hl,KEYNOW
        ld      de,KLAT
        ld      b,0
.row:   di
        in      a,(PPIC)                ; rows by PPI port C as in KQSCAN; interrupts off so the
        and     0F0h                    ; interrupt's own scan cannot change the row in between
        or      b
        out     (PPIC),a
        in      a,(PPIB)
        ei
        ex      de,hl                   ; a key seen down since the last scan counts as down
        and     (hl)                    ; a key pressed and released during a long drawing still
        ld      (hl),0FFh               ; reads as down once (KLATCH noted it)
        ex      de,hl
        ld      (hl),a
        inc     hl
        inc     de
        inc     b
        ld      a,b
        cp      11
        jr      nz,.row
        ret

; KLATCH: note the keys of rows 0-8 that are down now (KLAT, 0 = seen down);
; called while the program waits for the VDP, so that a short press during a
; long drawing still reaches POLL
;   Clobbers: AF.
KLATCH: push    bc
        push    hl
        ld      hl,KLAT
        ld      b,0
.l:     di
        in      a,(PPIC)
        and     0F0h
        or      b
        out     (PPIC),a
        in      a,(PPIB)
        ei
        and     (hl)
        ld      (hl),a
        inc     hl
        inc     b
        ld      a,b
        cp      9
        jr      nz,.l
        pop     hl
        pop     bc
        ret
KLAT:   DB      0FFh, 0FFh, 0FFh, 0FFh, 0FFh, 0FFh, 0FFh, 0FFh, 0FFh, 0FFh, 0FFh

; KDOWN: Z if key A (row * 8 + bit) is up now; NZ if down. KNEW: NZ if it went
; down this frame. Uses B, C, HL (KNEW also DE).
KDOWN:  call    KBIT
        ld      a,(hl)
        cpl
        and     c
        ret
; KNEW: NZ if key A went down since the last scan (down now, up before).
KNEW:   call    KBIT
        ld      a,(hl)                  ; now: 0 = pressed
        cpl
        and     c
        ret     z
        ld      de,KEYPRV - KEYNOW
        add     hl,de
        ld      a,(hl)                  ; before: 1 = up
        and     c
        ret
; KBIT: HL = the row byte of key A in KEYNOW (A / 8), C = its bit mask (A mod
; 8).
KBIT:   ld      b,a
        rrca
        rrca
        rrca
        and     0Fh                     ; the row byte: KEYNOW + code / 8
        ld      hl,KEYNOW
        add     a,l
        ld      l,a
        jr      nc,.k1
        inc     h
.k1:    ld      a,b
        and     7
        ld      c,1                     ; C = 1 << (code AND 7): the key's bit
        ret     z
.k2:    sla     c
        dec     a
        jr      nz,.k2
        ret

;------------------------------------------------------------------------------
; PSG access [MSX2 TH 5.4]: PSGWR writes A to register E; PSGRD reads
; register E into A.
;   Clobbers: PSGWR nothing (A is saved); PSGRD AF.
;------------------------------------------------------------------------------
PSGWR:  push    af
        ld      a,e
        di
        out     (PSGA),a
        pop     af
        out     (PSGW),a
        ei
        ret
PSGRD:  ld      a,e
        di
        out     (PSGA),a
        in      a,(PSGR)
        ei
        ret

;------------------------------------------------------------------------------
; MSREAD: the MSX mouse in port 1 [MSX2 TH 5.6]: each change of pin 8 (PSG R#15 bit 4) presents the
; next nibble on R#14 bits 0-3: X high, X low, Y high, Y low; the offsets are
; the negative of the motion. Out: D = -dx, E = -dy, A = buttons (bit 0 left,
; bit 1 right; pressed = 1).
;   Clobbers: AF, BC, DE.
;------------------------------------------------------------------------------
MSREAD: di
        ld      a,15
        out     (PSGA),a
        in      a,(PSGR)
        and     0AFh                    ; port 1 (bit 6 = 0), pin 8 low (bit 4)
        ld      c,a
        call    .nib                    ; pin 8 high: X high
        ld      d,a
        call    .nib                    ; low: X low
        rlc     d
        rlc     d
        rlc     d
        rlc     d
        or      d
        ld      d,a
        call    .nib
        ld      e,a
        call    .nib
        rlc     e
        rlc     e
        rlc     e
        rlc     e
        or      e
        ld      e,a
        ld      a,14
        out     (PSGA),a
        in      a,(PSGR)                ; buttons: bits 4 and 5, low = pressed
        ei
        cpl
        rrca
        rrca
        rrca
        rrca
        and     3                       ; R#14 bits 4-5 -> buttons bits 0-1, pressed = 1
        ret
.nib:   ld      a,c                     ; toggle pin 8 and read the nibble
        xor     10h
        ld      c,a
        ld      a,15
        out     (PSGA),a
        ld      a,c
        out     (PSGW),a
        ld      b,8                     ; let the mouse present the nibble
.w:     djnz    .w
        ld      a,14
        out     (PSGA),a
        in      a,(PSGR)
        and     0Fh
        ret

;------------------------------------------------------------------------------
; JOYRD: joystick lines of port A (0 = port 1, 1 = port 2) [MSX2 TH 5.4]:
; out A, 1 = pressed: bit 0 up, 1 down, 2 left, 3 right, 4 trigger A, 5 B.
;   Clobbers: AF, B.
;------------------------------------------------------------------------------
JOYRD:  di
        ld      b,a
        ld      a,15
        out     (PSGA),a
        in      a,(PSGR)
        and     0BFh                    ; R#15 bit 6 picks the port R#14 reads: 0 port 1, 1 port 2
        bit     0,b
        jr      z,.j1
        or      40h
.j1:    out     (PSGW),a
        ld      a,14
        out     (PSGA),a
        in      a,(PSGR)
        ei
        cpl                             ; the lines read 0 when active: CPL, six lines
        and     3Fh
        ret

;------------------------------------------------------------------------------
; Sound cues on PSG channel C: CLICK a soft tick per move,
; CHKSND two short tones, MATESND a falling sequence, BEEP an error buzz. The
; envelope generator shapes each, so the CPU only starts it.
;   Clobbers: AF, B, E.
;------------------------------------------------------------------------------
SNDGO:  ; HL = tone period, A = envelope period (high byte)
        ld      b,a
        ld      a,(SOUND)
        or      a
        ret     z
        ld      e,4                     ; R#4/R#5: channel C's tone period
        ld      a,l
        call    PSGWR
        inc     e
        ld      a,h
        call    PSGWR
        ld      e,7                     ; mixer: tone C on, the rest off; port A in, B out
        ld      a,10111011b
        call    PSGWR
        ld      e,12                    ; R#12: the envelope's period (coarse), R#11 fine = 0
        ld      a,b
        call    PSGWR
        ld      e,11
        xor     a
        call    PSGWR
        ld      e,10
        ld      a,10h                   ; channel C volume from the envelope
        call    PSGWR
        ld      e,13
        xor     a                       ; shape: one decay
        jp      PSGWR
CLICK:  ld      hl,30                   ; a short high tick: tone 30, a quick decay
        ld      a,3
        jr      SNDGO
CHKSND: ld      hl,120
        ld      a,20
        jr      SNDGO
MATESND:
        ld      hl,400                  ; a low tone with a long decay for the mate
        ld      a,90
        jr      SNDGO
BEEP:   ld      hl,900                  ; a low buzz for an illegal move
        ld      a,12
        jr      SNDGO

;------------------------------------------------------------------------------
; CUE (C = 0 a move, 1 a capture, 2 check, 3 the game's end):
; on the YM2413 when MSX-MUSIC is there (FMOK, init.asm FMPROBE), else on the
; PSG (0 and 1 CLICK, 2 CHKSND, 3 MATESND). Nothing with the sound off (F4).
; The FM cues use the user voice (registers 00h-07h, set by FMPROBE): a
; percussive voice that dies away by itself with the key still on, so a cue
; only starts its notes; the next cue keys them off and on again. Only the
; game's end waits (frames between its notes, the game is over then).
; Sources: ASCII, MSX-Datapack vol. 2, part 3 (MSX-MUSIC), 3.1.2-3.1.3 and
; 3.4 (YM2413 registers 10h-38h; the write timing, table 7.22); Yamaha,
; YM2413 data sheet (1986).
;   Clobbers: AF, BC, E, HL.
;------------------------------------------------------------------------------
CUE:    ld      a,(SOUND)
        or      a
        ret     z
        IFNDEF  TMEAS                   ; (the timing test build has no room for the FM cues)
        ld      a,(FMOK)
        or      a
        jr      nz,.fm
        ENDIF
        ld      a,c
        cp      2
        jr      c,CLICK
        jr      z,CHKSND
        jr      MATESND
        IFNDEF  TMEAS
.fm:    ld      hl,FMCD                 ; the C-th cue: skip C end marks
        inc     c
.sk:    dec     c
        jr      z,.nt
.sf:    ld      a,(hl)
        inc     hl
        inc     a
        jr      nz,.sf
        jr      .sk
.nt:    ld      a,(hl)                  ; a note: wait x 16 + channel, F-number
        inc     a                       ; low, block x 2 + F-number bit 8 + key
        ret     z
        dec     a
        and     0Fh
        add     a,20h
        ld      e,a
        xor     a
        call    OPLLW                   ; key off (20h + ch)
        ld      a,e
        sub     10h
        ld      e,a
        push    hl
        inc     hl
        ld      a,(hl)
        call    OPLLW                   ; F-number low (10h + ch)
        res     4,e
        set     5,e
        inc     hl
        ld      a,(hl)
        call    OPLLW                   ; block, bit 8, key on (20h + ch)
        inc     hl
        ex      (sp),hl
        ld      a,(hl)
        pop     hl
        rrca
        rrca
        rrca
        rrca
        and     0Fh
        jr      z,.nt
        ld      b,a
.w:     ei
        halt
        djnz    .w
        jr      .nt

; OPLLW: YM2413 register E = A. After the address 12 of its clocks, after the
; data 84 (3.36 and 23.52 us, DP2 table 7.22): the loops are long enough for
; the R800 (DJNZ at 7.16 MHz) and cost the Z80 about 0.25 ms a write.
;   Clobbers: A.
OPLLW:  push    bc
        ld      c,a
        ld      a,e
        out     (OPLLA),a
        ld      b,12
        djnz    $
        ld      a,c
        out     (OPLLD),a
        ld      b,60
        djnz    $
        pop     bc
        ret

        MACRO   FMN ch, wt, fn, blk     ; one note: channel, frames to the next, F-number, block
        ASSERT  ((fn) & 0FFh) != 0FFh, "an F-number's low byte would read as the end mark"
        DB      ((wt) << 4) | (ch), (fn) & 0FFh, 10h | ((blk) << 1) | ((fn) >> 8)
        ENDM
FMCD:   FMN     0, 0, 435, 4            ; a move: E5 (660 Hz)
        DB      0FFh
        FMN     0, 0, 387, 4            ; a capture: D5 + A4 (587, 440 Hz)
        FMN     1, 0, 290, 4
        DB      0FFh
        FMN     0, 0, 326, 5            ; check: B5 + F6 (989, 1,396 Hz)
        FMN     1, 0, 460, 5
        DB      0FFh
        FMN     0, 8, 258, 5            ; the end: G5, E5, C5, C4 falling
        FMN     1, 8, 435, 4
        FMN     2, 8, 345, 4
        FMN     0, 0, 345, 3
        DB      0FFh
        ENDIF
