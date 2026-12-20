;==============================================================================
; save.asm - save and load the game, the score file, the player's name
;
; Every disk call goes through DSKCALL (disk.asm), so that a
; disk error never leaves the program; the status line names it.
;
; GAME.SAV: a 34-byte header, then the game record (3 bytes
; per ply, GTOP plies, redo included):
;   0  "CMSX", 1 (the format's version)
;   5  GPLY, GTOP, COMPS, PAUSE, OVER, LEVEL, SOUND, CLKW, CLKB (13 bytes, as in
;      the program's variables)
;   18 FLIP
;   19 the player's name (15 bytes, 00h-terminated)
; Saving builds the header in front of the record (GMHDR) and writes both in
; one piece. Loading reads the file whole into SVBUF and checks it before it
; touches the game: the header's values, the length, and every move, which must
; be the engine's own legal-move entry in the position before it (ENG_FIND, all
; three bytes). Only then is the record copied and replayed. On any failure the
; current game is replayed back into the engine and goes on unchanged.
;
; The longest game grew from 300 to 400 plies in 2026.3 (2026.3); the
; format did not change, so the version stays 1. Each program checks GTOP
; against its own record: 2026.3 loads every 2026.1 and 2026.2 file, and the
; older programs load every 2026.3 file of up to 300 plies and refuse a longer
; one as "Bad save file" (GTOP > 300, and the file is longer than their
; buffer), without touching the game. A new version number would have locked
; the older programs out of the short files too.
;
; The score file (CalcSim Chess C64 LEO II's rules for it: one file per game, no append,
; every error leaves the game usable): at the game's end SCSAVE writes
; SCOREnnn.PGN, nnn one above the highest number on the disk, as the PGN export
; plus the statistics block, the level and the seconds per side as extra tags.
; Once per game (SCDONE).
;==============================================================================

; SVHL (the header's length), GMHDR, SVBUF: defs.asm
        ASSERT  CLKB + 2 - GPLY = 13, "GAME.SAV: GPLY .. CLKB must stay one block"

SVNAM:  DB      "GAME    SAV"
SVMAG:  DB      "CMSX", 1
SVLEN:  DW      0               ; GMLOAD: the bytes read

; MUL3: HL = 3 x HL
;   Clobbers: F, DE, HL.
MUL3:   ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,de
        ret

;------------------------------------------------------------------------------
; GMSAVE: the game to GAME.SAV. Out: A = DK_*
;   Clobbers: all registers (outside code is called).
;------------------------------------------------------------------------------
GMSAVE: ld      hl,SVMAG                ; the header is built in GMHDR, right in front of the
        ld      de,GMHDR                ; record (defs.asm): the file is written in one piece
        ld      bc,5
        ldir
        ld      hl,GPLY                 ; GPLY .. CLKB, 13 bytes in the order of the variables
        ld      bc,13
        ldir
        ld      a,(FLIP)
        ld      (de),a
        inc     de
        ld      hl,PNAME
        ld      bc,15
        ldir
        ASSERT  GMREC = GMHDR + SVHL
        ld      hl,(GTOP)               ; the file: the header and the record with its redo part
        call    MUL3                    ; behind it, SVHL + 3 x GTOP bytes
        ld      bc,SVHL
        add     hl,bc
        push    hl
        ld      b,h
        ld      c,l
        ld      hl,SVNAM
        ld      de,GMHDR
        call    DKCREAT                 ; DKCREAT checks the room first (disk.asm)
        pop     hl
        jp      nz,DKEND
        call    DKWRITE
        jp      DKFIN

;------------------------------------------------------------------------------
; GMLOAD: GAME.SAV checked, then played into the engine. Out: A = DK_* (DK_NOF:
; no file, DK_BAD: not a valid saved game); on DK_OK the game is the loaded one,
; the computer waits (PAUSE) until a move or F1.
;------------------------------------------------------------------------------
GMLOAD: ld      hl,SVNAM
        call    DKNAME
        ld      de,FCB
        ld      c,0Fh                   ; open
        call    DSKCALL
        or      a
        jr      z,.op
        ld      a,(DKHIT)
        or      a
        ld      a,DK_NOF
        jp      z,DKEND
.phys:  call    DKKINDA                 ; the physical error's kind
        jp      DKEND
.op:    ld      de,SVBUF
        call    DKRND
        ld      hl,SVBSZ                ; at most the buffer: a longer file is no saved game
        ld      de,FCB
        ld      c,27h                   ; random block read
        call    DSKCALL
        ld      a,(DKHIT)
        or      a
        jr      nz,.phys
        ld      hl,(DKHL)               ; the bytes read
        ld      (SVLEN),hl
        ld      de,FCB
        ld      c,10h                   ; close
        call    DSKCALL
        call    DSKDONE
        ; the header
        ld      hl,SVBUF
        ld      de,SVMAG
        ld      b,5
.m:     ld      a,(de)                  ; the magic and the version: "CMSX", 1
        cp      (hl)
        jp      nz,.bad
        inc     hl
        inc     de
        djnz    .m
        ld      hl,(SVBUF+7)            ; GTOP <= MAXGP
        ld      de,MAXGP + 1
        or      a
        sbc     hl,de
        jp      nc,.bad
        ld      hl,(SVBUF+7)            ; GPLY <= GTOP
        ld      de,(SVBUF+5)
        or      a
        sbc     hl,de
        jp      c,.bad
        ld      hl,(SVBUF+7)            ; the length: header + 3 x GTOP
        call    MUL3
        ld      de,SVHL
        add     hl,de
        ld      de,(SVLEN)
        or      a
        sbc     hl,de
        jp      nz,.bad
        ld      a,(SVBUF+9)             ; every header value is range-checked: a damaged or
        or      a                       ; foreign file must never reach the game's variables
        jr      z,.cm
        cp      8
        jr      z,.cm
        inc     a
        jp      nz,.bad
.cm:    ld      a,(SVBUF+12)            ; LEVEL 1-6
        dec     a
        cp      6
        jp      nc,.bad
        ld      a,(SVBUF+13)            ; SOUND, FLIP: 0 or 1
        ld      b,a
        ld      a,(SVBUF+18)
        or      b
        cp      2
        jp      nc,.bad
        xor     a                       ; the name ends in the field
        ld      (SVBUF + SVHL - 1),a
        ; the moves: each the engine's own entry in its position
        call    ENG_NEW                 ; every move is checked by the engine in the position it
        ld      hl,SVBUF + SVHL         ; is played from: a file cannot inject an illegal move
        ld      bc,(SVBUF+7)
.v:     ld      a,b
        or      c
        jr      z,.good
        push    bc
        push    hl
        ld      b,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      a,(hl)
        and     7
        ld      d,a
        call    ENG_FIND                ; Z: HL = the entry
        pop     de
        jr      nz,.badv
        push    hl
        ld      b,3
.e:     ld      a,(de)                  ; all three bytes equal: the flag too (promotion piece)
        cp      (hl)
        jr      nz,.ne
        inc     hl
        inc     de
        djnz    .e
.ne:    pop     hl
        jr      nz,.badv
        push    de
        call    ENG_PLAY
        pop     hl
        pop     bc
        dec     bc
        jr      .v
.badv:  pop     bc
        ld      hl,(GPLY)               ; the game being played goes back into the engine as if
        call    REPLAY                  ; nothing had been tried
.bad:   ld      a,DK_BAD
        ret
.good:  ld      hl,SVBUF+5
        ld      de,GPLY
        ld      bc,13
        ldir
        ld      a,(hl)
        ld      (FLIP),a
        inc     hl
        ld      de,PNAME
        ld      bc,15
        ldir
        ld      hl,(GTOP)
        call    MUL3
        ld      b,h
        ld      c,l
        ld      hl,SVBUF + SVHL
        ld      de,GMREC
        ld      a,b
        or      c
        jr      z,.r                    ; an empty record: no LDIR (BC = 0 would copy 64 KB)
        ldir
.r:     call    STCLR
        ld      hl,(GPLY)
        call    REPLAY
        ld      a,1
        ld      (PAUSE),a               ; the loaded position waits for the player
        ld      a,(OVER)                ; a finished game: its score file is not written again
        ld      (SCDONE),a
        xor     a
        ret

;------------------------------------------------------------------------------
; SCSAVE: the score file at the game's end (once per game). Out: the status
; line says how it went.
;   Clobbers: all registers (outside code is called).
;------------------------------------------------------------------------------
SCSAVE: ld      a,1
        ld      (SCDONE),a
        ld      a,S_SAVING
        ld      (STATID),a
        call    DRAWSTAT
        call    PGNPRE
        ld      hl,SCPAT                ; SCORE???.PGN: the highest number
        call    DKNAME
        ld      de,DKBUF                ; (each directory entry found comes here)
        ld      c,1Ah                   ; the DTA: each directory entry found arrives here
        call    DSKCALL
        ld      hl,0
        ld      (SCNUM),hl
        ld      c,11h                   ; search first
.s:     ld      de,FCB
        call    DSKCALL
        or      a
        jr      nz,.e
        ld      hl,DKBUF+6              ; a name like SCORE012: three digits or not a score file
        call    DIG3
        jr      c,.nx
        ld      de,(SCNUM)
        push    hl
        or      a                       ; keep the highest number found
        sbc     hl,de
        pop     hl
        jr      c,.nx
        ld      (SCNUM),hl
.nx:    ld      c,12h                   ; search next
        jr      .s
.e:     ld      a,(DKHIT)
        or      a
        jr      z,.new
        call    DKKINDA
        call    DKEND
        jr      .msg
.new:   ld      hl,(SCNUM)
        ld      de,999
        or      a
        sbc     hl,de
        ld      a,DK_FULL               ; SCORE999 is there: no number left
        jp      nc,.end
        ld      hl,(SCNUM)              ; the name: 1000 + n as text, its last three digits
        ld      de,1001                 ; 1001 + n: DEC16 gives four digits, the last three are
        add     hl,de                   ; the number with its leading zeros
        ld      de,STRB
        call    DEC16
        ld      hl,SCPAT
        ld      de,SCNAMB
        ld      bc,11
        ldir
        ld      hl,STRB+1
        ld      de,SCNAMB+5
        ld      bc,3
        ldir
        ld      hl,SCNAMB
        ld      a,1
        call    PGNWRT
        jr      .msg
.end:   call    DKEND
.msg:   ld      b,S_SCSAVED
        jp      MHDISK
SCPAT:  DB      "SCORE???PGN"

; DIG3: HL = the three decimal digits at HL; CY = not three digits
;   Clobbers: AF, B, DE, HL.
DIG3:   ld      de,0
        ld      b,3
.d:     ld      a,(hl)
        sub     '0'
        cp      10
        ccf                             ; CY: not a digit
        ret     c
        push    hl
        ld      h,d
        ld      l,e
        add     hl,hl                   ; DE = DE x 10 + the digit
        add     hl,hl
        add     hl,de
        add     hl,hl
        ld      e,a
        ld      d,0
        add     hl,de
        ex      de,hl
        pop     hl
        inc     hl
        djnz    .d
        ex      de,hl
        or      a
        ret

;------------------------------------------------------------------------------
; NAMEIN: the player's name in the status line (Game menu): letters, digits,
; space, "-" and "."; SHIFT for capitals; BS deletes, RETURN keeps, ESC keeps
; the old name. Up to 14 characters. The keyboard matrix's letters and digits
; sit at the same places on the international and the Japanese layouts.[^1]
;
; [^1]: ASCII Corporation, *MSX2 Technical Handbook* (Tokyo: ASCII, 1987),
;       ch. 5, the keyboard matrix.
;------------------------------------------------------------------------------
NAMEIN: ld      hl,PNAME
        ld      de,NAMOLD
        ld      bc,15
        ldir
        call    KQFLUSH
.d:     call    NAMDRW
.w:     halt
        call    KGET
        cp      0FFh
        jr      z,.w
        cp      K_RET
        jr      z,.x
        cp      K_ESC
        jr      z,.esc
        ld      hl,PNAME                ; HL = the name's end, B = its length
        ld      b,0
.l:     ld      c,a
        ld      a,(hl)
        or      a
        ld      a,c
        jr      z,.l1
        inc     hl
        inc     b
        jr      .l
.l1:    cp      K_BS
        jr      z,.bs
        push    hl
        call    KCHAR
        pop     hl
        or      a
        jr      z,.w
        ld      c,a
        ld      a,b
        cp      14
        jr      nc,.w
        ld      (hl),c
        inc     hl
        ld      (hl),0
        jr      .d
.bs:    ld      a,b
        or      a
        jr      z,.w
        dec     hl
        ld      (hl),0
        jr      .d
.esc:   ld      hl,NAMOLD
        ld      de,PNAME
        ld      bc,15
        ldir
.x:     call    SETSTAT
        jp      DRAWSTAT
; NAMDRW: "Name: <name>_" in the status line ("<name>_" when that is too wide)
;   Clobbers: AF, BC, DE, HL, IX.
NAMDRW: ld      hl,L_PW
        ld      a,16
        ld      d,C_WHITE
        ld      e,C_DARK
        call    TBOX
        ld      a,4
        call    TPAD
        ld      hl,PNAME                ; the label only while label, name and cursor
        call    TWIDTH                  ; fit the line (a 14-character name alone does)
        push    de
        ld      a,S_NAMEQ
        call    GETSTR
        call    TWIDTH
        ex      de,hl                   ; HL = the label's width, DE = the label
        pop     bc
        add     hl,bc
        ld      bc,4 + 6 + 10 + 4
        add     hl,bc
        ld      bc,L_PW
        or      a
        sbc     hl,bc
        jr      nc,.nl
        ex      de,hl
        call    TSTR
        ld      a,6
        call    TPAD
.nl:    ld      hl,PNAME
        call    TSTR
        ld      hl,NAMCUR
        call    TSTR
        ld      bc,L_PX
        ld      de,L_P_STATY
        jp      TSHOW
NAMCUR: DB      "_", 0

; KCHAR: A = the character of key A (matrix row x 8 + bit), 0 = none
;   Clobbers: AF, C, DE, HL.
KCHAR:  cp      K_SPACE
        ld      c,' '
        jr      z,.c
        cp      6*8
        ld      c,0
        jr      nc,.c
        ld      e,a
        ld      d,0
        ld      hl,KCTAB
        add     hl,de
        ld      c,(hl)
        ld      a,c
        cp      'a'
        jr      c,.c
        IF AVGLV
        ld      a,(KGSH)                ; SHIFT down with the key (bit 0 = 0): a capital
        ELSE
        ld      a,(KQPRV+6)             ; SHIFT down (row 6 bit 0 = 0): a capital
        ENDIF
        rra
        jr      c,.c
        res     5,c
.c:     ld      a,c
        ret
KCTAB:  DB      "01234567"
        DB      "89-", 0, 0, 0, 0, 0
        DB      0, 0, 0, ".", 0, 0, "ab"
        DB      "cdefghij"
        DB      "klmnopqr"
        DB      "stuvwxyz"
