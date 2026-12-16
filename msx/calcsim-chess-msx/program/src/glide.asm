;==============================================================================
; glide.asm - the piece glide (the computer's move) and the dragged piece
;
; After the search, before the move is played, the moving piece glides from
; its square to the target in GLN frames (CalcSim Chess C64's glide, here in SCREEN 7's
; full resolution). Each frame the VDP alone does the work, three block
; commands of 40 x 20 [V9938 Technical Data Book, HMMM and LMMM]:
;   1. HMMM: the save-under (VRAM page 1, y L_SAVE_Y) back to the old place;
;   2. HMMM: the screen at the new place into the save-under;
;   3. LMMM with TIMP: the piece from the atlas (page 1, y L_ATLAS_Y) on top.
; The source square is drawn empty first (GLHIDE), the target is drawn by the
; normal REFRESH after the move. The glide runs after the search and costs it
; nothing; the CPU sends 45 register bytes a frame, the VDP moves the pixels.
;==============================================================================

GLN     EQU 12                  ; frames per glide (0.24 s at 50 Hz, 0.2 s at 60 Hz)

; GLIDE: piece code A from square B to square C (0-63)
;   Clobbers: AF, BC, DE, HL, IX, IY.
GLIDE:  ld      (GLPC),a
        ld      a,c
        ld      (GLTO),a
        ld      a,b
        ld      (GLHIDE),a              ; the source square drawn empty
        call    REFRESH                 ; the source drawn empty before the flight starts
        ld      a,(GLHIDE)
        call    SQXY                    ; HL = x, DE = y
        ld      (GLX0),hl
        ld      (GLY0),de
        ld      a,(GLTO)
        call    SQXY
        ld      (GLX1),hl
        ld      (GLY1),de
        ; steps in 1/64 pixel: (end - start) x 64 / GLN, signed
        ld      hl,(GLX1)
        ld      de,(GLX0)
        call    GLSTEP
        ld      (GLDX),hl
        ld      hl,(GLY1)
        ld      de,(GLY0)
        call    GLSTEP
        ld      (GLDY),hl
        ld      hl,(GLX0)               ; fixed point, 6 fraction bits: 512 x 64 still fits 16
        call    X64                     ; bits, and the steps stay smooth for any distance
        ld      (GLAX),hl
        ld      hl,(GLY0)
        call    X64
        ld      (GLAY),hl
        ld      hl,(GLX0)               ; the save-under holds the empty source square
        ld      (GLPX),hl
        ld      hl,(GLY0)
        ld      (GLPY),hl
        call    GLSAVE
        ld      b,GLN
.f:     push    bc
        halt                            ; one step a frame: the glide's speed follows the frame
        ld      hl,(GLAX)               ; the next place
        ld      de,(GLDX)
        add     hl,de
        ld      (GLAX),hl
        ld      hl,(GLAY)
        ld      de,(GLDY)
        add     hl,de
        ld      (GLAY),hl
        call    GLREST                  ; the old place back
        ld      hl,(GLAX)
        call    D64
        res     0,l                     ; even x (HMMM moves bytes)
        ld      (GLPX),hl
        ld      hl,(GLAY)
        call    D64
        ld      (GLPY),hl
        pop     bc                      ; the last frame: exactly the target
        push    bc
        ld      a,b
        dec     a
        jr      nz,.g1
        ld      hl,(GLX1)
        ld      (GLPX),hl
        ld      hl,(GLY1)
        ld      (GLPY),hl
.g1:    call    GLPUT
        pop     bc
        djnz    .f
        call    GLREST                  ; the target is drawn by REFRESH after the move
        ld      a,0FFh
        ld      (GLHIDE),a
        ret

; GLPUT: save the screen at (GLPX, GLPY), then piece GLPC on top
;   Clobbers: AF, BC, DE, HL, IX, IY.
GLPUT:  call    GLSAVE
        ld      a,(GLPC)
        call    PIDX
        ld      iy,L_ATLAS_Y
        ld      hl,(GLPX)
        ld      de,(GLPY)
        ld      bc,L_SQW
        ld      a,L_SQH
        jp      COPYT

;------------------------------------------------------------------------------
; DRAG: the player's piece under the pointer while the left button holds it
; (built 11 Dec 2026 on the glide's code). Called every frame after POLL, A = its event (kept, with
; B). A drag starts when the button that picked a piece up (MSDOWN = SELSQ)
; is still down and the pointer has left that square: the square is drawn
; empty (GLHIDE) and from then on the piece follows the pointer with the
; glide's three block copies, centred on the pointer's tip, only in frames
; where the pointer moved. Any event but EV_NONE / EV_MOVED, the button up, or
; the selection gone ends it (DRAGEND): the save-under back, the square drawn
; again; the event itself (EV_DROP, EV_UP, ...) then does what it did before.
; REFRESH during a drag takes the piece off and puts it back (board.asm).
;------------------------------------------------------------------------------
DRAG:   push    af
        push    bc
        cp      EV_MOVED + 1            ; only frames with nothing else to do may drag; any
        jp      nc,.end                 ; other event (a drop, a key) ends the drag first
        cp      EV_NONE + 1
        jr      c,.go
        cp      EV_MOVED
        jp      nz,.end
.go:    ld      a,(MSBT)
        rra
        jr      nc,.end                 ; the button is up
        ld      a,(MSDOWN)
        ld      b,a
        ld      a,(SELSQ)
        cp      b
        jr      nz,.end                 ; the press did not pick this piece
        cp      64
        jr      nc,.end
        ld      a,(DRAGON)
        or      a
        jr      nz,.mv
        call    PT2SQ
        ld      hl,MSDOWN
        cp      (hl)
        jr      z,.x                    ; still on its square
        ld      a,(hl)                  ; the start: the square empty, the piece up
        ld      (GLHIDE),a
        call    SQ88
        ld      l,a
        ld      h,HIGH E_BRD
        ld      a,(hl)
        ld      (GLPC),a
        call    REFRESH
        ld      a,1
        ld      (DRAGON),a
        jr      .put
.mv:    ld      hl,(MSX)                ; moved since the last frame?
        ld      de,(DRMX)
        or      a
        sbc     hl,de
        jr      nz,.m1
        ld      a,(MSY)
        ld      hl,DRMY
        cp      (hl)
        jr      z,.x
.m1:    call    GLREST
.put:   ld      hl,(MSX)
        ld      (DRMX),hl
        ld      de,L_SQW / 2            ; the piece centred on the pointer's tip, kept on screen
        ld      bc,512 - L_SQW
        call    .clamp
        res     0,l                     ; even x (HMMM moves bytes)
        ld      (GLPX),hl
        ld      a,(MSY)
        ld      (DRMY),a
        ld      l,a
        ld      h,0
        ld      de,L_SQH / 2
        ld      bc,212 - L_SQH
        call    .clamp
        ld      (GLPY),hl
        call    GLPUT
        jr      .x
.end:   call    DRAGEND
.x:     pop     bc
        pop     af
        ret
; HL = HL - DE, kept in 0 .. BC
.clamp: or      a
        sbc     hl,de
        jr      nc,.c1
        ld      hl,0
.c1:    push    hl
        or      a
        sbc     hl,bc
        pop     hl
        ret     c
        ld      h,b
        ld      l,c
        ret
; DRAGEND: the piece back on its square (no-op without a drag)
;   Clobbers: AF, BC, DE, HL, IX, IY.
DRAGEND:
        ld      a,(DRAGON)
        or      a
        ret     z
        xor     a
        ld      (DRAGON),a
        call    GLREST
        ld      a,0FFh
        ld      (GLHIDE),a
        jp      REFRESH
DRAGON: DB      0               ; 1: a piece follows the pointer
DRMX:   DW      0               ; the pointer at the last drawing
DRMY:   DB      0

; GLSAVE: the screen at (GLPX, GLPY) into the save-under
;   Clobbers: AF, BC, DE, HL, IX, IY.
GLSAVE: ld      ix,(GLPX)
        ld      iy,(GLPY)
        ld      hl,0
        ld      de,L_SAVE_Y
        jr      GLCOPY
; GLREST: the save-under back to (GLPX, GLPY)
;   Clobbers: AF, BC, DE, HL, IX, IY.
GLREST: ld      ix,0
        ld      iy,L_SAVE_Y
        ld      hl,(GLPX)
        ld      de,(GLPY)
GLCOPY: ld      bc,L_SQW
        ld      a,L_SQH
        jp      COPYH

; GLSTEP: HL = (HL - DE) x 64 / GLN, signed
;   Clobbers: AF, BC, DE, HL.
GLSTEP: or      a                       ; the sign apart: the division below is unsigned
        sbc     hl,de
        push    af                      ; the sign
        jr      nc,.p
        ex      de,hl                   ; HL = -HL
        ld      hl,0
        or      a
        sbc     hl,de
.p:     call    X64
        ld      bc,GLN                  ; HL / GLN by subtraction: at most 2,731 rounds, once a glide
        ld      de,0
.d:     or      a
        sbc     hl,bc
        jr      c,.d1
        inc     de
        jr      .d
.d1:    ex      de,hl
        pop     af
        ret     nc
        ex      de,hl                   ; negative again
        ld      hl,0
        or      a
        sbc     hl,de
        ret

; X64: HL x 64. D64: HL / 64 (unsigned)
;   Clobbers: F, HL.
X64:    add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ret
; D64: HL / 64, unsigned (HL:A shifted left twice, then the high bytes).
D64:    ld      a,l
        ld      l,h
        ld      h,0
        add     a,a                     ; HL:A / 64 = (HL:A x 4) / 256
        rl      l
        rl      h
        add     a,a
        rl      l
        rl      h
        ret

GLPC:   DB      0
GLTO:   DB      0
GLHIDE: DB      0FFh                    ; a square REFRESH draws empty, 0FFh none
GLX0:   DW      0
GLY0:   DW      0
GLX1:   DW      0
GLY1:   DW      0
GLDX:   DW      0
GLDY:   DW      0
GLAX:   DW      0
GLAY:   DW      0
GLPX:   DW      0
GLPY:   DW      0
