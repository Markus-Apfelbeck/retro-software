;==============================================================================
; avg.asm - the average-time levels (calcsim: the levels' seconds are an average, not a limit)
;
; The rule is CalcSim Chess C64's average manager (LEO V's FAVG), as the ZX Spectrum program's AVG levels use it. A
; level's A ticks are what a move may take on average. BANK gathers the time the moves have saved against A (negative:
; overdrawn) and lends it back an eighth at a time:
;   soft = A + BANK / 8, held to 3/8 A .. 13/8 A. The engine stops between iterations at half of it when the last
;          iteration confirmed its move and score, else at all of it (ENG_THINK flag bit 2, the engine's FSOFT);
;   hard = min(2 A, 9/4 soft, ASLK + L - 12), at least 1: the limit that aborts an iteration. L = A + A/16, and ASLK
;          gathers L minus the time used, so a game's total stays below L a move. 36 ticks stand in for a third term
;          below zero.
; A move that was searched (R_KIND 0) is booked after it; a book move or an only move is not. The engine reads the
; clock every 32 or 64 nodes, so a move can pass its hard limit by the time between two readings.
; The accounts start empty with a new game, a loaded game, a move taken back or replayed (ENG_NEW clears AVLV) and
; after a change of the level (AVLV is the level they belong to). The hint keeps its fixed limit, half the level's A,
; and leaves them alone.
;
; Where it runs. The resident part has no byte left, so this code lies in page 3 behind the board mirror's scratch
; (SCR3END, defs.asm). C000h-CFFFh is the files' read buffer until DATLOAD has ended, so AVPUT keeps the code in
; VRAM page 0 behind the sprite tables (AVVRAM) from VDPINIT on, and main.asm copies it to its place after DATLOAD.
; It runs once before and once after a move, never during the search.
;
; -DAVGLV=0 (build.sh: AVGLV=0) leaves all of it out: the levels are limits again, as up to 2026.6, byte for byte.
;==============================================================================
AVSRC:
        DISP    AVCODE
; seconds per move of levels 1-6 (index 0 is the stub player)
LEVSEC: DB      0, 1, 2, 5, 10, 30, 60

; LVTICKS: HL = seconds of the level x frames per second, D = 0 (ENG_THINK: a fixed limit)
;   Clobbers: AF, B, DE, HL.
LVTICKS:
        ld      a,(LEVEL)
        ld      hl,LEVSEC
        add     a,l                     ; (the table does not cross a page: the ASSERT below)
        ld      l,a
        ld      e,(hl)
        ld      d,0
        ld      a,(HZ)                  ; ticks = seconds x frames per second (50 or 60): the
        ld      hl,0
        ld      b,a
.l:     add     hl,de                   ; engine's clock is the program's frame interrupt
        djnz    .l
        ret

; AVGLIM: the limits of the computer's next move: HL = hard, BC = soft, D = 4 (ENG_THINK's flags: the soft stop)
;   Clobbers: AF, E.
AVGLIM:
        IF XNET
        call    LVTSET
        call    DECLEV                  ; (decide.asm) a little more, for what decided games leave
        ELSE
        call    LVTICKS
        ENDIF
        ld      (AVT),hl
        ld      a,(LEVEL)
        ld      hl,AVLV
        cp      (hl)
        jr      z,.same
        ld      (hl),a                  ; another level, or a new position (AVLV 0): empty accounts
        ld      hl,0
        ld      (BANK),hl
        ld      (ASLK),hl
        IF XNET
        ld      a,h
        ld      (AVST),a
        ENDIF
.same:  ld      hl,(BANK)               ; soft = A + BANK / 8
        sra     h
        rr      l
        call    AVQ                     ; / 8 with the sign: one arithmetic step, then two more
        ld      de,(AVT)
        add     hl,de
        push    hl
        ld      h,d                     ; 3/8 A
        ld      l,e
        add     hl,hl
        add     hl,de
        push    hl                      ; (3 A)
        call    AVE
        pop     bc
        pop     de                      ; DE = A + BANK / 8, HL = 3/8 A
        bit     7,d                     ; below zero: below 3/8 A as well
        call    z,UMAX
        push    hl
        ld      h,b                     ; 13/8 A = (4 x 3 A + A) / 8; 13 A is at most 46,800
        ld      l,c
        add     hl,hl
        add     hl,hl
        ld      de,(AVT)
        add     hl,de
        call    AVE
        pop     de
        call    UMIN
        IF XNET
        call    DECSOFT                 ; a quarter of the level in a decided game
        ENDIF
        ld      b,h                     ; BC = soft
        ld      c,l
        add     hl,hl                   ; 9/4 of it
        push    hl
        ld      h,b
        ld      l,c
        call    AVQ
        pop     de
        add     hl,de
        ex      de,hl
        ld      hl,(AVT)                ; 2 A
        add     hl,hl
        call    UMIN
        push    hl
        call    AVL                     ; ASLK + L - 12
        ld      hl,(ASLK)
        add     hl,de
        ld      de,-12
        add     hl,de
        bit     7,h
        jr      z,.pos
        ld      hl,36
.pos:   pop     de
        call    UMIN
        ld      a,h
        or      l
        jr      nz,.one
        inc     hl
.one:   ld      d,4
        ret

; AVGAFT: after the computer's search: a searched move's time into the accounts, then the statistics (STACC)
;   Clobbers: AF, BC, DE, HL.
AVGAFT: ld      a,(RESB+R_KIND)
        or      a
        jr      nz,.st
        ld      hl,(BANK)               ; BANK += A - used, held to -16,384 .. 16,383
        ld      de,(AVT)
        call    .book
        ld      (BANK),hl
        call    AVL                     ; ASLK += L - used, the same bounds
        ld      hl,(ASLK)
        call    .book
        ld      (ASLK),hl
        IF XNET
        call    DECAFT                  ; the value: is the game decided?
        ENDIF
.st:    jp      STACC
.book:  add     hl,de                   ; HL + DE - used: no overflow, |HL| <= 16,384 and DE <= 3,825
        ld      de,(TICKSL)
        or      a
        sbc     hl,de
        ld      a,h                     ; in range when H + 40h has bit 7 clear
        add     a,40h
        ret     p
        bit     7,h
        ld      hl,3FFFh
        ret     z
        ld      hl,0C000h
        ret

; AVL: DE = L = A + A / 16. Clobbers AF, HL.
AVL:    ld      hl,(AVT)
        ld      d,h
        ld      e,l
        call    AVE
        srl     h
        rr      l
        add     hl,de
        ex      de,hl
        ret
; AVE: HL / 8, unsigned. AVQ: HL / 4, signed (a value below 32,768 unsigned).
AVE:    srl     h
        rr      l
AVQ:    sra     h
        rr      l
        sra     h
        rr      l
        ret
; UMIN, UMAX: HL = the smaller or the larger of HL and DE, unsigned. Clobber F, DE.
UMIN:   or      a
        sbc     hl,de
        add     hl,de
        ret     c
        ex      de,hl
        ret
UMAX:   or      a
        sbc     hl,de
        add     hl,de
        ret     nc
        ex      de,hl
        ret

; THKEND: the end of ENG_THINK, before the frame interrupt scans the keys again. Only SPACE ends a search (ISR0), and
; during one the matrix KQPRV is not updated: a SPACE still down would count as a new press and pick up the piece under
; the cursor. So SPACE is noted as down here. The next scan sees no press in a key still held, and notes its release.
;   Clobbers: AF, HL.
THKEND: ld      hl,KQPRV + 8            ; row 8 bit 0: SPACE, 0 = down
        res     0,(hl)
        xor     a
        ld      (THINKF),a
        ret

; STEPFWD: FORWARD's move: the record's next ply (HL = the ply count after it) played on the position that is there.
; REPLAY would play the whole game again: 0.18 s a ply on the Z80. The accounts start empty, as after a replay.
;   Clobbers: all registers (outside code is called).
STEPFWD:
        ld      (RPN),hl
        xor     a
        ld      (AVLV),a
        ld      (STATSV),a              ; back to the move list
        jp      REPLAY.r
AVEND:
        ENT
AVLEN   EQU     AVEND - AVCODE
        ASSERT  AVEND <= 0D000h, "the average-time code reaches the program's variables"
        ASSERT  HIGH AVCODE = 0CEh, "main.asm copies from AVCODE until bit 4 of the high byte is set (D000h)"
        ASSERT  HIGH LEVSEC = HIGH (LEVSEC + 6)

        IF XAVERIV
        INCLUDE "datload.asm"           ; the loader of the data files waits behind this code in VRAM (DLVRAM)
        ENDIF

; AVPUT: the code into VRAM page 0, behind the sprite attributes (init-only, from VDPINIT)
;   Clobbers: AF, B, C, DE, HL.
AVPUT:  ld      hl,AVVRAM
        call    VWADDR
        ld      hl,AVSRC
        IF XAVERIV
        ld      de,AVLEN + DLLEN + XTLEN
        ELSE
        ld      de,AVLEN
        ENDIF
.c:     ld      a,(hl)
        out     (VDPD),a
        inc     hl
        dec     de
        ld      a,d
        or      e
        jr      nz,.c
        ret
