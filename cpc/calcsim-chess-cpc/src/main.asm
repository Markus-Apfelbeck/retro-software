; main.asm - CalcSim Chess CPC: the program around Xaver on the Amstrad and Schneider CPC 6128.
;
; Memory. The second 64 KB can be shown at 4000h-7FFFh alone, one bank of 16 KB at a time, so what the engine pages lies there and nothing
; that has to stay: the engine is the Spectrum 128K's with its addresses 8000h lower (xaver/engine/src/core.asm, CPC).
;   0000-003F  the firmware's restarts; 0038h, the interrupt, goes through TICK while the engine works
;   0100-3FFF  the engine's code and tables
;   4000-7FFF  the engine's RAM; over it, for moments, bank 4 or 5 (the network), 6 (the table of positions), 7 (kept values)
;   8080-80FF  the engine's small stack and cells that no bank may cover
;   8100-9FFF  this program, its pieces, its cells and the list of moves
;   9E00-A5FF  the buffer while files are read, before the first game
;   A600-BFFF  AMSDOS, the firmware and its stack
;   C000-FFFF  the screen, mode 1
; Keys, text, inks and files go through the firmware's published entries: SOFT968, The Amstrad 6128 Firmware manual (the numbers below).
        DEVICE  NOSLOT64K
        INCLUDE "gen/engine.inc"        ; API_TAB, TIMER

KMREAD  EQU     0BB09h                  ; KM READ CHAR: CY, A = a character, if one waits
KMTRANS EQU     0BB27h                  ; KM SET TRANSLATE: the key A without SHIFT or CTRL gives the character B
CLOCKAT EQU     0C000h + 6 * 80 + 2 * 33 ; the hours' place, row 7
KMDELAY EQU     0BB3Fh                  ; KM SET DELAY: H = the wait before a held key repeats, L = between repeats, in fiftieths of a second
KMREPT  EQU     0BB39h                  ; KM SET REPEAT: B = 0FFh: the key A repeats when held
TXTOUT  EQU     0BB5Ah                  ; TXT OUTPUT
TXTMAT  EQU     0BBA8h                  ; TXT SET MATRIX
TXTTAB  EQU     0BBABh                  ; TXT SET M TABLE: DE = the first character, HL = where the matrices go
SCRMODE EQU     0BC0Eh                  ; SCR SET MODE
SCRINK  EQU     0BC32h                  ; SCR SET INK: A = ink, B, C = its two colours
SCRBORD EQU     0BC38h                  ; SCR SET BORDER
CASOPEN EQU     0BC77h                  ; CAS IN OPEN
CASCLOS EQU     0BC7Ah                  ; CAS IN CLOSE
CASREAD EQU     0BC83h                  ; CAS IN DIRECT
INITBK  EQU     0BCCEh                  ; KL INIT BACK
FRAME   EQU     0BD19h                  ; MC WAIT FLYBACK
ROMSEL  EQU     0B90Fh                  ; KL ROM SELECT: C = a ROM; back: C, B = the one before and its state
ROMDES  EQU     0B918h                  ; KL ROM DESELECT: C, B from ROMSEL
KEPT    EQU     5000h                   ; bank 7: 2,048 values and their keys (xaver/engine/src/ncache.asm, NCTAB)
KEPTLEN EQU     5 * 800h
KLTIME  EQU     0BD0Dh                  ; KL TIME PLEASE: DEHL = the firmware's clock, 300 a second
KLSET   EQU     0BD10h                  ; KL TIME SET
KMSCAN  EQU     0BDF4h                  ; KM SCAN KEYS
RST38   EQU     0038h
BUFFER  EQU     9E00h

        MACRO   API N                   ; an engine call: every register goes in and comes out as the engine leaves it
        call    ENTER
        call    API_TAB + 3 * N
        call    LEAVE
        ENDM
        MACRO   SAY WHAT
        ld      hl,WHAT
        call    PHRASE
        ENDM

        ORG     8100h
        IFNDEF FROMROM
        DEFINE  FROMROM 0
        ENDIF                           ; 1: the program comes from expansion ROMs (rom.asm), not from the disk
START:
        IF !FROMROM
        ld      de,0040h                ; RUN" has closed everything down: AMSDOS (ROM 7) must be woken before a file can be read
        ld      hl,0ABFFh
        ld      c,7
        call    INITBK
        ENDIF
        ld      a,1
        call    SCRMODE
        ld      hl,INKS
        xor     a
.ink:   push    af
        push    hl
        ld      b,(hl)
        ld      c,b
        call    SCRINK
        pop     hl
        inc     hl
        pop     af
        inc     a
        cp      4
        jr      nz,.ink
        ld      bc,0
        call    SCRBORD
        ld      hl,JOYSTICK             ; the joystick in the first socket gives the characters of the arrows and of COPY, and repeats as they do
        ld      a,72
.key:   ld      b,(hl)
        push    af
        push    hl
        push    bc
        call    KMTRANS
        pop     bc
        pop     hl
        pop     af
        inc     hl
        push    af
        push    hl
        ld      b,0
        cp      76
        jr      nc,.fire
        dec     b
.fire:  call    KMREPT
        pop     hl
        pop     af
        inc     a
        cp      78
        jr      nz,.key
        ld      hl,20 * 256 + 6         ; a held key repeats after 20 looks at the keyboard, then every 6: eight squares a second
        call    KMDELAY
        ld      de,252
        ld      hl,TABLE
        call    TXTTAB
        ld      a,252
        ld      hl,LETTERS
.letter: push   af
        push    hl
        call    TXTMAT
        pop     hl
        ld      de,8
        add     hl,de
        pop     af
        inc     a
        cp      255
        jr      nz,.letter
        SAY     T_FIGURE                ; the ten figures as the firmware draws them, kept for the clock
        ld      hl,0C000h
        ld      de,FIGURES
.figure: ld     b,8
        push    hl
.line:  ld      a,(hl)
        ld      (de),a
        inc     de
        inc     hl
        ld      a,(hl)
        ld      (de),a
        inc     de
        dec     hl
        ld      a,h
        add     a,8
        ld      h,a
        djnz    .line
        pop     hl
        inc     hl
        inc     hl
        ld      a,l
        cp      20
        jr      nz,.figure
        SAY     T_LOAD
        ld      hl,4000h                ; is there a second 64 KB? Two values at one address, one in each
        ld      bc,7FC4h
        out     (c),c
        ld      (hl),55h
        ld      c,0C0h
        out     (c),c
        ld      (hl),0AAh
        ld      c,0C4h
        out     (c),c
        ld      a,(hl)
        ld      c,0C0h
        out     (c),c
        cp      55h
        ld      hl,T_SMALL
        jp      nz,STOP
        IF FROMROM
        call    ROMS
        ELSE
        ld      hl,FILES
.file:  ld      a,(hl)                  ; the RAM configuration, where to, the name
        or      a
        jr      z,.loaded
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        push    de
        push    af
        push    hl
        ld      b,10
        ld      de,BUFFER
        call    CASOPEN
        pop     hl
        jp      nc,FAILED
        ld      de,10
        add     hl,de
        pop     af
        ld      b,7Fh
        out     (c),a
        pop     de
        push    hl
        ex      de,hl
        call    CASREAD
        push    af
        ld      bc,7FC0h
        out     (c),c
        call    CASCLOS
        pop     af
        pop     hl
        jp      nc,FAILED
        ld      a,'.'
        call    TXTOUT
        jr      .file
        ENDIF
.loaded:
        ld      hl,RST38                ; the firmware's interrupt entry, to be put back after every engine call
        ld      de,IRQ0
        ld      bc,3
        ldir
        ld      a,50                    ; ticks a second: one of six interrupts (TICK)
        ld      b,4                     ; our own list of banks: the table's
        ld      c,1
        ld      d,0C0h
        ld      hl,TTBANK
        API     0
        ld      bc,(TIMER)              ; (its memory began with anything)
        ld      (STARTED),bc
        ld      (ENAME),hl
NEWGAME: API    1                       ; the engine begins as after loading (FNGC) ...
        ld      bc,7FC7h                ; ... and the values it has kept by position go too: they are right, but a search that finds them is
        out     (c),c                   ; faster, gets further in its time and may choose another move
        ld      hl,KEPT
        ld      de,KEPT + 1
        ld      bc,KEPTLEN - 1
        ld      (hl),0
        ldir
        ld      bc,7FC0h
        out     (c),c
        ld      hl,4 * 256 + 14h        ; the frame on e2 (CUR, FILE)
        ld      (CUR),hl
        call    NEWACC
        ld      hl,DIGITS               ; the clock starts again
        ld      b,5
        xor     a
.zero:  ld      (hl),a
        inc     hl
        djnz    .zero
        ld      hl,300
        ld      (LEFTOF),hl
        call    CATCHUP
        call    KLTIME
        ld      (MARKED),hl
        ld      hl,0
        ld      (NMOVE),hl
        xor     a
        ld      (LASTON),a
        ld      (HAVE),a
        call    FRAMES
TURN:   call    IDLE
        call    BOARD
        call    ENDED
        jr      nz,OVER
        ld      a,(BUF + 64 + 32)       ; the side to move, 0 or 8: whose is it?
        rrca
        rrca
        rrca
        inc     a
        ld      hl,SIDES
        and     (hl)
        jp      z,ENGINE
        call    WHOSE
        call    ASK                     ; HL = where to go on; for MOVED B, C = from, to
        jp      (hl)

MOVED:  call    LASTRANK
        ld      d,0
        jr      nz,.play
        call    LEGAL                   ; a pawn's last step: the piece is asked for only if the step is legal
        jr      z,.ask
        SAY     T_NO
        call    PAUSE
        call    EMPTY                   ; (the piece's letter may have been typed with the move: N would begin a new game)
        jp      TURN
.ask:
        call    PROMO                   ; D = the piece
        jp      c,TURN                  ; given up
.play:  push    bc
        push    de
        API     4
        pop     de
        pop     bc
        jr      c,.no
        call    NOTE
        jr      TURN
.no:    SAY     T_NO
        call    PAUSE
        jr      TURN

OVER:   call    KEY
        call    ORDER
        jr      nz,OVER
        jp      (hl)
; BACK: back to the visitor's last move, half-move by half-move; one if the visitor has no side
BACK:   API     5
        jr      c,.done
        ld      hl,(NMOVE)
        dec     hl
        ld      (NMOVE),hl
        ld      de,BUF2
        API     12
        ld      a,(BUF2 + 64 + 32)
        rrca
        rrca
        rrca
        inc     a
        ld      hl,SIDES
        and     (hl)
        jr      nz,.done
        ld      a,(hl)
        or      a
        jr      nz,BACK
.done:  call    LIST
        jp      TURN
SWAP:   ld      hl,SIDES
        ld      a,(hl)
        inc     a
        and     3
        ld      (hl),a
        call    SHOWSID
        jp      TURN
LANGUAGE: ld    hl,(LANG)               ; English, German, and all is written anew
        ld      a,h
        or      l
        ld      hl,0
        jr      nz,.set
        ld      hl,G_FIRST - T_FIRST
.set:   ld      (LANG),hl
        xor     a
        ld      (LASTON),a
        call    FRAMES
        call    LIST
        ld      a,(HAVE)
        or      a
        call    nz,FACTS
        jp      TURN
LEVEL:  ld      a,(LEV)
        inc     a
        and     3
        ld      (LEV),a
        call    NEWACC
        call    SHOWLEV
        jp      TURN

ENGINE: ld      a,(SIDES)               ; the machine against itself: between two moves it listens
        or      a
        jr      nz,.go
        call    KMREAD
        jr      nc,.go
        call    CAPITAL
        call    ORDER
        jr      nz,.go
        jp      (hl)
.go:    SAY     T_THINK
        call    BUDGET                  ; HL, BC = the hard and the soft limit
        ld      de,0                    ; no limit of positions
        ld      a,4                     ; (bit 2: BC holds)
        API     6
        ld      de,RES
        ld      bc,38
        ldir
        call    CATCHUP
        call    ACCOUNT
        ld      a,(SIDES)               ; what was typed while it thought is dropped: nobody saw it. (The machine against itself: it stays, ENGINE asks)
        or      a
        call    nz,EMPTY
        ld      a,1
        ld      (HAVE),a
        call    FACTS
        ld      bc,(RES)
        ld      a,b                     ; from, to
        ld      b,c
        ld      c,a
        ld      a,(RES + 2)
        and     7
        ld      d,a
        push    bc
        push    de
        API     4
        pop     de
        pop     bc
        call    NOTE
        jp      TURN

; ---- the time for a move ---------------------------------------------------------------------------------------------------------------------
; A level is an average, by the rule of CalcSim Chess ZX Spectrum (game.asm there, AVGLIM; first CalcSim Chess C64's). With A the average in ticks:
;   BANK   what the moves have saved against A; an eighth of it is lent to the next: S = A + BANK / 8, held to 3/8 A .. 13/8 A. S is the soft limit:
;          there the engine begins no new depth, and at half of it if its move and value are steady
;   SLACK  what the next move may take so that the mean stays below 17/15 of the level: every move adds L = 35/32 A - ASIDE less its ticks. The
;          hard limit, which breaks a depth off, is min(2 A, 9/4 S, SLACK + L - 12)
; A decided game (two values in a row of 700 or more, or of -500 or less) gets a quarter of the average while a pawn is on the board; a move
; shortened that way stays out of both accounts.
ASIDE   EQU     25                      ; ticks a move costs beside its search: drawing, lists, rules (measured)
STLO    EQU     500
STHI    EQU     700
NEWACC: ld      hl,0                    ; a new game, a new level
        ld      (BANK),hl
        ld      (STATE),hl
        ld      hl,-50
        ld      (SLACK),hl
        ret
; BUDGET: HL = the hard limit, BC = the soft one, in ticks. Clobbers AF, DE
BUDGET: ld      a,(LEV)
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,AVGS
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      (AVT),de
        ld      hl,(BANK)
        ld      b,3
.eighth: sra    h
        rr      l
        djnz    .eighth
        add     hl,de                   ; S = A + BANK / 8
        push    hl
        ld      h,d
        ld      l,e
        srl     d
        rr      e
        push    de                      ; A / 2
        srl     d
        rr      e
        srl     d
        rr      e
        push    de                      ; A / 8
        add     hl,de
        pop     bc
        pop     de
        add     hl,de
        ex      de,hl                   ; DE = 13/8 A; HL = A / 2
        or      a
        sbc     hl,bc                   ; HL = 3/8 A
        ld      b,h
        ld      c,l
        pop     hl                      ; S
        call    LESS
        jr      c,.high
        ex      de,hl                   ; above 13/8 A
.high:  ld      d,b
        ld      e,c
        call    LESS
        jr      nc,.low
        ex      de,hl                   ; below 3/8 A
.low:   xor     a
        ld      (STATE + 1),a
        ld      a,(STATE)
        and     0Fh
        cp      5                       ; won twice
        jr      z,.decided
        cp      10                      ; lost twice
        jr      nz,.soft
.decided: push  hl
        ld      hl,BUF                  ; a pawn on the board? Without one the mate is worth its time
        ld      b,64
.pawn:  ld      a,(hl)
        inc     hl
        and     7
        dec     a
        jr      z,.quarter
        djnz    .pawn
        pop     hl
        jr      .soft
.quarter: inc   a
        ld      (STATE + 1),a           ; this move is shortened
        pop     hl
        ld      hl,(AVT)
        srl     h
        rr      l
        srl     h
        rr      l
.soft:  push    hl                      ; S
        ld      d,h
        ld      e,l
        add     hl,hl
        srl     d
        rr      e
        srl     d
        rr      e
        add     hl,de                   ; 9/4 S
        ex      de,hl
        ld      hl,(AVT)
        add     hl,hl
        call    SMALLER                 ; min(2 A, 9/4 S)
        push    hl
        call    SHARE
        ld      hl,(SLACK)
        add     hl,de
        ld      de,12
        or      a
        sbc     hl,de
        jp      p,.slack
        ld      hl,36
.slack: pop     de
        call    SMALLER
        ld      a,h
        or      l
        jr      nz,.ok
        inc     hl
.ok:    pop     bc
        ret
; ACCOUNT: after a search (RES): both accounts and the state of the game. Clobbers all
ACCOUNT: ld     a,(RES + 6)             ; an only move was not searched
        or      a
        ret     nz
        ld      a,(STATE + 1)
        or      a
        jr      nz,.judge
        ld      hl,(BANK)
        ld      de,(AVT)
        call    ADDLESS
        ld      (BANK),hl
        call    SHARE
        ld      hl,(SLACK)
        call    ADDLESS
        ld      (SLACK),hl
.judge: ld      hl,(RES + 3)            ; the value for the engine's side, 8000h = 0
        ld      de,8000h + STHI
        xor     a
        sbc     hl,de
        jr      nc,.won
        ld      de,STHI + STLO - 1
        add     hl,de
        jr      c,.between
        inc     a
.won:   inc     a
.between: ld    hl,STATE                ; two bits a value: 1 won, 2 lost
        sla     (hl)
        sla     (hl)
        or      (hl)
        ld      (hl),a
        ret
; SHARE: DE = L = A + A/16 + A/32 - ASIDE. Clobbers HL
SHARE:  ld      hl,(AVT)
        ld      d,h
        ld      e,l
        push    bc
        ld      b,4
.s:     srl     d
        rr      e
        djnz    .s
        pop     bc
        add     hl,de
        srl     d
        rr      e
        add     hl,de
        ld      de,-ASIDE
        add     hl,de
        ex      de,hl
        ret
; ADDLESS: HL = min(HL + DE - the search's ticks, 16383), signed. Clobbers AF, DE
ADDLESS: add    hl,de
        ld      de,(RES + 11)
        or      a
        sbc     hl,de
        ld      de,16383
        call    LESS
        ret     c
        ex      de,hl
        ret
; LESS: carry = HL < DE, signed. SMALLER: HL = min(HL, DE), unsigned. Clobber AF
LESS:   ld      a,h
        xor     d
        jp      m,.signs
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        ret
.signs: ld      a,h
        rla
        ret
SMALLER: push   hl
        or      a
        sbc     hl,de
        pop     hl
        ret     c
        ex      de,hl
        ret
EMPTY:  call    KMREAD
        jr      c,EMPTY
        ret

; LASTRANK: Z if the move B, C takes a pawn to the last rank. LEGAL: Z if the move B, C is legal. Both keep BC
LASTRANK: ld    hl,BUF
        ld      a,b
        call    MANAT
        and     7
        dec     a
        ret     nz
        ld      a,c
        and     70h
        ret     z
        cp      70h
        ret
LEGAL:  push    bc
        API     3                       ; HL = the legal moves, four bytes each: from, to, two more; BC = how many
        pop     de
.move:  ld      a,(hl)
        inc     hl
        cp      d
        jr      nz,.next
        ld      a,(hl)
        cp      e
        jr      z,.end
.next:  inc     hl
        inc     hl
        inc     hl
        dec     bc
        ld      a,b
        or      c
        jr      nz,.move
        dec     a                       ; NZ
.end:   ld      b,d
        ld      c,e
        ret
; PROMO: asks for the piece: D = 7 6 5 2 (queen, rook, bishop, knight) by its letter; ENTER, COPY, space and fire give the queen; ESC and DEL
; give the move up (carry). Keeps BC
PROMO:  push    bc
        SAY     T_PROMO
        pop     bc
.key:   call    KEY
        ld      hl,.queen
        ld      e,3
.q:     cp      (hl)
        inc     hl
        ld      d,7
        ret     z                       ; (carry clear)
        dec     e
        jr      nz,.q
        cp      0FCh                    ; ESC
        scf
        ret     z
        cp      7Fh                     ; DEL
        scf
        ret     z
        push    af
        ld      hl,T_KINDS
        ld      de,(LANG)
        add     hl,de
        pop     af
        ld      e,4
.k:     cp      (hl)
        inc     hl
        jr      z,.kind
        dec     e
        jr      nz,.k
        jr      .key
.kind:  ld      hl,.kinds - 1           ; E = 4 for the first letter
        ld      d,0
        add     hl,de
        ld      d,(hl)
        or      a
        ret
.queen: DB      0Dh," ",0E0h
.kinds: DB      2,5,6,7
; MANAT: A = the man on the 0x88 square A of the board at HL. Clobbers HL
MANAT:  push    de
        ld      e,a
        and     70h
        rrca
        ld      d,a
        ld      a,e
        and     7
        or      d
        ld      e,a
        ld      d,0
        add     hl,de
        ld      a,(hl)
        pop     de
        ret

; ---- the engine's world and the firmware's -------------------------------------------------------------------------------------------------
; The firmware keeps BC' and the carry of AF' for its interrupts (manual, appendix XI), and the engine uses the second register set. So the
; firmware's two are kept here while the engine works, and the interrupt goes through TICK. ENTER and LEAVE keep all registers.
ENTER:  di
        push    hl
        push    af
        ex      af,af'
        push    af
        pop     hl
        ld      (AF2),hl
        ex      af,af'
        exx
        ld      (BC2),bc
        exx
        ld      a,0C3h
        ld      (RST38),a
        ld      hl,TICK
        ld      (RST38 + 1),hl
        pop     af
        pop     hl
        ei
        ret
LEAVE:  di
        push    hl
        push    af
        ld      a,(IRQ0)
        ld      (RST38),a
        ld      hl,(IRQ0 + 1)
        ld      (RST38 + 1),hl
        exx
        ld      bc,(BC2)
        exx
        ld      hl,(AF2)
        push    hl
        ex      af,af'
        pop     af
        ex      af,af'
        pop     af
        pop     hl
        ei
        ret
; TICK: the gate array asks 300 times a second. Every sixth time the engine's clock gets its tick and the firmware looks at the keyboard, so
; what is typed meanwhile waits in its buffer (KM SCAN KEYS: interrupts off, all four register pairs lost, the lower ROM in). The firmware's
; whole interrupt would cost 12 % of the thinking time, this costs about 5 (measured). Its clock is put right after the search (CATCHUP).
; On the engine's stack lie four bytes, on ours, which no bank covers, the rest.
TICK:   push    af
        ld      a,(SIXTH)
        dec     a
        jr      z,.sixth
        ld      (SIXTH),a
        pop     af
        ei
        ret
.sixth: ld      a,6
        ld      (SIXTH),a
        ld      (SPKEEP),sp
        ld      sp,TICKSP
        push    hl
        push    de
        push    bc
        ld      hl,(TIMER)
        inc     hl
        ld      (TIMER),hl
        ld      hl,-6                   ; the clock on the screen
        call    CLOCK
        exx
        push    bc
        push    de
        push    hl
        ld      bc,(BC2)                ; the ROMs' state as the firmware left it, with the lower ROM in (bit 2 clear)
        res     2,c
        out     (c),c
        exx
        ex      af,af'
        push    af
        xor     a                       ; carry' clear, as outside the firmware's interrupt
        ex      af,af'
        call    KMSCAN
        ex      af,af'
        pop     af
        ex      af,af'
        exx
        ld      bc,(BC2)
        out     (c),c
        pop     hl
        pop     de
        pop     bc
        exx
        pop     bc
        pop     de
        pop     hl
        ld      sp,(SPKEEP)
        pop     af
        ei
        ret
; CATCHUP: the firmware's clock gets the ticks the engine's has counted since the last time, six for one
CATCHUP: ld     hl,(TIMER)
        ld      de,(STARTED)
        or      a
        sbc     hl,de
        ld      d,h
        ld      e,l
        ld      hl,(TIMER)
        ld      (STARTED),hl
        ld      h,d
        ld      l,e
        add     hl,hl
        add     hl,de
        add     hl,hl
        push    hl
        ld      de,(MARKED)             ; CLOCK has had these from TICK
        add     hl,de
        ld      (MARKED),hl
        call    KLTIME
        pop     bc
        add     hl,bc
        jr      nc,.n
        inc     de
.n:     jp      KLSET
; IDLE: the clock on the screen gets what the firmware has counted since the last time. Keeps BC, DE, HL
IDLE:   push    hl
        push    de
        push    bc
        call    KLTIME
        ld      de,(MARKED)
        ld      (MARKED),hl
        ex      de,hl
        or      a
        sbc     hl,de                   ; the time gone, negative
        call    nz,CLOCK
        pop     bc
        pop     de
        pop     hl
        ret
; CLOCK: HL = minus the interrupts gone. The machine has 4,000,000 / 79,872 pictures a second and six interrupts in each, 300.48; so a second is
; 300 of them or 301 in turn. Clobbers AF, BC, DE, HL
CLOCK:  ld      de,(LEFTOF)
        add     hl,de
        ld      (LEFTOF),hl
.more:  ld      a,h
        or      a
        ret     p
        ld      a,(DIGITS)              ; the second's last digit
        and     1
        ld      e,a
        ld      d,0
        add     hl,de
        ld      de,300
        add     hl,de
        ld      (LEFTOF),hl
        ld      hl,DIGITS
        ld      de,LIMITS
.digit: inc     (hl)
        ld      a,(de)
        cp      (hl)
        jr      nz,.show
        ld      (hl),0
        inc     hl
        inc     de
        jr      .digit
.show:  call    SHOWCLK
        ld      hl,(LEFTOF)
        jr      .more
LIMITS: DB      10,6,10,6,10,255        ; seconds, tens, minutes, tens, hours
; SHOWCLK: the five digits straight into the screen, so that the interrupt can do it too
SHOWCLK: ld     a,(CLOCKON)
        or      a
        ret     z
        ld      de,DIGITS
        ld      hl,CLOCKAT + 12
        call    .two
        call    .two
.one:   ld      a,(de)
        inc     de
        push    de
        push    hl
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        ld      e,a
        ld      d,0
        ex      de,hl
        ld      bc,FIGURES
        add     hl,bc
        ex      de,hl
        ld      b,8
.row:   ld      a,(de)
        ld      (hl),a
        inc     de
        inc     hl
        ld      a,(de)
        ld      (hl),a
        inc     de
        dec     hl
        ld      a,h
        add     a,8
        ld      h,a
        djnz    .row
        pop     hl
        pop     de
        dec     hl
        dec     hl
        ret
.two:   call    .one
        call    .one
        dec     hl                      ; past the colon
        dec     hl
        ret

; ---- keys ------------------------------------------------------------------------------------------------------------------------------------
KEY:    call    IDLE
        push    bc
        push    de
        push    hl
        call    CATCHUP
        pop     hl
        pop     de
        pop     bc
        push    hl                      ; A = the next key, letters as capitals. Keeps BC, DE, HL
        jr      .w
.idle:  call    IDLE
.w:     call    KMREAD
        jr      nc,.idle
        pop     hl
CAPITAL: cp     'a'
        ret     c
        cp      'z' + 1
        ret     nc
        sub     20h
        ret
; ORDER: Z and HL = the routine if the key A is one of the six orders
ORDER:  ld      hl,NEWGAME
        cp      'N'
        ret     z
        ld      hl,LANGUAGE
        cp      'O'
        ret     z
        ld      hl,QUIT
        cp      'Q'
        ret     z
        ld      hl,BACK
        cp      'T'
        ret     z
        ld      hl,SWAP
        cp      'S'
        ret     z
        ld      hl,LEVEL
        cp      'L'
        ret
; WHOSE: "Your move"; with two players whose it is
WHOSE:  ld      hl,T_YOURS
        ld      a,(SIDES)
        cp      3
        jr      nz,.say
        ld      a,(BUF + 64 + 32)
        or      a
        ld      hl,T_WHITE
        jr      z,.say
        ld      hl,T_BLACK
.say:   jp      PHRASE
; OWN: Z if a man of the side to move stands on the square CUR. Clobbers AF, BC, HL
OWN:    ld      hl,BUF
        ld      a,(CUR)
        call    MANAT
        dec     a                       ; 1 to 7 White, 9 to 15 Black, 0 nobody: less one, bit 3 is the side and an empty square 0FFh
        cp      0FFh
        jr      z,.none
        ld      hl,BUF + 64 + 32
        xor     (hl)
        and     8
        ret
.none:  or      a                       ; NZ
        ret
; ASK: the visitor's move by the cursor keys with ENTER, COPY or space, or typed (E2E4). HL = where to go on, B, C = from, to
ASK:    xor     a
        ld      (HALF),a
        call    CURSOR
.key:   call    KEY
        cp      0F0h
        jr      c,.typed
        cp      0F4h
        jr      nc,.key
        push    af
        call    CURSOR                  ; away
        pop     af
        ld      hl,CUR
        sub     0F0h
        ld      b,10h
        jr      z,.step
        ld      b,0F0h
        dec     a
        jr      z,.step
        ld      b,0FFh
        dec     a
        jr      z,.step
        ld      b,1
.step:  ld      a,(hl)                  ; past an edge it comes in at the other end of the same rank or file
        add     a,b
        and     77h
        bit     0,b                     ; (sideways the steps are 1 and 0FFh, upwards 10h and 0F0h)
        jr      z,.new
        and     7
        ld      b,a
        ld      a,(hl)
        and     70h
        or      b
.new:   ld      (hl),a
        call    CURSOR
        jr      .key
.typed: cp      ' '
        jr      z,.take
        cp      0Dh
        jr      z,.take
        cp      0E0h                    ; COPY
        jr      z,.take
        cp      0FCh                    ; ESC, DEL: what is taken is let go
        jr      z,.free
        cp      7Fh
        jr      z,.free
        call    ORDER
        jp      z,.order
        ld      c,a
        sub     'A'
        cp      8
        jr      nc,.rank
        ld      (FILE),a
        jp      .key
.rank:  ld      a,c
        sub     '1'
        cp      8
        jp      nc,.key
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        ld      hl,FILE
        add     a,(hl)
        push    af
        call    CURSOR
        pop     af
        ld      (CUR),a
        call    CURSOR
.take:  call    OWN
        ld      a,(HALF)
        jr      nz,.other
        or      a                       ; an own man: taken, or taken instead of the first one
        jr      z,.first
        ld      a,(FROM)
        ld      b,a
        call    CHOSEN
        ld      a,(CUR)
        cp      b
        jr      z,.free2                ; the same square again: let go
.first: ld      a,1
        ld      (HALF),a
        ld      a,(CUR)
        ld      (FROM),a
        ld      b,a
        call    CHOSEN
.ready: call    WHOSE
        jp      .key
.free:  ld      a,(HALF)
        or      a
        jr      z,.ready
        ld      a,(FROM)
        ld      b,a
        call    CHOSEN
.free2: xor     a
        ld      (HALF),a
        jr      .ready
.other: or      a
        jr      nz,.to
        SAY     T_WRONG                 ; no man of the side to move: nothing is taken
        jp      .key
.to:    ld      a,(FROM)
        ld      b,a
        call    CHOSEN
        call    CURSOR
        ld      a,(FROM)
        ld      b,a
        ld      a,(CUR)
        ld      c,a
        ld      hl,MOVED
        ret
.order: push    hl                      ; the frames away first: BOARD draws only what has changed
        call    CURSOR
        ld      a,(HALF)
        or      a
        ld      a,(FROM)
        ld      b,a
        call    nz,CHOSEN
        pop     hl
        ret
PAUSE:  ld      b,60
.f:     push    bc
        call    FRAME
        pop     bc
        djnz    .f
        ret

; ---- the board --------------------------------------------------------------------------------------------------------------------------------
BOARD:  call    LAST                    ; the last move's corners away
        ld      de,BUF
        API     12
        ld      c,0                     ; every square that shows something else
.sq:    ld      b,0
        ld      hl,BUF
        add     hl,bc
        ld      a,(hl)
        ld      hl,SHOWN
        add     hl,bc
        cp      (hl)
        jr      z,.same
        ld      (hl),a
        push    bc
        call    SQUARE
        pop     bc
.same:  inc     c
        ld      a,c
        cp      64
        jr      nz,.sq
        ld      hl,(NMOVE)
        ld      a,h
        or      l
        ret     z
        dec     hl
        call    MOVEAT
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ld      (LASTMV),hl
        ld      a,1
        ld      (LASTON),a
        jr      LASTX
; LAST: takes the corners of the last move away, if they are there; LASTX: draws them or takes them away
LAST:   ld      hl,LASTON
        ld      a,(hl)
        ld      (hl),0
        or      a
        ret     z
LASTX:  ld      hl,(LASTMV)
        push    hl
        ld      b,l
        ld      de,CORNERS
        call    MARK
        pop     hl
        ld      b,h
        ld      de,CORNERS
        jp      MARK
; MOVEAT: HL = the half-move HL's place in the list. Clobbers DE
MOVEAT: ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,de
        ld      de,MOVES
        add     hl,de
        ret
; WHERE: HL = the screen byte of the square C's (8 x rank + file) upper left corner. A square is 6 bytes by 24 lines. Keeps BC, DE
WHERE:  push    de
        ld      a,c
        and     38h
        xor     38h                     ; 8 x the rank from above
        ld      l,a
        ld      h,0                     ; three rows of 80 bytes a rank: 240 x the rank = 30 x this
        add     hl,hl
        ld      d,h
        ld      e,l                     ; 2 x
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl                   ; 32 x
        or      a
        sbc     hl,de
        ld      a,c
        and     7
        ld      e,a
        add     a,a
        add     a,e
        add     a,a
        add     a,2
        ld      e,a
        ld      d,0C0h
        add     hl,de
        pop     de
        ret
; DOWN: HL one line lower
DOWN:   ld      a,h
        add     a,8
        ld      h,a
        ret     nc
        ld      de,0C050h
        add     hl,de
        ret
; SQUARE: the square C with the man A
SQUARE: ld      (MAN),a
        ld      a,c                     ; a1 is dark: rank + file even
        rrca
        rrca
        rrca
        xor     c
        rrca
        ld      a,0FFh                  ; dark: pen 3
        jr      nc,.dark
        ld      a,0Fh                   ; light: pen 2
.dark:  ld      (PAPER),a
        call    WHERE
        push    hl
        ld      b,24
.line:  push    bc
        push    hl
        ld      a,(PAPER)
        ld      b,6
.b:     ld      (hl),a
        inc     hl
        djnz    .b
        pop     hl
        call    DOWN
        pop     bc
        djnz    .line
        pop     hl
        ld      a,(MAN)
        or      a
        ret     z
        inc     hl                      ; four lines and four points in
        ld      de,2000h
        add     hl,de
        ld      e,a                     ; types 1-7 white, 9-15 black: 128 bytes each
        dec     e
        cp      9
        jr      c,.white
        dec     e
.white: push    hl
        ld      d,0
        ex      de,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,PIECES
        add     hl,de
        ex      de,hl
        pop     hl
        ld      b,16
.row:   push    bc
        push    hl
        ld      b,4
.m:     ld      a,(de)
        and     (hl)
        ld      c,a
        inc     de
        ld      a,(de)
        or      c
        ld      (hl),a
        inc     de
        inc     hl
        djnz    .m
        pop     hl
        push    de
        call    DOWN
        pop     de
        pop     bc
        djnz    .row
        ret
; Frames in a square, by exclusive or, so a second time takes them away: CURSOR the white one around CUR; CHOSEN the black one around B; MARK
; the one at DE around B (0x88): FFh for white or 0Fh for black, as on a light square; then six bytes each for its two lines above and below, the four next to
; them, and the rest. A light square's pen is 2, a dark one's 3, so white (1) differs from them by 3 and 2, black (0) by 2 and 3. Keep BC
CURSOR: ld      a,(CUR)
        ld      b,a
        ld      de,WHOLE
        jr      MARK
CHOSEN: ld      de,WHOLEB
MARK:   push    bc
        ld      a,b                     ; 0x88 to 8 x rank + file
        and     70h
        rrca
        ld      c,a
        ld      a,b
        and     7
        or      c
        ld      c,a
        ld      a,(de)
        inc     de
        ld      b,a
        ld      a,c
        rrca
        rrca
        rrca
        xor     c
        rrca
        ld      a,b
        jr      c,.set                  ; a light square
        xor     0F0h
.set:   ld      (PAPER),a
        call    WHERE
        ld      b,24
.line:  push    bc
        push    hl
        push    de
        ld      a,b
        cp      23
        jr      nc,.go
        cp      3
        jr      c,.go
        ld      a,6
        add     a,e
        ld      e,a
        jr      nc,.c1
        inc     d
.c1:    ld      a,b
        cp      19
        jr      nc,.go
        cp      7
        jr      c,.go
        ld      a,6
        add     a,e
        ld      e,a
        jr      nc,.go
        inc     d
.go:    ld      b,6
        ld      a,(PAPER)
        ld      c,a
.f:     ld      a,(de)
        and     c
        xor     (hl)
        ld      (hl),a
        inc     de
        inc     hl
        djnz    .f
        pop     de
        pop     hl
        push    de
        call    DOWN
        pop     de
        pop     bc
        djnz    .line
        pop     bc
        ret
WHOLE:  DB      0FFh
        DB      0FFh,0FFh,0FFh,0FFh,0FFh,0FFh, 0CCh,0,0,0,0,33h, 0CCh,0,0,0,0,33h
WHOLEB: DB      0Fh
        DB      0FFh,0FFh,0FFh,0FFh,0FFh,0FFh, 0CCh,0,0,0,0,33h, 0CCh,0,0,0,0,33h
CORNERS: DB     0FFh
        DB      0FFh,0CCh,0,0,33h,0FFh, 0CCh,0,0,0,0,33h, 0,0,0,0,0,0

; ---- the panel --------------------------------------------------------------------------------------------------------------------------------
FRAMES: xor     a
        ld      (CLOCKON),a
        SAY     T_PAGE
        SAY     T_CLOCK
        ld      a,1
        ld      (CLOCKON),a
        call    SHOWCLK
        ld      hl,SHOWN                ; nothing is shown yet
        ld      b,64
.s:     ld      (hl),0FFh
        inc     hl
        djnz    .s
        ld      b,8                     ; the ranks' numbers
.r:     ld      a,31
        call    TXTOUT
        ld      a,1
        call    TXTOUT
        ld      a,8
        sub     b
        ld      c,a
        add     a,a
        add     a,c
        add     a,2
        call    TXTOUT
        ld      a,b
        add     a,'0'
        call    TXTOUT
        djnz    .r
        call    SHOWSID
SHOWLEV: SAY    T_LEV
        ld      a,(LEV)
        ld      hl,LEVN
PICK:   add     a,a                     ; the text A of those at HL, eight bytes each
        add     a,a
        add     a,a
        ld      e,a
        ld      d,0
        add     hl,de
        jr      PRINT
PHRASE: ld      de,(LANG)               ; the text HL in the language chosen: the second block of texts is built as the first
        add     hl,de
PRINT:  ld      a,(hl)                  ; the text at HL up to 0FFh
        inc     hl
        inc     a
        ret     z
        dec     a
        call    TXTOUT
        jr      PRINT
SHOWSID: SAY    T_SIDES
        ld      a,(SIDES)
        ld      hl,T_SIDEN
        ld      de,(LANG)
        add     hl,de
        jr      PICK
; NOTE: the move B, C with the promotion D into the list, three bytes: from, to, and the sign to show: - x, O castling, or the new piece.
; BUF is still the board before the move
NOTE:   ld      a,d
        or      a
        jr      z,.plain
        ld      hl,PIECEN - 2
        ld      e,d
        ld      d,0
        add     hl,de
        ld      e,(hl)
        ld      hl,BUF                  ; a promotion only if it was a pawn's
        ld      a,b
        call    MANAT
        and     7
        dec     a
        jr      z,.put
.plain: ld      hl,BUF
        ld      a,b
        call    MANAT
        and     7
        ld      d,a                     ; the kind
        ld      hl,BUF
        ld      a,c
        call    MANAT
        ld      e,'x'
        or      a
        jr      nz,.put
        ld      e,'-'
        ld      a,b
        xor     c
        and     7
        jr      z,.put
        dec     d
        jr      nz,.king
        ld      e,'x'                   ; a pawn to an empty square of another file: en passant
        jr      .put
.king:  ld      a,d
        cp      2
        jr      nz,.put
        ld      a,b
        sub     c
        and     0Fh
        cp      2
        jr      z,.castle
        cp      14
        jr      nz,.put
.castle: ld     e,'O'
.put:   ld      a,e
        ld      hl,(NMOVE)
        push    hl
        call    MOVEAT
        ld      (hl),b
        inc     hl
        ld      (hl),c
        inc     hl
        ld      (hl),a
        pop     hl
        inc     hl
        ld      (NMOVE),hl
; ADDMOVE: the newest half-move alone into the list; the firmware takes 3 ms for a letter, and LIST writes a hundred
        dec     hl
        push    hl
        srl     h
        rr      l                       ; its move, from 0; carry: Black's
        push    af
        ld      a,6
        ld      de,7
        or      a
        sbc     hl,de
        jr      nc,.full                ; the seventh line is the last
        add     hl,de
        ld      a,l
.full:  add     a,8                     ; the line on the screen
        ld      b,a
        pop     af
        jr      c,.black
        ld      hl,(NMOVE)
        ld      de,15
        or      a
        sbc     hl,de
        call    nc,SCROLL
        ld      c,26
        call    .at
        pop     hl
        push    hl
        srl     h
        rr      l
        inc     hl
        ld      e,3
        call    NUM
        pop     hl
        push    hl
        call    HALFM
        pop     hl
        inc     hl                      ; (blanks: Black has not moved)
        jp      HALFM
.black: ld      c,35
        call    .at
        pop     hl
        jp      HALFM
.at:    ld      a,31
        call    TXTOUT
        ld      a,c
        call    TXTOUT
        ld      a,b
        jp      TXTOUT
; SCROLL: the list's lines 9 to 14 one up, on the screen itself. Keeps BC
SCROLL: push    bc
        ld      hl,0C000h + 8 * 80 + 50
        ld      a,8                     ; the eight rows of dots
.dots:  push    hl
        push    af
        ld      de,-80
        ex      de,hl
        add     hl,de
        ex      de,hl
        ld      a,6
.text:  ld      bc,30
        ldir
        ld      bc,50
        add     hl,bc
        ex      de,hl
        add     hl,bc
        ex      de,hl
        dec     a
        jr      nz,.text
        pop     af
        pop     hl
        ld      bc,800h
        add     hl,bc
        dec     a
        jr      nz,.dots
        pop     bc
        ret
; LIST: the last seven moves of both sides
LIST:   ld      hl,(NMOVE)
        inc     hl
        srl     h
        rr      l                       ; moves begun
        ld      de,-7
        add     hl,de
        jr      c,.from
        ld      hl,0
.from:  ld      (LINE),hl
        ld      b,7
.line:  ld      a,31
        call    TXTOUT
        ld      a,26
        call    TXTOUT
        ld      a,15
        sub     b
        call    TXTOUT
        ld      hl,(LINE)
        add     hl,hl
        ld      de,(NMOVE)
        or      a
        sbc     hl,de
        jr      nc,.empty
        ld      hl,(LINE)
        inc     hl
        ld      e,3
        call    NUM
        ld      hl,(LINE)
        add     hl,hl
        call    HALFM
        ld      hl,(LINE)
        add     hl,hl
        inc     hl
        call    HALFM
        ld      hl,(LINE)
        inc     hl
        ld      (LINE),hl
        jr      .next
.empty: ld      hl,T_BLANK
        call    PRINT
.next:  djnz    .line
        ret
; HALFM: a space and the half-move HL from the list in five places, or blanks. Keeps BC
HALFM:  ld      a,' '
        call    TXTOUT
        ld      de,(NMOVE)
        or      a
        sbc     hl,de
        ld      de,T_FIVE
        jr      nc,.text
        ld      de,(NMOVE)
        add     hl,de
        call    MOVEAT
        inc     hl
        inc     hl
        ld      a,(hl)
        dec     hl
        cp      'O'
        jr      z,.castle
        ld      e,a
        dec     hl
        call    .sq
        inc     hl
        ld      a,e
        cp      'A'                     ; a capital: the new piece comes last
        jr      c,.mid
        cp      'Z' + 1
        jr      nc,.mid
        call    .sq
        push    bc                      ; the letter in the language chosen
        ld      hl,PIECEQ
        ld      bc,4
        ld      a,e
        cpir
        ld      hl,T_KINDS + 3
        or      a
        sbc     hl,bc
        ld      de,(LANG)
        add     hl,de
        ld      a,(hl)
        pop     bc
        jp      TXTOUT
.mid:   call    TXTOUT
.sq:    ld      a,(hl)
        and     7
        add     a,'a'
        call    TXTOUT
        ld      a,(hl)
        rrca
        rrca
        rrca
        rrca
        and     7
        add     a,'1'
        jp      TXTOUT
.castle: ld     a,(hl)
        and     7
        cp      6
        ld      de,T_SHORT
        jr      z,.text
        ld      de,T_LONG
.text:  ex      de,hl
        jp      PRINT
; NUM3: A as three places. Clobbers DE, HL
NUM3:   ld      l,a
        ld      h,0
        ld      e,3
; NUM: HL right-justified in E places
NUM:    push    bc
        ld      a,e
        and     7Fh
        ld      b,a
        ld      d,0                     ; the digits, from the last
.d:     push    bc
        call    DIV10
        pop     bc
        push    af
        djnz    .d
        ld      a,e
        and     7Fh
        ld      b,a
        ld      c,0                     ; 1 once a digit has come
.o:     pop     af
        or      a
        jr      nz,.dig
        bit     0,c
        jr      nz,.dig
        ld      a,b
        dec     a
        jr      z,.dig0
        ld      a,' '
        bit     7,e                     ; bit 7 of E: no blanks in front
        jr      z,.put
        jr      .none
.dig0:  xor     a
.dig:   ld      c,1
        add     a,'0'
.put:   call    TXTOUT
.none:  djnz    .o
        pop     bc
        ret
DIV10:  ld      b,16                    ; HL = HL / 10, A = the rest
        xor     a
.b:     add     hl,hl
        rla
        cp      10
        jr      c,.n
        sub     10
        inc     l
.n:     djnz    .b
        ret
; FACTS: what the last search found: depth, value for the engine's side, time
FACTS:  SAY     T_DEPTH
        ld      a,(RES + 5)
        call    NUM3
        SAY     T_VALUE
        ld      hl,(RES + 3)
        ld      de,8000h
        or      a
        sbc     hl,de
        ld      c,'+'
        jp      p,.plus
        ex      de,hl
        ld      hl,0
        or      a
        sbc     hl,de
        ld      c,'-'
.plus:  ld      a,c
        call    TXTOUT
        ld      a,h
        cp      17h                     ; from 5,888 on: a mate is seen (7,000 less the half-moves to it)
        jr      c,.points
        SAY     T_FORCED
        jr      .time
.points: ld     b,0
.pawn:  ld      de,100                  ; pawns and hundredths
        or      a
        sbc     hl,de
        jr      c,.rest
        inc     b
        jr      .pawn
.rest:  add     hl,de
        push    hl
        ld      l,b
        ld      h,0
        ld      e,83h
        call    NUM
        ld      a,'.'
        call    TXTOUT
        pop     hl
        call    DIV10
        push    af
        ld      a,l
        add     a,'0'
        call    TXTOUT
        pop     af
        add     a,'0'
        call    TXTOUT
        ld      hl,T_TWO
        call    PRINT
.time:  SAY     T_TIME
        ld      hl,(RES + 11)           ; fiftieths of a second, to the nearest second
        ld      de,25
        add     hl,de
        ld      de,50
        ld      b,0
.sec:   or      a
        sbc     hl,de
        jr      c,.s
        inc     b
        jr      .sec
.s:     ld      a,b
        call    NUM3
        ld      a,'s'
        jp      TXTOUT
; ENDED: NZ and the word if the game is over; else a check is shown
ENDED:  API     7
        ld      c,a
        SAY     T_CLEAR
        ld      hl,ENDS
        ld      b,5
        srl     c
        jr      nc,.next
        push    hl
        push    bc
        SAY     T_CHECK
        pop     bc
        pop     hl
.next:  ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        srl     c
        jr      c,.over
        djnz    .next
        ld      hl,(NMOVE)
        ld      de,MAXNP
        or      a
        sbc     hl,de
        ld      de,T_FULL
        ld      b,0
        jr      nc,.over
        xor     a
        ld      (SAID),a
        ret
.over:  ld      a,6                     ; how it ended: 1 to 5 as ENDS, 6 the record's end
        sub     b
        ld      (SAID),a
        ex      de,hl
        call    PHRASE
        or      1
        ret
ENDS:   DW      T_MATE,T_STALE,T_FIFTY,T_THREE,T_FEW

FAILED: ld      hl,T_FAIL
STOP:   call    PRINT
        ld      hl,T_KEY
        call    PRINT
.wait:  call    KMREAD
        jr      nc,.wait
RESET:  rst     0                       ; the machine starts anew, with BASIC and all its ROMs
; QUIT: Q, and Q once more
QUIT:   SAY     T_QUIT
        call    KEY
        cp      'Q'
        jr      z,RESET
        jp      TURN
        IF FROMROM
; ROMS: finds the three partner ROMs, whatever their numbers, and copies them to where the disk version loads its files. A partner has the mark
; ROMMARK in its bytes 4 to 15; the last four of them are the same in ROMs of one build alone
ROMS:   ld      hl,PARTS
.part:  ld      a,(hl)                  ; the RAM configuration, or 0
        or      a
        jr      z,.values
        push    hl
        inc     hl
        ld      a,(hl)                  ; the partner's digit
        ld      (ROMMARK + 7),a
        ld      (T_LACKN),a
        ld      c,0
.number: push   bc
        call    ROMSEL                  ; C = the ROM and B = the state before
        push    bc
        ld      hl,ROMMARK
        ld      de,0C004h
        ld      b,12
.same:  ld      a,(de)
        cp      (hl)
        jr      nz,.other
        inc     hl
        inc     de
        djnz    .same
        pop     bc
        pop     hl                      ; (its number)
        pop     hl
        push    bc
        ld      b,7Fh
        ld      a,(hl)
        out     (c),a
        inc     hl
        inc     hl
        ld      e,(hl)                  ; from, to, how many
        inc     hl
        ld      d,(hl)
        inc     hl
        push    de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        inc     hl
        ex      (sp),hl
        ldir
        ld      hl,4010h                ; the network's first 16 bytes gave their place to the mark: they are as the next ones (mkrom.py)
        ld      de,4000h
        ld      c,16
        cp      0C0h
        jr      z,.engine
        ldir
.engine: ld     bc,7FC0h
        out     (c),c
        pop     hl
        pop     bc
        call    ROMDES
        ld      a,'.'
        call    TXTOUT
        jr      .part
.other: pop     bc
        call    ROMDES
        pop     bc
        inc     c
        ld      a,c
        cp      252
        jr      nz,.number
        pop     hl
        ld      hl,T_LACK
        jp      STOP
.values: ld     bc,7FC7h                ; bank 7: empty but for the code that keeps values
        out     (c),c
        ld      hl,4000h
        ld      de,4001h
        ld      bc,37FFh
        ld      (hl),l
        ldir
        ld      hl,VALCODE
        ld      de,4500h
        ld      bc,VALEND - VALCODE
        ldir
        ld      bc,7FC0h
        out     (c),c
        ret
PARTS:  DB      0C0h,'2'
        DW      0C100h,0100h,3F00h
        DB      0C4h,'3'
        DW      0C000h,4000h,4000h
        DB      0C5h,'4'
        DW      0C000h,4000h,4000h
        DB      0
ROMMARK: DB     "CSCHESS?"
        INCBIN  "gen/build.id"          ; four bytes from the engine and the network
VALCODE: INCBIN "gen/values.bin"
VALEND:
        ENDIF

INKS:   DB      0,26,25,15              ; black; bright white; the light squares pastel yellow; the dark ones orange
TTBANK: DB      0C6h
JOYSTICK: DB    0F0h,0F1h,0F2h,0F3h,0E0h,0E0h ; the keys 72 to 77 (manual, appendix I): up, down, left, right, fire 2, fire 1
FILES:  DB      0C0h
        DW      0100h
        DB      "ENGINE.BIN"
        DB      0C4h
        DW      4000h
        DB      "NET1  .BIN"
        DB      0C5h
        DW      4000h
        DB      "NET2  .BIN"
        DB      0C7h
        DW      4000h
        DB      "CACHE .BIN"
        DB      0
AVGS:   DW      5 * 50 - ASIDE, 10 * 50 - ASIDE, 30 * 50 - ASIDE, 60 * 50 - ASIDE ; the levels' averages for the search, in ticks (50.08 a second)
LEVN:   DB      "AVG5S ",0FFh,0,"AVG10 ",0FFh,0,"AVG30 ",0FFh,0,"AVG60 ",0FFh,0
PIECEQ: DB      "QRBN"                  ; as T_KINDS
PIECEN: DB      "N  BRQ"                ; the engine's types 2 to 7
LEV:    DB      1                       ; AVG10
SIDES:  DB      1                       ; bit 0: the visitor has White; bit 1: Black
        MACRO   AT X, Y
        DB      31,X,Y
        ENDM
T_KEY:  AT      7,22
        DB      "Any key starts the machine anew.",0FFh
        IF FROMROM
T_LACK: AT      10,20
        DB      "ROM "
T_LACKN: DB     "2 of 4 is missing.",0FFh
        ENDIF
T_SMALL: AT     7,20
        DB      "This program needs 128 KB.",0FFh
T_FIGURE: DB    15,1
        AT      1,1
        DB      "0123456789",0FFh
T_LOAD: DB      12
        AT      14,12
        DB      "CalcSim Chess"
        AT      14,14
        DB      "loading"
        AT      11,16
        DB      "alpha 3, 30 Dec 2026"
        AT      14,17
        DB      0FFh
; The texts, English and German, each with its place; both blocks are built alike, byte for byte (PHRASE)
T_FIRST:
T_KINDS:
        DB      "QRBN"
        DB      0FFh
T_PAGE:
        DB      12,15,1
        AT      27,1
        DB      "CalcSim Chess"
        AT      27,2
        DB      15,2,"CPC, Xaver V"
        AT      27,3
        DB      "alpha 3,"
        AT      27,4
        DB      "30 Dec 2026"
        DB      15,1
        AT      3,25
        DB      "a  b  c  d  e  f  g  h"
        AT      27,21
        DB      15,2,"O DE    Q quit"
        AT      27,22
        DB      "Arrows, ENTER"
        AT      27,23
        DB      "N new T back  "
        AT      27,24
        DB      "S side L level"
        DB      15,1
        DB      0FFh
T_CLOCK:
        AT      27,7
        DB      "Clock  0:00:00"
        DB      0FFh
T_LEV:
        AT      27,5
        DB      "Level   "
        DB      0FFh
T_SIDES:
        AT      27,6
        DB      "You    "
        DB      0FFh
T_SIDEN:
        DB      "none   "
        DB      0FFh
        DB      "White  "
        DB      0FFh
        DB      "Black  "
        DB      0FFh
        DB      "both   "
        DB      0FFh
T_QUIT:
        AT      27,20
        DB      "Quit? Q     "
        DB      0FFh
T_YOURS:
        AT      27,20
        DB      "Your move   "
        DB      0FFh
T_WHITE:
        AT      27,20
        DB      "White moves "
        DB      0FFh
T_BLACK:
        AT      27,20
        DB      "Black moves "
        DB      0FFh
T_THINK:
        AT      27,20
        DB      "Thinking    "
        DB      0FFh
T_WRONG:
        AT      27,20
        DB      "Wrong square"
        DB      0FFh
T_NO:
        AT      27,20
        DB      "Not legal   "
        DB      0FFh
T_PROMO:
        AT      27,20
        DB      "Q, R, B or N "
        DB      0FFh
T_MATE:
        AT      27,20
        DB      "Checkmate   "
        DB      0FFh
T_STALE:
        AT      27,20
        DB      "Stalemate   "
        DB      0FFh
T_FIFTY:
        AT      27,20
        DB      "50-move draw"
        DB      0FFh
T_THREE:
        AT      27,20
        DB      "Repetition  "
        DB      0FFh
T_FEW:
        AT      27,20
        DB      "Draw        "
        DB      0FFh
T_FULL:
        AT      27,20
        DB      "Record full "
        DB      0FFh
T_CHECK:
        AT      27,19
        DB      "Check "
        DB      0FFh
T_CLEAR:
        AT      27,19
        DB      "      "
        DB      0FFh
T_DEPTH:
        AT      27,16
        DB      "Depth "
        DB      0FFh
T_VALUE:
        AT      27,17
        DB      "Value "
        DB      0FFh
T_FORCED:
        DB      "mate   "
        DB      0FFh
T_TIME:
        AT      27,18
        DB      "Time  "
        DB      0FFh
T_FAIL:
        AT      5,18
        DB      "A file could not be read."
        DB      0FFh
T_LAST:
G_FIRST:
G_KINDS:
        DB      "DTLS"
        DB      0FFh
G_PAGE:
        DB      12,15,1
        AT      27,1
        DB      "CalcSim Chess"
        AT      27,2
        DB      15,2,"CPC, Xaver V"
        AT      27,3
        DB      "alpha 3,"
        AT      27,4
        DB      "30 Dec 2026"
        DB      15,1
        AT      3,25
        DB      "a  b  c  d  e  f  g  h"
        AT      27,21
        DB      15,2,"O EN    Q Ende"
        AT      27,22
        DB      "Pfeile, ENTER"
        AT      27,23
        DB      "N neu T zur",254,"ck"
        AT      27,24
        DB      "S Seite L Zeit"
        DB      15,1
        DB      0FFh
G_CLOCK:
        AT      27,7
        DB      "Uhr    0:00:00"
        DB      0FFh
G_LEV:
        AT      27,5
        DB      "Stufe   "
        DB      0FFh
G_SIDES:
        AT      27,6
        DB      "Sie    "
        DB      0FFh
G_SIDEN:
        DB      "keine  "
        DB      0FFh
        DB      "Wei",252,"   "
        DB      0FFh
        DB      "Schwarz"
        DB      0FFh
        DB      "beide  "
        DB      0FFh
G_QUIT:
        AT      27,20
        DB      "Beenden? Q  "
        DB      0FFh
G_YOURS:
        AT      27,20
        DB      "Ihr Zug     "
        DB      0FFh
G_WHITE:
        AT      27,20
        DB      "Zug: Wei",252,"   "
        DB      0FFh
G_BLACK:
        AT      27,20
        DB      "Zug: Schwarz"
        DB      0FFh
G_THINK:
        AT      27,20
        DB      "Rechnet     "
        DB      0FFh
G_WRONG:
        AT      27,20
        DB      "Feld falsch "
        DB      0FFh
G_NO:
        AT      27,20
        DB      "Unzul",253,"ssig  "
        DB      0FFh
G_PROMO:
        AT      27,20
        DB      "D, T, L, S ? "
        DB      0FFh
G_MATE:
        AT      27,20
        DB      "Schachmatt  "
        DB      0FFh
G_STALE:
        AT      27,20
        DB      "Patt        "
        DB      0FFh
G_FIFTY:
        AT      27,20
        DB      "50 Z",254,"ge: 1/2"
        DB      0FFh
G_THREE:
        AT      27,20
        DB      "Wiederholung"
        DB      0FFh
G_FEW:
        AT      27,20
        DB      "Remis       "
        DB      0FFh
G_FULL:
        AT      27,20
        DB      "Liste voll  "
        DB      0FFh
G_CHECK:
        AT      27,19
        DB      "Schach"
        DB      0FFh
G_CLEAR:
        AT      27,19
        DB      "      "
        DB      0FFh
G_DEPTH:
        AT      27,16
        DB      "Tiefe "
        DB      0FFh
G_VALUE:
        AT      27,17
        DB      "Wert  "
        DB      0FFh
G_FORCED:
        DB      "matt   "
        DB      0FFh
G_TIME:
        AT      27,18
        DB      "Zeit  "
        DB      0FFh
G_FAIL:
        AT      5,18
        DB      "A file could not be read."
        DB      0FFh
G_LAST:
        ASSERT  G_LAST - G_FIRST = T_LAST - T_FIRST
T_BLANK: DB     "               ",0FFh
T_FIVE: DB      "   "
T_TWO:  DB      "  ",0FFh
T_SHORT: DB     "0-0  ",0FFh
T_LONG: DB      "0-0-0",0FFh
; the three letters the machine's character set lacks in English: sharp s, a and u with two dots (drawn for this program), 252 to 254
LETTERS: DB     38h,6Ch,6Ch,78h,6Ch,66h,7Ch,60h, 0CCh,0,78h,0Ch,7Ch,0CCh,76h,0, 66h,0,66h,66h,66h,66h,3Eh,0
        INCLUDE "gen/pieces.inc"
CUR:    DB      14h                     ; e2
FILE:   DB      4
SIXTH:  DB      6
CLOCKON: DB     0                       ; 1: the clock stands on the screen
LANG:   DW      0                       ; how far the texts of the language chosen lie behind the English ones
LASTON: DB      0                       ; 1: the last move's corners are on the board
PROGEND:
; what has no first value
HALF    EQU     PROGEND
FROM    EQU     HALF + 1
MAN     EQU     FROM + 1
PAPER   EQU     MAN + 1
NMOVE   EQU     PAPER + 1               ; half-moves in the list
LINE    EQU     NMOVE + 2
LASTMV  EQU     LINE + 2
IRQ0    EQU     LASTMV + 2
AF2     EQU     IRQ0 + 3
BC2     EQU     AF2 + 2
SPKEEP  EQU     BC2 + 2
STARTED EQU     SPKEEP + 2              ; the engine's clock at the last CATCHUP
SAID    EQU     STARTED + 2
HAVE    EQU     SAID + 1                ; 1: RES holds a search
ENAME   EQU     HAVE + 1
RES     EQU     ENAME + 2
TABLE   EQU     RES + 38                ; the matrices of the characters 252 to 255
FIGURES EQU     TABLE + 32              ; the ten figures, 16 bytes each
DIGITS  EQU     FIGURES + 160           ; the clock: seconds, tens, minutes, tens, hours
BANK    EQU     DIGITS + 6              ; the accounts of the average (BUDGET)
SLACK   EQU     BANK + 2
AVT     EQU     SLACK + 2
STATE   EQU     AVT + 2                 ; the last values; 1 behind it: the move is shortened
LEFTOF  EQU     STATE + 2              ; interrupts till the next second
MARKED  EQU     LEFTOF + 2              ; the firmware's clock when CLOCK last had it
BUF     EQU     MARKED + 2
BUF2    EQU     BUF + 102
SHOWN   EQU     BUF2 + 102
TICKSP  EQU     SHOWN + 64 + 256        ; the interrupt's stack: the firmware asks for 256 bytes (manual, section 8)
MOVES   EQU     TICKSP
VAREND  EQU     MOVES + 3 * MAXNP
        ASSERT  (FROMROM || MOVES <= BUFFER) && VAREND <= 0A600h ; (the list of moves may lie over the buffer: no file is open during a game; ROMs need no buffer)
        DISPLAY "program 8100h-",/H,PROGEND,", its cells to ",/H,VAREND
        IF FROMROM
        SAVEBIN "../build/PROGRAM.BIN",8100h,PROGEND - 8100h
        ELSE
        SAVEBIN "../build/CHESS.BIN",8100h,PROGEND - 8100h
        ENDIF
