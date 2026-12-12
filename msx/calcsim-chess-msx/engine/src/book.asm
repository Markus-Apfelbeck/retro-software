;==============================================================================
; book.asm - the opening book, read from a memory-mapper segment
;
; History. The book came to the MSX engine on 11 Dec 2026, CHESS64-2026's disk
; book byte for byte (1,514 bytes: BOOK.BIN on the play disk). Its lines are
; taken from the ECO list of lichess-org/chess-openings (CC0-1.0, commit
; 48a8c0e7), chosen and shaped for CHESS64 with a black-box evaluator; the
; book's data is in this repository as engine/data/book.bin. The walker below
; was then checked move for move against the 6510's: on the real books (564
; line prefixes, each at 19 clock values) and on a synthetic stress book (277
; prefixes at 37 clock values), on the Z80 and on the R800.
;
; Why a mapper segment. The engine's 32 KB (0100h-7FFFh) were full; an MSX2
; has memory-mapped RAM in 16 KB segments, of which the engine borrows the
; free ones. The book shares the second K+P v K bitbase segment and is paged
; into 8000h-BFFFh only while BOOK runs; TTMAP puts the transposition table's
; segment back afterwards.
;
; Layout. The books are CHESS64-2026's FBOOK2 books: BOOKW when White is to move,
; BOOKB when Black is. A book is a list of lines from the start position,
; front-coded: a byte k (plies shared with the line before), the line's further
; moves as (from, to) 0x88 bytes, FFh; FEh ends the book. A from byte with bit 3
; set (08h, a bit 0x88 squares never use) is a path-only move: it is matched
; against the game but never offered.
;
; The file (engine/data/book.bin, BOOK.BIN on the disk, at most 4 KB) lies at
; BKBASE = B000h in the second KPK segment (ESEGL[ETTN + 1]), after kpk-d.bin's
; 12,288 bytes: the program loads it there through ENG_DATA id 3 (api.asm). Header: "FBK2", the
; offset of BOOKW, the offset of BOOKB (words, from BKBASE).
;
; The walk is the 6510's (engine.a BOOK under FBOOK2), so that the same game
; and the same clock byte give the same book move: every line whose first
; NPLY moves are the game's (GAME, 3 bytes a ply) and which is longer than the
; game offers its next move unless that move is path-only; the first 16 such
; offers are kept in CAND (a move offered by several lines is kept once per
; line, which weights it); the pick is TIMER's low byte mod NCAND; the pick
; must be in the legal root list (RMLO..RMHI), else no book move. Only for the
; first 40 plies and only for a game from the start position (BOOKOK).
;
; Two guards the 6510 does not need (its books are in the program image; this
; one comes from a disk file): a shared-ply count of 40 or more, a line over
; 40 plies, or a walk past the segment's end (C000h) ends the walk as if the
; book ended there.
;
; The gates never load a book (BKLD = 0 in the harness's zeroed RAM), so they
; stay node-identical.
;==============================================================================

BKMAXP  EQU 40                          ; the 6510 walker's limits: 40 plies of game, 40 a line

;------------------------------------------------------------------------------
; BOOK - a move from the opening book, if the game is still in it
;
;   In:       called by THINK after the root move list RMLO..RMHI is built;
;             BKLD (the file loaded and checked), BOOKOK (a game from the start
;             position), NPLY, GAME, STM, TIMER.
;   Out:      NZ: a book move in RBEST, RKIND = 1. Z: no book move.
;   Pages:    the book's segment in page 2 during the walk; the table's segment
;             (TTMAP) back before the pick.
;   Clobbers: AF, BC, DE, HL.
;   Cycles:   proportional to the book's size: every line is unpacked and
;             compared, so a call walks all of BOOKW or BOOKB once. It runs
;             once per move, and only in the first 40 plies, outside the
;             search's time-critical path.
;------------------------------------------------------------------------------
BOOK:   ld      a,(BKLD)                ; the file loaded and checked (ENG_DATA)?
        or      a
        ret     z
        ld      a,(BOOKOK)              ; a game from the start position?
        or      a
        ret     z
        ld      hl,(NPLY)               ; the first 40 plies only
        ld      a,h
        or      a
        jp      nz,.no
        ld      a,l
        cp      BKMAXP
        jp      nc,.no
        ld      (BKNP),a                ; BKNP = the game's plies
        xor     a
        ld      (NCAND),a
        ld      a,(BKSEG)
        out     (0FEh),a                ; the book's segment in page 2
        ld      hl,(BKBASE+4)           ; BOOKW's offset (White to move)
        ld      a,(STM)
        or      a
        jr      z,.b0
        ld      hl,(BKBASE+6)           ; BOOKB's offset (Black to move)
.b0:    ld      de,BKBASE
        add     hl,de                   ; HL = the first line

; one line: unpack it into LBUF (the shared plies stay from the line before)
.line:  ld      a,h                     ; past the segment's end: a corrupt file
        cp      0C0h
        jr      nc,.end
        ld      a,(hl)                  ; k, or FEh at the book's end
        inc     hl
        cp      0FEh
        jr      z,.end
        cp      BKMAXP                  ; k >= 40: a corrupt file
        jr      nc,.end
        add     a,a                     ; E = LBUF + 2 k: the line's new moves go
        add     a,LBUF & 0FFh           ; after the shared ones
        ld      e,a
        ld      d,LBUF >> 8
.unp:   ld      a,(hl)                  ; from, or FFh at the line's end
        inc     hl
        cp      0FFh
        jr      z,.lend
        ld      (de),a
        inc     e
        ld      a,(hl)                  ; to
        inc     hl
        ld      (de),a
        inc     e
        ld      a,e                     ; more than 40 plies: a corrupt file
        cp      (LBUF & 0FFh) + 2 * BKMAXP + 1
        jr      c,.unp
        jr      .end
.lend:  ld      a,(BKNP)                ; the line must be longer than the game:
        add     a,a                     ; LBUF + 2 NPLY < E
        add     a,LBUF & 0FFh
        cp      e
        jr      nc,.line

; compare the line's first NPLY moves with the game's (squares AND 77h, as the
; 6510: the path-only mark does not take part)
        push    hl
        ld      hl,GAME
        ld      de,LBUF
        ld      a,(BKNP)
        or      a
        jr      z,.next                 ; the empty game: every line matches
        ld      b,a
.cmp:   ld      a,(de)                  ; from
        and     77h
        cp      (hl)
        jr      nz,.skip
        inc     e
        inc     hl
        ld      a,(de)                  ; to
        and     77h
        cp      (hl)
        jr      nz,.skip
        inc     e
        inc     hl                      ; GAME: from, to, flag
        inc     hl
        djnz    .cmp

; the line's next move (at DE): an offer unless path-only, at most 16 kept
.next:  ld      a,(de)
        bit     3,a
        jr      nz,.skip                ; path-only: matched, never offered
        and     77h
        ld      c,a                     ; C = from
        inc     e
        ld      a,(de)
        and     77h
        ld      b,a                     ; B = to
        ld      a,(NCAND)
        cp      16
        jr      nc,.skip
        inc     a
        ld      (NCAND),a
        add     a,a                     ; CAND + 2 (NCAND - 1)
        add     a,(CAND & 0FFh) - 2
        ld      l,a
        ld      h,CAND >> 8
        ld      (hl),c
        inc     l
        ld      (hl),b
.skip:  pop     hl
        jr      .line

; the walk is over: the table's segment back, then the pick
.end:   call    TTMAP
        ld      a,(NCAND)
        or      a
        ret     z                       ; no offer
        ld      c,a
        ld      a,(TIMER)               ; the clock's low byte mod NCAND
.mod:   cp      c
        jr      c,.m1
        sub     c
        jr      .mod
.m1:    add     a,a
        add     a,CAND & 0FFh
        ld      e,a
        ld      d,CAND >> 8             ; DE = the pick (from, to)
        ld      hl,(RMLO)
.r1:    push    hl                      ; the end of the root list: not legal
        ld      bc,(RMHI)
        or      a
        sbc     hl,bc
        pop     hl
        jr      z,.no
        ld      a,(de)
        cp      (hl)
        jr      nz,.r2
        inc     hl
        inc     e
        ld      a,(de)
        dec     e
        cp      (hl)
        dec     hl
        jr      z,.hit
.r2:    inc     hl                      ; the next entry (4 bytes)
        inc     hl
        inc     hl
        inc     hl
        jr      .r1
.hit:   call    SETBST                  ; HL = the root entry
        ld      a,1
        ld      (RKIND),a
        or      a                       ; NZ
        ret
.no:    xor     a                       ; Z
        ret
