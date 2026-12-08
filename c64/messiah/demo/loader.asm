; The suite's loader (project decision 23 Nov 2026: For unto us, Pifa, Glory to God, Rejoice greatly, then the
; credits). Each movement is two files: its player (assembled at $1000, the same code and state for every
; movement, only its data addresses differ) and its data (the movement header at $6000, the music from $6200).
; Between movements the screen goes dark, the KERNAL comes back in and loads the next movement's files from
; drive 8 (the stock loader: 10-45 s; a fast loader or an emulator's warp makes it a few seconds), then the
; engine starts on it as loaded. Lives at $0c00, outside everything that is reloaded or restored.

LDPIECE !byte 0             ; the movement playing: 0 For unto us, 1 Pifa, 2 Glory to God, 3 Rejoice greatly

; the next movement (or, after the last, the credits; then this returns), the previous one, the restart
ldNext  lda LDPIECE
        clc
        adc #1
        jmp ldGo
ldPrev  lda LDPIECE
        beq ldGo            ; (in the first: from its beginning)
        sec
        sbc #1
        jmp ldGo
ldAgain lda #0
; movement A (0-3) from the disk, then the engine as loaded starts on it; A = 4: the credits (returns)
ldGo    sta LDPIECE
        jsr ldKernal
        jsr ldShow
        lda LDPIECE
        cmp #4
        bcc +
        jmp ldCredits
+       jsr ldPiece
        jmp dRestore        ; the engine as loaded, then its start on the new movement

; while the disk works: "LOADING" and the title, grey on black, in the C64's own letters
ldShow  ldx #0
-       lda #32
        sta $0400,x
        sta $0500,x
        sta $0600,x
        sta $06e8,x
        lda #12
        sta $d800,x
        sta $d900,x
        sta $da00,x
        sta $dae8,x
        inx
        bne -
        ldx LDPIECE
        lda ldTLo,x
        sta ldTP+1
        lda ldTHi,x
        sta ldTP+2
        ldx #ldLoadE - ldLoad - 1
-       lda ldLoad,x
        sta $0400 + 11 * 40 + 16,x
        dex
        bpl -
        ldx #39
ldTP    lda $ffff,x
        sta $0400 + 13 * 40,x
        dex
        bpl ldTP
        lda #$14            ; screen $0400, the ROM's letters
        sta $d018
        lda #$08
        sta $d016
        lda #0
        sta $d020
        sta $d021
        lda #1
        sta $cc             ; (the KERNAL's cursor does not blink)
        lda #$1b
        sta $d011
        rts
ldLoad  !scr "loading"
ldLoadE
; the titles, 40 characters each, centred
ldT0    !scr "      for unto us a child is born       "
ldT1    !scr "        pifa  (pastoral symphony)       "
ldT2    !scr "       glory to god in the highest      "
ldT3    !scr "             rejoice greatly            "
ldT4    !scr "           in memoriam roland           "
ldTLo   !byte <ldT0, <ldT1, <ldT2, <ldT3, <ldT4
ldTHi   !byte >ldT0, >ldT1, >ldT2, >ldT3, >ldT4

; the credits: their screen, bitmap and the chorale's player ($8c00-$bf3f), then back into the engine's end
ldCredits
        ldx #8
        jsr ldFile
        jsr ldBack
        lda #$81            ; the interrupts again: CIA 1 timer A (the music), the raster
        sta $dc0d
        lda #$11
        sta $dc0e
        lda #1
        sta $d01a
        lda #BOTTOM
        sta $d012
        lda #$ff
        sta $d019
        cli
        rts

; the two files of movement LDPIECE
ldPiece lda LDPIECE
        asl
        tax
        jsr ldFile
        lda LDPIECE
        asl
        tax
        inx
        jsr ldFile
        jmp ldBack

; file X of the name table: SETNAM, SETLFS (device 8, its own load address), LOAD; on an error the border
; turns red and it tries again
ldFile  stx ldTmp
-       ldx ldTmp
        lda ldLen,x
        ldy ldHi,x
        pha
        lda ldLo,x
        tax
        pla
        jsr $ffbd
        lda #1
        ldx #8
        ldy #1
        jsr $ffba
        lda #0
        jsr $ffd5
        bcc ldFileEnd
        lda #2
        sta $d020
        jmp -
ldFileEnd
        rts                 ; (a headless check's virtual drive loads the file itself and returns here)
ldTmp   !byte 0

; out of the demo, into the KERNAL: no interrupts of ours, the screen dark, the SID silent
ldKernal
        sei
        lda #0
        sta $d01a
        sta $d015
        lda #$ff
        sta $d019
        lda #$7f
        sta $dc0d
        lda $dc0d
        lda #$0b
        sta $d011
        lda #0
        sta $d020
        sta $d418
        lda $dd00
        ora #3
        sta $dd00
        lda #$37
        sta $01
        jsr $ff84           ; IOINIT: the CIAs as the KERNAL expects them (the serial bus)
        jsr $ff8a           ; RESTOR: the KERNAL's vectors
        lda #0
        jsr $ff90           ; SETMSG: no "SEARCHING FOR" (direct mode would print it into the screen)
        cli
        rts

ldBack  sei
        lda #$7f
        sta $dc0d
        lda $dc0d
        lda #$35            ; KERNAL and BASIC out again: our own vectors
        sta $01
        rts

; the files: unto.p unto.d pifa.p pifa.d glory.p glory.d rejoice.p rejoice.d credits
ldN0    !pet "unto.p"
ldN1    !pet "unto.d"
ldN2    !pet "pifa.p"
ldN3    !pet "pifa.d"
ldN4    !pet "glory.p"
ldN5    !pet "glory.d"
ldN6    !pet "rejoice.p"
ldN7    !pet "rejoice.d"
ldN8    !pet "credits"
ldNE
ldLo    !byte <ldN0, <ldN1, <ldN2, <ldN3, <ldN4, <ldN5, <ldN6, <ldN7, <ldN8
ldHi    !byte >ldN0, >ldN1, >ldN2, >ldN3, >ldN4, >ldN5, >ldN6, >ldN7, >ldN8
ldLen   !byte ldN1 - ldN0, ldN2 - ldN1, ldN3 - ldN2, ldN4 - ldN3, ldN5 - ldN4, ldN6 - ldN5, ldN7 - ldN6, ldN8 - ldN7, ldNE - ldN8
