;==============================================================================
; engapi.asm - the program's side of the engine interface
;
; Purpose. The engine (CHESSENG.BIN at 0100h) answers only through its jump
; table at 0100h-0129h, fixed for good since 10 Dec 2026 (engine/src/api.asm).
; This file is the only place the program calls it, and it keeps a mirror of
; the engine's position in page 3 so the drawing code never reads engine RAM.
;
; The memory contract: the engine owns 0100h-7FFFh and its stack
; (7B00h-7EFFh, switched by ENG_THINK); its transposition table sits in
; mapper segments that it maps into page 2, this program's page, inside
; ENG_INIT and ENG_THINK only, and the program's page-2 segment (UISEG,
; SEGPRB) is mapped back before the iteration callback and before the call
; returns. So every engine call runs with THINKF <> 0, and the frame interrupt
; then stays in page 0 (ISR0). The callback runs with page 2 the program's,
; interrupts on, on the engine's stack: it must stay small (CBTHINK uses a few
; bytes of stack and one status-line draw; 20-24 bytes were measured).
;
; The position for drawing comes through ENG_BOARD into a mirror in page 3
; (EBSYNC: UBRD as 0x88, UPLIST, USTM; defs.asm), refreshed after every call
; that changes it (ENG_NEW, ENG_PLAY); no engine cell is read by symbol, so a
; new engine file needs no new program as long as the table holds.
;
;   ENGSTART    once, after TAKEOVR: ENG_INIT (frame rate, R800 flag, UISEG)
;   ENG_NEW     a new game from the start position
;   ENG_LEGAL   the legal moves: HL = first entry (from, to, flag, -), BC = count
;   ENG_FIND    B = from, C = to (0x88), D = promotion type or 0: HL = entry, Z found
;   ENG_PLAY    HL = an entry of the current legal list: play it as a game move
;   ENG_THINK   HL = ticks, D = 0 or 4 (4: BC = the soft limit): search; the result
;               block copied to RESB (page 3)
;   ENG_STATE   A = bit 0 in check, bit 1 no legal move, bit 2 fifty moves,
;               bit 3 threefold or insufficient material (a draw)
;   ENG_RANDOM  HL = a random entry of the legal list (the stub player, level 0)
;
; Cost to the search: on the NMS 8245 with a 1,024-node budget, 1 and 2 ticks
; per move more than a build without the interface (11 Dec 2026), all of it
; CBTHINK's thinking line.
;==============================================================================

ST_CHECK  EQU 01h
ST_NOMOVE EQU 02h
ST_FIFTY  EQU 04h
ST_REP3   EQU 08h

; the jump table (engine/src/api.asm; core.asm API_TAB)
A_INIT    EQU 0100h
A_NEW     EQU 0103h
A_SETFEN  EQU 0106h
A_LEGAL   EQU 0109h
A_PLAY    EQU 010Ch
A_TAKEBK  EQU 010Fh
A_THINK   EQU 0112h
A_STATE   EQU 0115h
A_RESULT  EQU 0118h
A_ABORT   EQU 011Bh
A_SETCB   EQU 011Eh
A_TIMER   EQU 0121h
A_BOARD   EQU 0124h             ; (appended to the table on 11 Dec 2026)
A_DATA    EQU 0127h             ; (appended on 11 Dec 2026; datload.asm)

; the result block (ENG_RESULT), copied to RESB
R_BEST    EQU 0                 ; from, to, flag
R_SCORE   EQU 3                 ; biased by 8000h
R_DEPTH   EQU 5
R_KIND    EQU 6                 ; 0 search, 1 book, 2 only move
R_NODES   EQU 7                 ; 4 bytes
R_TICKS   EQU 11
R_PVN     EQU 13
R_PV      EQU 14                ; up to 8 x (from, to, flag)
RESLEN    EQU 38

; ECALL: call the engine at HL's table entry with THINKF = 2 (page 2 may be
; foreign meanwhile); AF, BC, DE, HL pass through both ways. Clobbers what
; the engine entry clobbers (at most all registers).
ECALL:  push    af
        ld      a,2
        ld      (THINKF),a
        pop     af
        call    .jhl
        push    af
        xor     a
        ld      (THINKF),a
        pop     af
        ret
.jhl:   push    hl
        ld      hl,(ECADR)
        ex      (sp),hl
        ret
ECADR:  DW      0
        MACRO   ENGCALL adr
        push    hl
        ld      hl,adr
        ld      (ECADR),hl
        pop     hl
        call    ECALL
        ENDM

;------------------------------------------------------------------------------
; The mapper under MSX-DOS2: the engine never calls EXTBIO or any BIOS/RST
; entry (ENG_INIT runs from RAM in page 0, where RST 30h - the inter-slot
; call in the EXTBIO hook - is not the BIOS's; before 11 Dec 2026 the FS-A1ST
; stopped on the title for that reason). The program does the BIOS part itself
; while the ROM is still in page 0:
;   SEGPRE (before TAKEOVR): with the extended BIOS (HOKVLD bit 0) and its
;     mapper routines (EXTBIO D = 4, E = 2: HL = the routines' table), ALL_SEG
;     (A = 0 user, B = 0 primary mapper) up to XSEGMX times; DOS2 hands out
;     user segments only, so its own are never touched. The list: XSEGL, XSEGN.
;   ENGSTART: ENG_INIT B bit 2 with HL = XSEGL, C = XSEGN when SEGPRE got any
;     (the engine takes them as given, no probe); else without bit 2: the
;     engine's own size probe (segments 4 .. n-1), as on a plain MSX2. Measured
;     under Disk BASIC: EXTBIO D = 4 answers HL = 0 on the FS-A1ST and FS-A1GT,
;     so the probe runs there.
; Source: the engine's api.asm (ENG_INIT, SEGALL) for the calling convention
; and the ALL_SEG registers; the MSX-DOS2 documentation itself was not
; consulted for this code. The hook's RST 30h: the hook bytes F7h, slot,
; address, C9h, as read at FFCAh on the exhibit's FS-A1ST.
;------------------------------------------------------------------------------
EXTBIO  EQU 0FFCAh
HOKVLD  EQU 0FB20h
XSEGMX  EQU 28                  ; the engine takes at most 28 (its ESEGMX)
; SEGPRE - the DOS2 user segments into XSEGL/XSEGN (see above). Clobbers all
; registers (EXTBIO and ALL_SEG are called).
SEGPRE:
        IFDEF   XSEGTEST                ; test build: a fixed, unordered list, as ALL_SEG might give it
        ld      hl,.tl
        ld      de,XSEGN
        ld      bc,7
        ldir
        ret
.tl:    DB      6, 15, 13, 11, 9, 7, 5
        ENDIF
        xor     a
        ld      (XSEGN),a
        ld      h,a
        ld      l,a
        ld      (XALL+1),hl
        IFDEF   CART
        ld      a,(LDRFLG)              ; (2026.3 r4) a loader's start: no EXTBIO, the engine probes
        inc     a                       ; (fshim.asm, the loader's start)
        ret     nz
        ENDIF
        ld      a,(HOKVLD)
        rra
        ret     nc                      ; no extended BIOS
        xor     a
        ld      de,0402h
        ld      h,a
        ld      l,a
        call    EXTBIO
        ld      a,h
        or      l
        ret     z                       ; no mapper routines
        ld      (XALL+1),hl
SEGPRA: ld      a,(XSEGN)
        cp      XSEGMX
        ret     nc
        xor     a
        ld      b,a
XALL:   call    0                       ; ALL_SEG (the table's first entry)
        ret     c
        ld      hl,XSEGN
        ld      e,(hl)
        inc     (hl)
        ld      d,0
        ld      hl,XSEGL
        add     hl,de
        ld      (hl),a
        jr      SEGPRA

; ENGSTART - ENG_INIT with the frame rate, the R800 flag and the segments,
; then the tick counter (ENG_TIMER) and the callback (ENG_SETCB). Once, after
; TAKEOVR. Out: ENGOK. Clobbers all registers (engine calls).
ENGSTART:
        ld      b,0
        ld      a,(CPUM)
        inc     a
        jr      z,.s2                   ; an MSX2: no R800 paths
        ld      b,1                     ; B bit 0: R800 paths allowed (a turbo R; none in 2026.1)
.s2:    ld      a,(XSEGN)
        ld      c,a
        or      a
        jr      z,.s1                   ; no DOS2 segments: the engine probes
        set     2,b                     ; the caller's list (HL, C)
.s1:    ld      hl,XSEGL
        ld      a,(UISEG)
        ld      d,a                     ; D = the program's page-2 segment, put back by the engine
        inc     a
        jr      nz,.s3
        set     1,b                     ; no program segment found: "keep page 2", no table
.s3:    ld      a,(HZ)
        ENGCALL A_INIT
        ASSERT  ESEGN = ESEG0 + 1
        ld      (ESEG0),bc              ; the engine's answers: its first segment (C), their count (B, ESEGN),
        ld      (ENAME),hl              ; its name string (the help page), its segment list
        ld      (ESEGLP),de
        ; QSTG is the generator's stage flag: not 0, and a list of moves lacks the captures. ENG_INIT of Xaver 1 to
        ; III.1 does not set it, only a search does, and RAM is not zero after power-on (20 Dec 2026: with random RAM
        ; the first captures were refused as illegal, and the first search did not see them). Cleared here and not in
        ; the engine, so that the engine's file stays III.1's byte for byte.
        xor     a
        ld      (E_QSTG),a
        call    EBSYNC                  ; the mirror of the start position for the first drawing
        ENGCALL A_TIMER
        ld      (TIMERP),hl             ; the ISR advances the engine's tick counter directly
        IFDEF   BARE
        ld      hl,0                    ; the A/B build: no iteration callback
        ELSE
        ld      hl,CBTHINK
        ENDIF
        ENGCALL A_SETCB
        ret

;------------------------------------------------------------------------------
; CBTHINK: the engine's iteration callback (ENG_SETCB): after each completed
; iteration, IX = the result block. Page 2 is the program's, interrupts are on, the
; stack is the engine's (7B00h-7EFFh, ~600 bytes in use by the search), and
; its time counts against the move. So it draws nothing itself: the depth and
; the best move (coordinates, "e7-e5": SAN would need the legal list, i.e. the
; busy engine) are put together from glyph cells that THSTRIP rendered once
; into VRAM page 1 (y 304), by the VDP's own block copies (one HMMV clear, at
; most 7 HMMM of 12 x 16): a few hundred CPU cycles, the VDP does the rest.
; DRAWSTAT drew the word ("Thinking") before the search and left THX, the x
; where the cells go. Japanese: the word only (no room, as after the move).
; With -DSTKMEAS it paints 256 bytes below its stack pointer and keeps the
; deepest use in CBDEEP.
;   In:       IX = the result block.
;   Clobbers: AF, BC, DE, HL, IX, IY, which the engine's APIIT saves around
;             the call; the alternate set, which it does not save, is not used.
;------------------------------------------------------------------------------
TH_CW    EQU 12                 ; cell width (pixels, even: HMMM moves bytes)
TH_Y     EQU 304                ; the strip: VRAM page 1, y 304-319 (below the glide's save-under)
TH_CHARS: DB    "0123456789abcdefgh-"
TH_N     EQU $ - TH_CHARS

; CBTHINK: the engine's callback after each completed iteration: depth, best
; move and score into the thinking box (CBDRAW), as described above.
CBTHINK:
        IFDEF   STKMEAS
        ld      hl,0
        add     hl,sp
        ld      (CBSP),hl
        dec     hl
        ld      b,0
.p:     ld      (hl),0E5h
        dec     hl
        djnz    .p
        call    CBDRAW
        ld      hl,(CBSP)
        ld      de,-256
        add     hl,de                   ; the lowest painted byte
        ld      bc,0
.s:     ld      a,(hl)
        cp      0E5h
        jr      nz,.f
        inc     hl
        inc     bc
        jr      .s
.f:     ld      hl,256
        or      a
        sbc     hl,bc                   ; bytes used below the entry SP
        ld      de,(CBDEEP)
        ex      de,hl
        or      a
        sbc     hl,de
        ret     nc
        ld      (CBDEEP),de
        ret
CBSP:   DW      0
CBDEEP: DW      0
; CBDRAW: draw the thinking box from the result block at IX (the word only in
; Japanese).
CBDRAW:
        ENDIF
        call    ISJA                    ; Japanese: the word only
        ret     nz
        ld      a,(ix+R_DEPTH)          ; the result block of the completed iteration (IX)
        ld      (THDEP),a
        ld      a,(ix+R_BEST)
        ld      (THB),a
        ld      a,(ix+R_BEST+1)
        ld      (THB+1),a
        ld      a,C_DARK                ; clear from THX to the box's end; VDP commands only,
        ld      (FCOL),a                ; since the callback's time counts against the move
        ld      hl,L_PX + L_PW
        ld      de,(THX)
        or      a
        sbc     hl,de
        ld      b,h
        ld      c,l
        ex      de,hl
        ld      de,L_P_STATY
        ld      a,16
        call    FILLH
        ld      hl,(THX)
        ld      (THCX),hl
        ld      a,(THDEP)               ; the depth, 1 or 2 digits
        ld      b,0
.t:     cp      10                      ; tens by subtraction: depths are below 100 (MAXPLY 40)
        jr      c,.o
        sub     10
        inc     b
        jr      .t
.o:     ld      c,a
        ld      a,b
        or      a
        call    nz,THCELL               ; tens (B < 10: depths up to 99)
        ld      a,c
        call    THCELL
        ld      hl,(THCX)               ; the gap after the depth
        ld      de,4
        add     hl,de
        ld      (THCX),hl
        ld      a,(THB)
        call    THSQ                    ; (THSQ and THCELL keep B)
        ld      a,b                     ; a 2-digit depth: no "-" (room for "12 d7d5",
        or      a                       ; measured with -DTHTEST=12 in EN, DE)
        ld      a,18                    ; "-"
        call    z,THCELL
        ld      a,(THB+1)
        ; fall through
; THSQ: square A (0x88) as two cells (file a-h = cells 10-17, rank 1-8 = cells 1-8)
;   Clobbers: AF, C, HL, IX, IY.
THSQ:   ld      c,a
        and     7
        add     a,10
        call    THCELL
        ld      a,c
        rrca
        rrca
        rrca
        rrca
        and     7
        inc     a
; THCELL: cell A of the strip at THCX, THCX advanced (skipped past the box's end).
; Keeps C and E.
THCELL: push    bc
        push    de
        ld      l,a                     ; IX = A x 12
        ld      h,0
        add     hl,hl
        add     hl,hl
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,de
        push    hl
        pop     ix
        ld      iy,TH_Y
        ld      hl,(THCX)
        push    hl
        ld      de,TH_CW
        add     hl,de
        ld      (THCX),hl
        ld      de,L_PX + L_PW + 1
        or      a
        sbc     hl,de
        pop     hl
        jr      nc,.x                   ; past the box
        ld      de,L_P_STATY
        ld      bc,TH_CW
        ld      a,16
        call    COPYH
.x:     pop     de
        pop     bc
        ret

; ENG_NEW - a new game from the start position, the mirror refreshed. Clobbers
; all registers (engine calls).
ENG_NEW:
        IF AVGLV
        xor     a                       ; another position: the average manager starts empty (avg.asm)
        ld      (AVLV),a
        ENDIF
        ENGCALL A_NEW
        IFDEF   KPKTEST                 ; test build: a K+P v K position
        ld      hl,KPKFEN               ; instead of the start, through ENG_SETFEN, to see the
        ENGCALL A_SETFEN                ; bitbase in play through the program
        jr      EBSYNC
KPKFEN: DB      "4k3/8/4K3/4P3/8/8/8/8 w - - 0 1", 0
        ELSE
        jr      EBSYNC
        ENDIF

; EBSYNC: the engine's position into the mirror (ENG_BOARD: 64 squares a1..h8,
; then the position block) - the board back into 0x88 squares. Keeps every
; register (ENG_BOARD changes only AF, BC, DE, HL, all saved here).
EBSYNC: push    af
        push    bc
        push    de
        push    hl
        ld      de,EBBUF
        ENGCALL A_BOARD
        ld      de,UBRD
        ld      c,8                     ; ranks
.r:     ld      b,8
.f:     ld      a,(hl)
        ld      (de),a
        inc     hl
        inc     e
        djnz    .f
        ld      a,e
        add     a,8
        ld      e,a
        dec     c
        jr      nz,.r
        ld      de,UPLIST
        ld      bc,UPOSLN
        ldir
        pop     hl
        pop     de
        pop     bc
        pop     af
        ret

; ENG_LEGAL - HL = the first legal move entry, BC = the count. Clobbers all
; registers (an engine call).
ENG_LEGAL:
        ENGCALL A_LEGAL
        ret

; ENG_FIND - the legal entry for B = from, C = to, D = promotion type (0 any):
; Z and HL = the entry if found. Clobbers all registers (an engine call).
ENG_FIND:
        ld      a,b
        ld      (EFF),a
        ld      a,c
        ld      (EFT),a
        ld      a,d
        ld      (EFP),a
        call    ENG_LEGAL
.f:     ld      a,b
        or      c
        jr      z,.no
        ld      a,(EFF)
        cp      (hl)
        jr      nz,.n
        inc     hl
        ld      a,(EFT)
        cp      (hl)
        dec     hl
        jr      nz,.n
        inc     hl                      ; a promotion: the piece asked for (queen by default)
        inc     hl
        ld      a,(hl)
        dec     hl
        dec     hl
        and     7
        jr      z,.yes
        ld      e,a
        ld      a,(EFP)
        or      a
        jr      nz,.cmp
        ld      a,7
.cmp:   cp      e
        jr      z,.yes
.n:     inc     hl
        inc     hl
        inc     hl
        inc     hl
        dec     bc
        jr      .f
.yes:   xor     a
        ret
.no:    or      1
        ret
EFF:    DB      0
EFT:    DB      0
EFP:    DB      0

; ENG_PLAY - play the legal entry at HL as a game move; the mirror refreshed.
; Clobbers all registers (an engine call).
ENG_PLAY:
        ld      b,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      a,(hl)
        and     7
        ld      d,a
        ENGCALL A_PLAY
        jp      EBSYNC

; ENG_THINK: HL = the time budget (ticks); the engine switches to its own stack
; and maps its table; the frame interrupt watches SPACE (THINKF 1).
;   Clobbers: all registers (outside code is called).
ENG_THINK:
        ld      a,1
        ld      (THINKF),a
        IFDEF   ABNODE                  ; A/B test build (main.asm): a node budget, no time
        ld      de,ABNODE               ; limit, so both builds search the same nodes and the ticks
        ld      a,1                     ; used are the program's cost (flags bit 0: infinite)
        ELSE
        IF AVGLV
        ld      a,d                     ; flags: timed, book randomness on; 4: BC is the soft limit
        ld      de,0                    ; no node budget
        ELSE
        ld      de,0                    ; no node budget
        xor     a                       ; flags: timed, book randomness on
        ENDIF
        ENDIF
        call    A_THINK
        ld      de,RESB                 ; HL = the result block
        ld      bc,RESLEN
        ldir
        IF AVGLV
        jp      THKEND                  ; the key that ended the search is no new press (avg.asm)
        ELSE
        xor     a
        ld      (THINKF),a
        ret
        ENDIF

; ENG_STATE: the engine's bits (0 check, 1 mate, 2 stalemate, 3 fifty, 4
; threefold, 5 insufficient material) as the program's ST_ bits
;   Clobbers: all registers (outside code is called).
ENG_STATE:
        ENGCALL A_STATE
        ld      c,a
        and     1                       ; check
        ld      b,a
        ld      a,c
        and     06h                     ; mate or stalemate: no legal move
        jr      z,.s1
        set     1,b
.s1:    bit     3,c
        jr      z,.s2
        set     2,b
.s2:    ld      a,c
        and     30h
        jr      z,.s3
        set     3,b
.s3:    ld      a,b
        ret

; ENG_RANDOM - HL = a random entry of the legal list (level 0's player).
; Clobbers all registers (an engine call).
ENG_RANDOM:
        call    ENG_LEGAL
        call    RAND                    ; A = 0-255
        ld      e,a
.m:     ld      a,e                     ; E mod BC (BC <= 218)
        cp      c
        jr      c,.ok
        sub     c
        ld      e,a
        jr      .m
.ok:    ld      d,0
        ex      de,hl
        add     hl,hl
        add     hl,hl
        add     hl,de
        ret

; RAND: A = a pseudo-random byte (16-bit LCG, seeded by the frames and R)
;   Clobbers: AF.
RAND:   push    hl
        push    de
        ld      hl,(RSEED)
        ld      a,r
        xor     l
        ld      l,a
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,hl
        add     hl,de                   ; x 5
        ld      de,3619
        add     hl,de
        ld      (RSEED),hl
        ld      a,h
        pop     de
        pop     hl
        ret
RSEED:  DW      1234
