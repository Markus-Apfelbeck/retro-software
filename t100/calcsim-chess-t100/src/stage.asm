;==============================================================================
; stage.asm - the loading screen: loads the engine and the program track by track, moves the program to C000h, enters it
;
; The screen is the one the IPL leaves, 36 columns by 24 rows, blank: a row there is 37 cells, a colour byte and 36
; characters, from cell 0; a blank with the ninth bit is a solid block (the Tour's asm/loader.z80, OBS). The program's
; last four tracks belong where the boot sector's read routine lies, so they go to 4000h first.
;==============================================================================
        DEVICE  NOSLOT64K
        INCLUDE "hw.inc"
        INCLUDE "fdc.inc"
        INCLUDE "gen/version.inc"
COLS    EQU     37
TRACKS  EQU     8
STEP    EQU     3                       ; cells of the progress line a track
        ORG     STAGE
        ld      sp,9000h
        ld      a,40h
        out     (FD_CTRL),a             ; the motor on again, the disk still turns
        push    bc                      ; the ROM's two bytes, for the program
        ld      a,10                    ; the cursor off (HD46505S register 10, bit 5)
        out     (CRTC_REG),a
        ld      a,20h
        out     (CRTC_DATA),a
        ld      c,0
        ld      de,texts
        call    tlist
        ld      hl,(bar)
        ld      b,TRACKS * STEP
.dots:  ld      a,'.'
        call    vput
        inc     hl
        djnz    .dots
        ld      hl,0
        ld      e,T_ENGINE
.next:  push    de
        push    hl
        ld      b,1
        call    BOOT_READ
        pop     hl
        pop     de
        jr      c,.again
        push    hl
        ld      hl,(bar)
        ld      bc,STEP * 256 + V_BIT8
.blk:   ld      a,' '
        call    vput
        inc     hl
        djnz    .blk
        ld      (bar),hl
        pop     hl
        ld      a,h
        add     a,10h
        ld      h,a
        inc     e
        ld      a,e
        cp      T_ENGINE + TRACKS
        jr      nz,.next
        ASSERT  T_PROG == T_ENGINE + 4
        xor     a
        out     (FD_CTRL),a
        ld      hl,4000h                ; the boot sector has done its work
        ld      de,0C000h
        ld      bc,4000h
        ldir
        pop     bc
        jp      0C600h
; A track not read in the boot sector's five tries: a drive may not have been up to speed. Half a second by the screen's
; retraces, then the same track again, three rounds in all.
.again: ld      a,(rounds)
        dec     a
        ld      (rounds),a
        jr      z,failed
        ld      bc,2000h
.wait:  in      a,(V_STAT)
        and     V_BUSY
        jr      nz,.wait
        dec     bc
        ld      a,b
        or      c
        jr      nz,.wait
        jr      .next
failed: ld      a,e                     ; DISK ERROR, with the cylinder and the side
        and     1
        add     a,'0'
        ld      (errside),a
        ld      a,e
        srl     a
        inc     a
        add     a,'0'                   ; (tracks 2-9: cylinders 2-5)
        ld      (errcyl),a
        xor     a
        out     (FD_CTRL),a
        ld      c,a
        ld      de,errtext
        call    tlist
.stop:  jr      .stop

; tlist: texts at DE, each with its first cell; FFxxh ends the list. The ninth bit from C.
tlist:  ld      a,(de)
        ld      l,a
        inc     de
        ld      a,(de)
        ld      h,a
        inc     de
        inc     a
        ret     z
.t1:    ld      a,(de)
        inc     de
        or      a
        jr      z,tlist
        call    vput
        inc     hl
        jr      .t1
; vput: as VPUT (video.asm)
vput:   push    af
        ld      a,h
        or      V_RD
        out     (V_ADDRH),a
        ld      a,l
        out     (V_ADDRL),a
        pop     af
        out     (V_DATA),a
        ld      a,h
        or      c
        out     (V_ADDRH),a
        in      a,(V_STAT)
.w1:    in      a,(V_STAT)
        and     V_BUSY
        jr      nz,.w1
.w2:    in      a,(V_STAT)
        and     V_BUSY
        jr      z,.w2
        ld      a,h
        or      V_RD
        out     (V_ADDRH),a
        ret
rounds: DB      3
bar:    DW      13 * COLS + 1 + 6
texts:  DW      9 * COLS
        DB      V_COLOUR + YELLOW, 0
        DW      9 * COLS + 1 + 8
        DB      "CalcSim Chess ", VERSION, 0
        DW      11 * COLS + 1 + 13
        DB      " LOADING  ", 0
        DW      0FFFFh
errtext: DW     11 * COLS + 1 + 13
        DB      "DISK ERROR", 0
        DW      15 * COLS + 1 + 9
        DB      "CYLINDER "
errcyl: DB      "0 SIDE "
errside: DB     "0", 0
        DW      0FFFFh
        SAVEBIN "../build/stage.bin", STAGE, $ - STAGE
