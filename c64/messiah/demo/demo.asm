; The Messiah demo, phase 2, first light: colour planes that dissolve into waves and vectors, driven
; by the music player. Our own code, MIT. Assembled together with the shared player, the music data and
; the tables (build/demo-main.asm, written by tools/build_demo.py); entry dStart ($4000).
;
; The picture (STORYBOARD.md, revision 2): three panels, one per SID voice (lead blue, inner orange,
; bass red; where two overlap, a clashing third colour in a dither), stand on the bottom edge; each
; panel's height is its voice's pitch, it sinks when the voice's gate closes. The dissolution level D
; of the section turns the panels' top edges into waves (D 1), their interiors into lines (D 2), and
; leaves only the edge as one continuous vector line (D 3). Raster splits put stacked colour fields
; behind them; in the "Wonderful" blocks the backdrop is raster light (24 bands running through the
; spectrum with the semiquavers), at the summit a fractal of fields in both axes (the screen split
; alternately by vertical and horizontal seams of white light, 2, 4, ... 32 fields, one level more each
; bar; the fields the voices sing are lit); each accented note-on slams one
; whole-screen plane of colour. From "and the government" on the top and bottom borders are open, so
; the fields run beyond the frame. The sprites are, by section, a meander of light (the lead's line),
; a rotating lens (a ring of eight lights) or a sine scroller of light in the open lower border.
;
; Timing: KERNAL and BASIC are banked out and the interrupt vector is our own, so an interrupt is taken
; within a few cycles. The CIA 1 timer calls the player at 100 Hz and lets the raster interrupts in
; (CLI); each raster split comes one line early and waits for its line, so its write lands in the first
; cycles of the line, before the display window (a stable split without a double interrupt). The frame
; interrupt at line 8 (the vertical blank) sets the border and the top colour for the whole frame.

        !cpu 6510

DZP     = $f7               ; two bytes: the screen pointer of the drawing (the player uses $fb/$fc)
DZP2    = $f9               ; two bytes: a second pointer (the scroller's letters)
TZP     = $fd               ; two bytes: the scroller's text pointer
BOTTOM  = 8                 ; the frame interrupt's line: in the vertical blank, so the border and the
                            ; top colour change for the whole visible frame
SCREEN  = $0400
SCREENB = $0800             ; an empty screen: shown during a slam (the whole picture is the background)
D018A   = $1e               ; screen $0400, characters $3800
D018B   = $2e               ; screen $0800, characters $3800
SCREENP = $3400             ; the panels' second screen (double buffering, project decision 25 Nov 2026): the
D018P   = $de               ; panels are drawn into the hidden one of A and P, shown at the next frame boundary
zBuf    = $1b               ; the drawn screen's offset into the per-screen state tables: 0 (A) or 40 (P)
zBufHi  = $1c               ; its address's high-byte offset from screen A: 0 or $30
SCREENC = $0c00             ; the summit's second screen: a fractal level is built in the hidden one
D018C   = $3e               ; screen $0c00, characters $3800
SPNOPS  = 17                ; the split's delay in NOPs (measured with tools/split-timing.ts: writes at 59-65)
; the movement's header (tools/pieces.py), at $6000 in each movement's data file
HDR     = $6000
HDRN    = HDR               ; the sections
HDRFB   = HDR + 1           ; the final chord's beat (two bytes)
HDREND  = HDR + 3           ; the ending: 1 the planes close in on the light-yellow field, 2 they vanish one by one
HDRSTEP = HDR + 4           ; frames an ending step
HDRFAM  = HDR + 5           ; the light's colour family
secBeatLo = HDR + $10
secBeatHi = HDR + $20
secMode = HDR + $30
secD    = HDR + $40
secBack = HDR + $50
secOpen = HDR + $60
secSpr  = HDR + $70
hTab0   = HDR + $80
hTab1   = HDR + $e0
hTab2   = HDR + $140
colColour = HDR + $1a0   ; the colour RAM per column (the panels' colours)
PROMPTROW = $0400 + 12 * 40 + 7
MAXSPL  = 40
D011N   = $1b               ; text, 25 rows, YSCROLL 3
D011O   = $13               ; 24 rows: switched at line 249, the bottom border never closes
OPENLN  = 249
FONT    = $5c00             ; a copy of the character ROM's first 64 characters (the scroller; $5800 since
                            ; 23 Nov 2026 lay under the grown tables and overwrote them at the start)

        * = $4000
dStart  sei
        jsr dSnap           ; the engine as loaded, for each movement's start (dRestore)
        lda #$33            ; the character ROM at $d000: copy the first 64 characters for the scroller
        sta $01
        ldx #0
-       lda $d000,x
        sta FONT,x
        lda $d100,x
        sta FONT + $100,x
        inx
        bne -
        lda #$35            ; KERNAL and BASIC out, I/O in: our own vectors
        sta $01
        lda #<dIrq
        sta $fffe
        lda #>dIrq
        sta $ffff
        lda #<dNmi
        sta $fffa
        lda #>dNmi
        sta $fffb
        lda #0
        sta $3fff           ; the idle byte: the open borders show the background colour only
        ; which SID: voice 3's combined triangle + sawtooth (frequency high byte $02, gate off) reaches
        ; OSC3 bit 7 within about 30,000 cycles on an 8580 and never on a 6581 (the check measured in
        ; components/mos6581/src/chip-detect.test.ts); we poll for about 80,000 cycles
        lda #$02
        sta $d40f
        lda #$30
        sta $d412
        ldx #0
        ldy #24
-       lda $d41b
        bmi dSid8580
        dex
        bne -
        dey
        bne -
        lda #1              ; the 6581: its fallback voicing
        jmp +
dSid8580
        lda #0              ; the 8580: the voicing the music was made for
+       sta dSidRev
        lda HDRFAM          ; the movement's colour family for the light
        sta dSlamI
dSync   lda $d012           ; the music's timer starts at raster line 0: the ticks fall on the same frames on
        bne dSync           ; every machine (23 Nov 2026: started wherever the beam was, a run on x64sc and one
        lda $d011           ; on ours stood a tick apart)
        bmi dSync
        jsr init            ; (it clears the SID)
        lda #$7f
        sta $dc0d           ; CIA 1: interrupts off, then timer A only
        sta $dd0d           ; CIA 2: NMIs off
        lda $dc0d
        lda $dd0d
        lda #$11
        sta $dc0e           ; timer A: force the 100 Hz latch the player's init wrote, start
        lda #$81
        sta $dc0d
        lda #0
        sta $d020
        sta $d021
        sta $d015
        lda #D018A
        sta $d018
        lda #D011N
        sta $d011
        lda #$08
        sta $d016
        jsr dClear
        jsr dClearP
        lda #0              ; the panels: drawn into A first, both screens drawn whole twice
        sta dBuf
        sta zBuf
        sta zBufHi
        lda #2
        sta dRedraw
        ; sprites: the dash, x-expanded, pointers on all three screens
        ldx #7
-       lda #$e8
        sta SCREEN + $3f8,x
        sta SCREENB + $3f8,x
        sta SCREENP + $3f8,x
        dex
        bpl -
        lda #$ff
        sta $d01d
        lda #0
        sta $d017
        sta $d01c
        sta $d01b
        ; the raster interrupt
        lda #BOTTOM
        sta $d012
        lda $d011
        and #$7f
        sta $d011
        lda #1
        sta $d01a
        lda #$ff
        sta $d019
        lda #$ff
        sta dSect
        cli
dMain   lda dFrameFlag      ; the boundaries not yet drawn for (a frame that took longer than a frame is
        beq dMain           ; followed by the ones it missed, so that the per-frame state, the sinking panels,
        dec dFrameFlag      ; the scroller, the flashes, keeps the music's time)
        lda $d012           ; the drawing's raster time, for the budget (read by the render tool)
        sta dT0
        lda $d011
        sta dT0H
        jsr dFrame
        lda $d012
        sta dT1
        lda $d011
        sta dT1H
        jmp dMain

; ---------------------------------------------------------------- the interrupts
dNmi    rti
dIrq    pha
        txa
        pha
        tya
        pha
        lda $d019
        and #1
        bne dRaster
        lda $dc0d           ; the music: acknowledge, let the raster in, play one tick
        cli
        jsr dPlay
dIrqEnd pla
        tay
        pla
        tax
        pla
        rti
dRaster sta $d019
        jmp dBottom         ; (only the frame interrupt comes this way; the splits take dSpFast)
; A split: its interrupt comes one line early through its own entry, dSpFast, whose value and register the
; split before has written in (dSpArm). Nothing comes before the write but a fixed delay, so it lands in
; the line before's right border and horizontal blank (cycles 59-65), where it is never seen; where the
; lens's sprites hold the CPU from cycle 55 it lands at 11-14 of the split's line, unseen too. Then the
; bookkeeping. (23 Nov 2026: written at the split line's own start, a write landed at cycles 17-47 when
; sprites or the frame interrupt delayed it, the band's edge blinking; polling from two lines early cost two
; lines a split. tools/split-timing.ts measures every write.)
dSpFast pha
        lda $d019
        bpl dSpCia          ; the music's interrupt (CIA 1): its usual entry
        !for i, 1, SPNOPS { nop }
dSpVal  lda #$00
dSpReg  sta $d021
        lda #1
        sta $d019
        txa
        pha
        tya
        pha
        ldx dSplitI
        inx
        stx dSplitI
        cpx dSplitN
        bcs +
        jsr dSpArm
        jmp dIrqEnd
+       lda #<dIrq          ; the last split: the frame interrupt next, through the usual entry
        sta $fffe
        lda #>dIrq
        sta $ffff
        lda #BOTTOM
        sta $d012
        jmp dIrqEnd
dSpCia  pla
        jmp dIrq
; arm split X: its value and register into dSpFast, the entry, its line - 1; when that line has come
; already (its interrupt may never fire), the write at once
dSpArm  lda dSplitC,x
        sta dSpVal+1
        lda dSplitK,x
        tay
        lda dSpRegLo,y
        sta dSpReg+1
        lda #<dSpFast
        sta $fffe
        lda #>dSpFast
        sta $ffff
        lda dSplitL,x
        sec
        sbc #1
        sta $d012
        cmp $d012
        beq +
        bcc +
        rts
+       lda dSplitC,x       ; late: now
        ldy dSplitK,x
        bne ++
        sta $d021
        jmp +++
++      sta $d011
+++     lda #1
        sta $d019
        inx
        stx dSplitI
        cpx dSplitN
        bcc dSpArm
        lda #<dIrq
        sta $fffe
        lda #>dIrq
        sta $ffff
        lda #BOTTOM
        sta $d012
        rts
dSpRegLo !byte $21, $11     ; kind 0: the background; kind 1: the border split ($d011, 24 rows)
dBottom lda dPending        ; the frame boundary: the new colours and screen first (the list's copy
        beq +               ; below takes up to 13 lines; written after it, the top colour landed
        ldx dPubSel         ; mid-line at line 22, in the open top border; the set the frame published)
        lda dNewTop,x
        sta dTop
        lda dNewBorder,x
        sta dBorder
        lda dNewD018,x
        sta dD018
        lda dNewSpr,x
        sta $d015
        lda dNewD011,x
        sta dD011
        lda dNewD016,x
        sta dD016
        lda dNewBank,x
        sta dBank
+       lda dD011           ; the frame's mode, 25 rows (the border split reopens it at 249)
        sta $d011
        lda dD016
        sta $d016
        lda $dd00           ; the VIC-II's bank (bank 2 for the credits)
        and #$fc
        ora dBank
        sta $dd00
        lda dTop
        sta $d021
        lda dBorder
        sta $d020
        lda dD018
        sta $d018
        lda dFrameFlag      ; one more boundary to draw for (at most 3 waiting)
        cmp #3
        bcs +
        inc dFrameFlag
+       inc dFrameCount
        lda dPending        ; then the new split list, its first entry first
        beq dNoCopy
        ldx dPubSel
        lda dNewN,x
        sta dSplitN
        beq +
        lda dPubBase,x
        tax
        ldy #0
-       lda dNewL,x
        sta dSplitL,y
        lda dNewC,x
        sta dSplitC,y
        lda dNewK,x
        sta dSplitK,y
        inx
        iny
        cpy dSplitN
        bne -
+       lda #0
        sta dPending
dNoCopy lda #0
        sta dSplitI
        lda dSplitN
        beq +
        ldx #0
        jsr dSpArm
        jmp dIrqEnd
+       lda #BOTTOM
        sta $d012
        jmp dIrqEnd


; ---------------------------------------------------------------- one frame of drawing
dFrame  lda #0              ; after an overrun the last picture may still wait for its boundary: when the
        sta dSkip           ; screen to draw is the one on display, this frame leaves the panels as they are
        lda dPending        ; (everything else, the colours, the sprites, the music's state, keeps every frame)
        beq dFrGo
        ldx dBuf
        lda dBufD018,x
        cmp dD018
        bne dFrGo
        inc dSkip
dFrGo
        inc dDrawCount       ; pictures drawn (the render tool compares it with the frames shown)
        lda dEndStage       ; the prompt: any key (or the joystick in port 1) starts the demo again
        cmp #4
        bne +
        lda #0
        sta $dc00
        lda $dc01
        cmp #$ff
        beq +
        jmp ldAgain
+       jsr dKeys
        jsr dSection
        jsr dEnd
        jsr dVoices
        jsr dSlam
        jsr dWavePhase
        jsr dSplits
        jsr dSprites
        lda dMode
        cmp #4              ; the final chord, the credits, the prompt: nothing to draw
        bcs +
        lda dSkip
        bne +
        jsr dPanels
        lda dFrameFlag      ; overran into the next frame: its screen at once (the colours follow at the
        beq +               ; next boundary) when the beam is outside the picture (the upper border, line
        lda $d011           ; < 48, or the lower one, line >= 251), else at the next boundary
        bmi ++
        lda $d012
        cmp #251
        bcs ++
        cmp #48
        bcs +
++      lda dFrD018
        sta dD018
        sta $d018
+       jsr dPublish
        lda #1
        sta dPending
        rts

; the frame's values (colours, screen, sprites, the split list) into the free one of the two published sets,
; then that set selected with one store: a boundary in between takes the other, complete set (a frame started
; early, after an overrun, never mixes its values into the ones still pending)
dPublish
        lda dPubSel
        eor #1
        tax
        lda dFrTop
        sta dNewTop,x
        lda dFrBorder
        sta dNewBorder,x
        lda dFrD018
        sta dNewD018,x
        lda dFrSpr
        sta dNewSpr,x
        lda dFrD011
        sta dNewD011,x
        lda dFrD016
        sta dNewD016,x
        lda dFrBank
        sta dNewBank,x
        lda dFrN
        sta dNewN,x
        beq +
        lda dPubBase,x
        tax
        ldy #0
-       lda dFrL,y
        sta dNewL,x
        lda dFrC,y
        sta dNewC,x
        lda dFrK,y
        sta dNewK,x
        inx
        iny
        cpy dFrN
        bne -
+       lda dPubSel
        eor #1
        sta dPubSel
        rts

; the section from the player's beat counter (beatLo/Hi counts the beats begun)
dSection
        lda beatLo
        sec
        sbc #1
        sta dBeatLo
        lda beatHi
        sbc #0
        sta dBeatHi
        bcs +
        lda #0
        sta dBeatLo
        sta dBeatHi
+       ldx #0
-       inx
        cpx HDRN
        beq +
        lda dBeatLo
        cmp secBeatLo,x
        lda dBeatHi
        sbc secBeatHi,x
        bcs -               ; beat >= the section's start: keep looking
+       dex
        cpx dSect
        beq dSecSame
        stx dSect
        lda dMode           ; leaving the summit's fractal: clear the screens and the colour RAM
        cmp #2
        bne dSecNew
        txa
        pha
        jsr dClear
        pla
        tax
dSecNew lda secMode,x
        sta dMode
        lda secD,x
        sta dD
        jsr hcWaveSel       ; (the half-columns' wave table of this D; X kept)
        lda dD
        lsr
        ror
        ror                 ; D * 64
        sta dD64
        lda secBack,x
        sta dBack
        tay                 ; the section's border: its top field's colour, or in the light the first
        lda backTop,y       ; colour of the movement's family
        sta dSecBorder
        lda secMode,x
        cmp #1
        bne +
        lda dSlamI
        asl
        sta dTmp2
        asl
        clc
        adc dTmp2
        tay
        lda ramp,y
        sta dSecBorder
+       ldx dSect
        lda secOpen,x
        sta dOpen
        lda secSpr,x
        sta dSpr
        lda secBeatLo,x
        sta dSecBeat
        lda #2              ; both panel screens drawn whole
        sta dRedraw
dSecSame
        rts

; the voices: a panel's height is its pitch while the gate is open; it sinks 3 px a frame when closed
dVoices ldx #0
-       lda ctrl,x
        and #1
        beq dSink
        lda arpN,x
        beq dSink
        txa
        asl
        asl
        tay
        lda arpNote,y
        tay
        cpx #1
        beq +
        bcs ++
        lda hTab0,y
        jmp dSetH
+       lda hTab1,y
        jmp dSetH
++      lda hTab2,y
dSetH   sta dCur,x
        jmp dVNext
dSink   lda dCur,x
        sec
        sbc #3
        bcs +
        lda #0
+       sta dCur,x
dVNext  inx
        cpx #3
        bne -
        ; the lead's line for the meander
        inc dHist
        lda dHist
        and #63
        sta dHist
        tay
        lda dCur
        sta dHistBuf,y
        rts

; an accented note-on (the acclamations) starts a slam
dSlam   lda accentCount
        cmp dLastAcc
        beq +
        sta dLastAcc
        lda dMode
        beq +
        lda #13             ; 8 frames of the plane, then 4 of its colour in the border round the light
        sta dFlash
        inc dSlamI
        lda dSlamI
        cmp #NSLAM
        bcc +
        lda #0
        sta dSlamI
+       rts

; the waves move with the music: 8 steps a semiquaver
dWavePhase
        lda beatLo
        asl
        asl
        clc
        adc pos16
        sta dSixteenth
        asl
        asl
        asl
        sta dTmp
        lda phaseHi
        lsr
        lsr
        lsr
        lsr
        lsr
        clc
        adc dTmp
        sta dPhase
        rts

; the backdrop for the next frame: the section's fields, the raster light, the fractal or a slam; then
; every entry is a colour split, and with open borders the border split at line 249 ends the list
dSplits jsr dSplitsBody
        ldx #0              ; the entries' kind: 0, the background only
        lda dOpen
        beq +
        lda dSecBorder      ; open borders: the side borders one calm colour a section (project decision
        sta dFrBorder      ; 24 Nov 2026: no changes on the beat, not even at a slam), written once a
+       stx dTmp            ; frame in the vertical blank (never a border write in a visible line)
        ldy #0
-       cpy dFrN
        beq +
        lda dTmp
        sta dFrK,y
        iny
        bne -
+       lda dOpen
        beq +
        lda #OPENLN
        sta dFrL,y
        lda dFrD011        ; the frame's mode with 24 rows
        and #$f7
        sta dFrC,y
        lda #1
        sta dFrK,y
        iny
        sty dFrN
+       rts

dSplitsBody
        ldx dBuf            ; the panels' screen drawn this frame (A after the final chord), or when this
        lda dMode           ; frame leaves the panels, the one drawn last
        cmp #4
        bcs +
        lda dSkip
        beq +
        txa
        eor #1
        tax
+       lda dBufD018,x
        sta dFrD018 
        lda #D011N          ; text mode in bank 0 (the credits set their own)
        sta dFrD011
        lda #$08
        sta dFrD016
        lda #3
        sta dFrBank
        lda #0
        sta dFrBorder
        lda dFlash
        beq dNoFlash
        dec dFlash
        lda dFlash
        cmp #4
        bcc dFading
        ldx dSlamI          ; the plane: the whole screen one colour, border included
        lda slams,x
        sta dFrTop
        sta dFrBorder
        lda #D018B
        sta dFrD018 
        lda #0
        sta dFrN
        rts
dFading ldx dSlamI          ; then the plane breaks: the border keeps its colour for a few frames
        lda slams,x
        sta dFrBorder
dNoFlash
        lda dMode
        bne dLight
        ; the section's stacked fields
        ldx dBack
        lda backTop,x
        sta dFrTop
        lda backN,x
        sta dFrN
        txa
        asl
        asl
        tax
        ldy #0
-       cpy dFrN
        beq +
        lda backLine,x
        sta dFrL,y
        lda backCol,x
        sta dFrC,y
        inx
        iny
        bne -
+       rts
dLight  lda dMode
        cmp #5
        bne +
        lda #$38            ; the credits: their bitmap in bank 2 ($a000), the screen at $8c00, hires
        sta dFrD018 
        lda #$3b
        sta dFrD011
        lda #$08
        sta dFrD016
        lda #1
        sta dFrBank
        sta dFrTop         ; white round them
        lda #0
        sta dFrN
        rts
+       cmp #4
        bne +
        lda #$14            ; the prompt: screen A with the ROM's letters, all black round it
        sta dFrD018 
        lda #0
        sta dFrTop
        sta dFrN
        rts
+       cmp #6
        bne +
        lda #1              ; the final chord: the planes close in on white gaps; then dark
        ldx dEndStage
        cpx #2
        bcc ++
        lda #0
++      sta dFrTop
        lda #0
        sta dFrN
        rts
+       ; the raster light: 12 bands of 16 lines in the acclamation's colour family; black when the choir and
        ; the orchestra rest (all three gates closed for 8 frames: a breath, not a re-articulation)
        lda ctrl
        ora ctrl+1
        ora ctrl+2
        and #1
        beq +
        lda #0
        sta dRestN
        jmp ++
+       lda dRestN
        cmp #8
        bcs +
        inc dRestN
        jmp ++
+       lda #0
        sta dFrTop
        sta dFrN
        rts
++      lda dSlamI          ; the family of this acclamation: ramp + 6 * dSlamI
        asl
        sta dTmp2
        asl
        clc
        adc dTmp2
        sta dTmp2
        lda dSixteenth      ; a step every two semiquavers: calm
        lsr
        jsr dMod
        tax
        clc
        adc dTmp2
        tay
        lda ramp,y
        sta dFrTop
        ldy #0
        lda #63
        sta dTmp
-       lda dTmp
        sta dFrL,y
        clc
        adc #16
        sta dTmp
        inx
        cpx #NRAMP
        bcc +
        ldx #0
+       txa
        clc
        adc dTmp2
        sty dTmp3
        tay
        lda ramp,y
        ldy dTmp3
        sta dFrC,y
        iny
        cpy #12
        bne -
        sty dFrN
        rts
dMod    ; A mod NRAMP
-       cmp #NRAMP
        bcc +
        sbc #NRAMP
        jmp -
+       rts

dConvStep !byte 0           ; the final chord: the step of the planes closing in (0-8)
dSecBorder !byte 0         ; the border's colour for this section (open borders)
dEndStage !byte 0          ; 0 playing, 1 the planes closing in, 2 dark, 3 the credits, 4 the prompt
dEndT   !byte 0

; the end: at the final chord the planes close in on a light-yellow field or vanish (a step every HDRSTEP frames);
; dark; when the music has ended and a second has passed, the credits with the chorale; then the prompt
dEnd    lda dEndStage
        bne dEndOn
        lda dBeatHi
        cmp HDRFB + 1
        bcc dEndX
        bne +
        lda dBeatLo
        cmp HDRFB
        bcc dEndX
+       jsr dToA
        lda #1              ; the final chord: the planes take the screen and close in, or vanish
        sta dEndStage
        lda #6
        sta dMode
        lda #0
        sta dEndT
        sta dConvStep
        lda HDREND
        cmp #1
        bne dEndX           ; (vanishing: the planes stay as they are until the first step)
        jsr dConverge
dEndX   rts
dEndOn  cmp #1
        bne dEnd2
        inc dEndT
        lda dEndT
        cmp HDRSTEP
        bcc dEndX
        lda #0
        sta dEndT
        lda HDREND
        cmp #1
        beq dEndCv
        ldx dConvStep       ; vanishing: the next panel's columns empty
        cpx #3
        bcs +
        inc dConvStep
        jmp dVanish
dEndCv  inc dConvStep
        lda dConvStep
        cmp #NCONV
        bcs +
        jmp dConvClear
+       lda #2              ; the light-yellow field held, then dark
        sta dEndStage
        jmp dClear
dEnd2   cmp #2
        bne dEnd3
        lda done            ; the player: every voice has ended
        beq dEndX
        inc dEndT
        lda dEndT
        cmp #50
        bcc dEndX
        jsr ldNext          ; the next movement (it does not come back here), or after the last, the credits
dCreditsStart
        sei                 ; the credits: their screen, the chorale (quietly) from its own player
        lda #0
        sta $bfff           ; the idle byte of bank 2 (the open lower border shows the background)
        lda dSidRev
        jsr CHINIT
        lda #<CHPLAY
        sta dPlayVec
        lda #>CHPLAY
        sta dPlayVec+1
        cli
        lda #0
        sta dEndT
        lda #3
        sta dEndStage
        lda #5
        sta dMode
        rts
dEnd3   cmp #3              ; the credits: when the chorale has ended and two seconds have passed, the prompt
        bne dEndX3
        lda CHDONE
        beq dEndX3
        inc dEndT
        lda dEndT
        cmp #100
        bcc dEndX3
        jsr dPrompt
        lda #4
        sta dEndStage
        sta dMode
        rts
dEndX3  rts
; the final chord's picture, step dConvStep (tools/demo_tables.py convTab: five rectangles a step, column,
; row, width, height, colour): screen A empty (the white gaps), the rectangles in the full glyph
dConverge
        jsr dClear
        lda dConvStep       ; the step's rectangles at convTab + 25 * step
        asl
        asl
        asl
        sta dTmp            ; 8 * step
        asl
        clc
        adc dTmp            ; 24 * step
        adc dConvStep       ; 25 * step
        sta dTmp4
        ldx #0
dCvRect stx dTmp3
        txa
        asl
        asl
        clc
        adc dTmp3           ; 5 * rectangle
        adc dTmp4
        tay
        lda convTab + 2,y   ; width 0: none
        beq dCvNext
        sta dTmp2
        lda convTab + 3,y
        sta dTmp
        lda convTab + 4,y
        sta dCvCol+1
        lda convTab + 1,y   ; the first row
        tax
        lda convTab,y       ; the first column
        sta dCvX+1
-       lda rowLo,x
        clc
dCvX    adc #0
        sta DZP
        lda rowHi,x
        adc #0
        sta DZP+1
        sta DZP2+1
        lda DZP
        sta DZP2
        lda DZP2+1
        clc
        adc #($d800 - SCREEN) >> 8
        sta DZP2+1
        ldy dTmp2
        dey
--      lda #8              ; the full glyph
        sta (DZP),y
dCvCol  lda #0
        sta (DZP2),y
        dey
        bpl --
        inx
        dec dTmp
        bne -
dCvNext ldx dTmp3
        inx
        cpx #5
        bne dCvRect
        rts

; a later step: the cells the planes leave become empty (row runs clrIdx[step-1] .. clrIdx[step]-1 of
; clrCol, clrRow, clrW)
dConvClear
        ldx dConvStep
        lda clrIdx - 1,x
        sta dTmp3
        lda clrIdx,x
        sta dTmp4
dCcRun  ldy dTmp3
        cpy dTmp4
        bcs dCcDone
        ldx clrRow,y        ; the row
        lda rowLo,x
        clc
        adc clrCol,y        ; + the column
        sta DZP
        lda rowHi,x
        adc #0
        sta DZP+1
        lda clrW,y          ; the width
        tay
        dey
        lda #0
dCcCell sta (DZP),y
        dey
        bpl dCcCell
        inc dTmp3
        jmp dCcRun
dCcDone rts

; a vanishing step X (0-2): the columns vanC0[X] .. + vanW[X] empty in all 25 rows
dVanish ldx dConvStep
        dex
        lda vanC0,x
        sta dTmp
        lda vanW,x
        sta dTmp2
        ldx #24
dVnRow  lda rowLo,x
        clc
        adc dTmp
        sta DZP
        lda rowHi,x
        adc #0
        sta DZP+1
        ldy dTmp2
        dey
        lda #0
dVnCell sta (DZP),y
        dey
        bpl dVnCell
        dex
        bpl dVnRow
        rts

; the arrow keys during the movements (project decision 24 Nov 2026): right the next movement (after the
; last, the credits), left the previous one (in the first, from its beginning). The cursor key: right is
; CRSR, left is SHIFT and CRSR. Only once the keys have been released since the movement began (dKeyArmed),
; so that a held key does not skip on through the movements
dKeys   lda dEndStage
        cmp #3
        bcs dKeyX           ; (the credits and the prompt: the prompt's own key)
        lda #$fe            ; column 0: CRSR left/right is row 2
        sta $dc00
        lda $dc01
        and #$04
        beq +
        lda #1              ; released: armed
        sta dKeyArmed
dKeyX   lda #$ff
        sta $dc00
        rts
+       lda dKeyArmed
        beq dKeyX
        lda #$fd            ; column 1: the left SHIFT is row 7
        sta $dc00
        lda $dc01
        and #$80
        beq dKeyPrev
        lda #$bf            ; column 6: the right SHIFT is row 4
        sta $dc00
        lda $dc01
        and #$10
        beq dKeyPrev
        lda #$ff
        sta $dc00
        lda LDPIECE         ; right: the next movement, or after the last the credits
        cmp #3
        bcs +
        jmp ldNext
+       lda #4
        jsr ldGo
        pla                 ; (out of dKeys: the credits begin as at the music's end)
        pla
        lda #0
        sta dEndT
        jmp dCreditsStart
dKeyPrev
        lda #$ff
        sta $dc00
        jmp ldPrev
dKeyArmed !byte 0

; the music player in use: the Messiah's, then the credits' chorale (a second copy at CHINIT)
dPlay   jmp (dPlayVec)
dPlayVec !word play

; the prompt: screen A blank (the ROM's letters: $d018 $14), one quiet line in grey
dPrompt ldx #0
-       lda #32
        sta SCREEN,x
        sta SCREEN + $100,x
        sta SCREEN + $200,x
        sta SCREEN + $2e8,x
        lda #12
        sta $d800,x
        sta $d900,x
        sta $da00,x
        sta $dae8,x
        inx
        bne -
        ldx #dPromptEnd - dPromptText - 1
-       lda dPromptText,x
        sta PROMPTROW,x
        dex
        bpl -
        rts
dPromptText
        !scr "press any key to restart"
dPromptEnd

; the sprites, by section: none, the meander, the lens or the scroller
dSprites
        lda dMode
        cmp #4              ; the final chord's planes, the credits, the prompt: no sprites
        bcs dSprOff
        cmp #1
        bne +
        lda dSpr            ; in the raster light only the lens stays
        cmp #2
        bne dSprOff
        jmp dLens
+       lda dSpr
        bne +
dSprOff lda #0
        sta dFrSpr
        rts
+       cmp #2
        bne +
        jmp dLens
+       cmp #3
        bne +
        jmp dScroll
+       ; the meander: eight dashes across the screen, each the lead's height some frames ago
        lda #$e8
        jsr dSprPtr
        lda #$ff
        sta $d01d
        lda #0
        sta $d017
        lda #$ff
        sta dFrSpr
        lda #0
        sta dTmp            ; the x MSBs
        ldx #0
-       txa                 ; x = 28 + 40 * i
        asl
        asl
        asl
        sta dTmp2
        asl
        asl
        clc
        adc dTmp2
        clc
        adc #28
        sta dTmp2
        txa
        asl
        tay
        lda dTmp2
        sta $d000,y
        cpx #6              ; i >= 6: x >= 268, the MSB
        bcc +
        lda dBit,x
        ora dTmp
        sta dTmp
+       lda dHist           ; y = 240 - the height i * 5 frames ago
        sec
        sbc dMul5,x
        and #63
        sty dTmp3
        tay
        lda dHistBuf,y
        ldy dTmp3
        cmp #4
        bcs +
        lda #0              ; silent: off screen
        sta $d001,y
        jmp ++
+       eor #$ff
        sec
        adc #240
        sta $d001,y
++      jsr dSprCol
        inx
        cpx #8
        bne -
        lda dTmp
        sta $d010
        rts

; the lens: a ring of eight lights round the centre, turning once in two bars
dLens   lda #$e9
        jsr dSprPtr
        lda #$ff            ; 16 x 16 lights
        sta $d01d
        sta $d017
        lda #0
        sta $d010
        lda #$ff
        sta dFrSpr
        ldx #0
-       txa
        asl
        asl
        asl
        asl
        asl                 ; i * 32
        clc
        adc dPhase
        tay
        lda lensX,y
        clc
        adc #176
        sta dTmp
        lda lensY,y
        clc
        adc #142
        sta dTmp2
        txa
        asl
        tay
        lda dTmp
        sta $d000,y
        lda dTmp2
        sta $d001,y
        jsr dSprBright
        inx
        cpx #8
        bne -
        rts

; the scroller: the words and the credits, one letter a sprite, 40 pixels apart, on a sine in the open
; lower border (x- and y-expanded; the letter in sprite rows 10-17, so it shows on lines 252-282)
dScroll lda dScrInit
        bne +
        lda #1
        sta dScrInit
        lda #<scrollText
        sta TZP
        lda #>scrollText
        sta TZP+1
        lda #0
        sta dScrX
        jsr dLetters
+       lda dScrX
        clc
        adc #2
        sta dScrX
        cmp #40
        bcc +
        sec
        sbc #40
        sta dScrX
        inc TZP             ; the next letter first
        bne ++
        inc TZP+1
++      ldy #0
        lda (TZP),y
        cmp #$ff
        bne ++
        lda #<scrollText
        sta TZP
        lda #>scrollText
        sta TZP+1
++      jsr dLetters
+       ldx #7
-       txa
        clc
        adc #$ea
        sta SCREEN + $3f8,x
        sta SCREENB + $3f8,x
        sta SCREENP + $3f8,x
        dex
        bpl -
        lda #$ff
        sta $d01d
        sta $d017
        sta dFrSpr
        lda #0
        sta dTmp            ; MSBs
        ldx #0
-       txa                 ; x = 32 + 40 * i - scroll (16 bits: the MSB)
        asl
        asl
        asl
        sta dTmp2
        asl
        asl
        clc
        adc dTmp2
        sta dTmp2           ; 40 * i, low byte
        lda #0
        cpx #7
        bcc +
        lda #1              ; 280 >= 256
+       sta dTmp3
        lda dTmp2
        clc
        adc #32
        sta dTmp2
        bcc +
        inc dTmp3
+       lda dTmp2
        sec
        sbc dScrX
        sta dTmp2
        bcs +
        dec dTmp3
+       txa
        asl
        tay
        lda dTmp2
        sta $d000,y
        lda dTmp3
        beq +
        lda dBit,x
        ora dTmp
        sta dTmp
+       lda dTmp2           ; y = 232 + the sine at (x / 4 + phase), 0..15
        lsr
        lsr
        clc
        adc dPhase
        and #63
        sty dTmp4
        tay
        lda sinTab,y
        ldy dTmp4
        lsr
        lsr
        lsr
        lsr
        clc
        adc #232
        sta $d001,y
        jsr dSprBright
        inx
        cpx #8
        bne -
        lda dTmp
        sta $d010
        rts
; the eight letters from the text pointer into the sprite blocks (rows 10-17, first byte of each row)
dLetters
        ldx #0
--      txa
        tay
        lda (TZP),y
        cmp #$ff
        bne +
        lda #32
+       sta dTmp2           ; the screen code: FONT + code * 8
        lda #0
        sta dTmp3
        lda dTmp2
        asl
        rol dTmp3
        asl
        rol dTmp3
        asl
        rol dTmp3
        clc
        adc #<FONT
        sta DZP
        lda dTmp3
        adc #>FONT
        sta DZP+1
        txa                 ; the sprite block: LETTERS + i * 64 + 30
        lsr
        lsr
        clc
        adc #>LETTERS
        sta DZP2+1
        txa
        and #3
        asl
        asl
        asl
        asl
        asl
        asl
        clc
        adc #<(LETTERS + 30)
        sta DZP2
        bcc +
        inc DZP2+1
+       ldy #0
-       lda (DZP),y
        sty dTmp4
        pha
        tya                 ; row r -> offset r * 3
        asl
        adc dTmp4
        tay
        pla
        sta (DZP2),y
        ldy dTmp4
        iny
        cpy #8
        bne -
        inx
        cpx #8
        bne --
        rts
; A = the sprite block: into the screens' pointers
dSprPtr ldx #7
-       sta SCREEN + $3f8,x
        sta SCREENB + $3f8,x
        sta SCREENP + $3f8,x
        dex
        bpl -
        rts
; X = sprite: a bright colour, moving through the eight with the beats
dSprBright
        txa
        clc
        adc dBeatLo
        and #7
        tay
        lda dBrightTab,y
        sta $d027,x
        rts
; X = sprite: its colour from the spectrum, moving with the frames
dSprCol txa
        asl
        clc
        adc dFrameCount
        lsr
        jsr dMod
        tay
        lda ramp,y
        bne +
        lda #1
+       sta $d027,x
        rts

; the panels: columns 2-37, only the rows whose glyph changes (all of them after a section change)
dPanels lda dD              ; the panels: straight-line code per column, generated (tools/halfcols.py, at $1600);
        cmp #2              ; D 0 and D 1 in half-columns, D 2 and D 3 in whole columns (their rows drawn here)
        bcs +
        jmp dPanelsHalf
+       jmp dPanelsFull

; one column's rows (D 2 and D 3), from hcFull: X = dCol, dE = its new edge, dOv = 0 or 9 (an overlap)
dPDraw  lda dD              ; D 3: one continuous vector line instead of filled planes
        cmp #3
        bne +
        jmp dP3
+       lda dRedraw         ; the common case: the old and the new edge in one row, that row's glyph alone
        bne dPSlow
        lda dE
        eor dOld,x
        cmp #8
        bcs dPSlow
        lda dE
        sta dOld,x
        lsr
        lsr
        lsr
        tax                 ; the row k (from the bottom)
        lda rowLoK,x
        clc
        adc dCol
        sta DZP
        lda rowHiK,x
        adc zBufHi
        sta DZP+1
        lda dD              ; its glyph: glyphTab + (D * 2 + overlap) * 9 + the edge's rows in it
        asl
        sta dTmp
        asl
        asl
        asl
        clc
        adc dTmp
        adc dOv
        sta dTmp
        lda dE
        and #7
        clc
        adc dTmp
        tay
        lda glyphTab,y
        ldy #0
        sta (DZP),y
        rts
dPSlow  lda dD              ; the glyphs: base (D * 2 + overlap) * 9; full, partial and empty
        asl
        sta dTmp
        asl
        asl
        asl
        clc
        adc dTmp
        clc
        adc dOv
        tay
        lda glyphTab,y
        sta dGEmpty
        lda glyphTab+8,y
        sta dGFull
        lda dE
        and #7
        sta dTmp
        tya
        clc
        adc dTmp
        tay
        lda glyphTab,y
        sta dGPart
        lda dE
        lsr
        lsr
        lsr
        sta dFull
        ; the rows k (0 = the bottom row) from lo to hi
        lda dRedraw
        beq +
        lda #0
        sta dLo
        lda #24
        sta dHi
        jmp dPRows
+       lda dE
        cmp dOld,x
        bcc +
        lda dOld,x
        sta dLo
        lda dE
        sta dHi
        jmp ++
+       sta dLo
        lda dOld,x
        sta dHi
++      lda dLo
        lsr
        lsr
        lsr
        sta dLo
        lda dHi
        lsr
        lsr
        lsr
        cmp #25
        bcc +
        lda #24
+       sta dHi
dPRows  lda #24             ; the pointer: row 24 - lo, this column; then 40 bytes up a row
        sec
        sbc dLo
        tay
        lda rowLo,y
        clc
        adc dCol
        sta DZP
        lda rowHi,y
        adc zBufHi
        sta DZP+1
        ldx dLo
        ldy #0
dPRow   cpx dFull
        bcc dRFull
        bne dREmpty
        lda dGPart
        jmp dRPut
dRFull  lda dGFull
        jmp dRPut
dREmpty lda dGEmpty
dRPut   sta (DZP),y
        lda DZP
        sec
        sbc #40
        sta DZP
        bcs +
        dec DZP+1
+       inx
        cpx dHi
        beq dPRow
        bcc dPRow
        ldx dColB
        lda dE
        sta dOld,x
        rts

; D 3: the edge as a line, joined to the previous column's edge by a vertical segment, so the panels'
; tops become one continuous vector line. The rows drawn last time are cleared first.
dP3     ldx dCol            ; the previous column's edge for column 2 is its own
        cpx #2
        bne +
        lda dE
        sta dPrevE
+       ldx dColB
        lda dRedraw
        bne +
        lda dE              ; unchanged edge and unchanged neighbour: nothing to draw
        cmp dOld,x
        bne ++
        lda dPrevE
        cmp dOPrev,x
        bne ++
        rts
+       lda #0              ; after a section change: clear the whole column
        sta dOLo,x
        lda #24
        sta dOHi,x
++      lda dPrevE
        sta dOPrev,x
        lda dE              ; the new range: from this edge's row to the previous column's
        lsr
        lsr
        lsr
        sta dFull           ; the edge's row
        sta dLo
        sta dHi
        lda dPrevE
        lsr
        lsr
        lsr
        cmp dLo
        bcs +
        sta dLo
+       cmp dHi
        bcc +
        sta dHi
+       lda dHi
        cmp #25
        bcc +
        lda #24
        sta dHi
+       lda dE              ; the edge's glyph: a line at its height in the row
        and #7
        clc
        adc #18
        sta dGPart
        ; one pass over the old and the new rows together: each row written once
        lda dOLo,x
        cmp dLo
        bcc +
        lda dLo
+       sta dTmp            ; from min(old lo, new lo)
        lda dOHi,x
        cmp dHi
        bcs +
        lda dHi
+       sta dTmp2           ; to max(old hi, new hi)
        lda dLo             ; remember the new rows (the old ones next time)
        sta dOLo,x
        lda dHi
        sta dOHi,x
        lda dE
        sta dOld,x
        lda #24
        sec
        sbc dTmp
        tay
        lda rowLo,y
        clc
        adc dCol
        sta DZP
        lda rowHi,y
        adc zBufHi
        sta DZP+1
        ldx dTmp
        ldy #0
dP3Row  cpx dFull
        bne +
        lda dGPart          ; the edge
        jmp dP3Put
+       cpx dLo
        bcc dP3Emp
        cpx dHi
        beq +
        bcs dP3Emp
+       lda #36             ; the vertical segment
        jmp dP3Put
dP3Emp  lda #0
dP3Put  sta (DZP),y
        lda DZP
        sec
        sbc #40
        sta DZP
        bcs +
        dec DZP+1
+       inx
        cpx dTmp2
        beq dP3Row
        bcc dP3Row
        rts
; screen P empty (at a movement's start)
dClearP ldx #0
        lda #0
-       sta SCREENP,x
        sta SCREENP + $100,x
        sta SCREENP + $200,x
        sta SCREENP + $2e8,x
        inx
        bne -
        rts
; the final chord: when the last picture is on P, it is copied to A, and from now on A is the screen
dToA    lda dBuf
        bne +               ; the last picture is on A (P is drawn next)
        ldx #0
-       lda SCREENP,x
        sta SCREEN,x
        lda SCREENP + $100,x
        sta SCREEN + $100,x
        lda SCREENP + $200,x
        sta SCREEN + $200,x
        lda SCREENP + $2e8,x
        sta SCREEN + $2e8,x
        inx
        bne -
+       lda #0
        sta dBuf
        sta zBuf
        sta zBufHi
        rts
; the screens: both empty, the colour RAM by column (the panels' and the overlaps' colours)
dClear  ldx #0
        lda #0
-       sta SCREEN,x
        sta SCREEN + $100,x
        sta SCREEN + $200,x
        sta SCREEN + $2e8,x
        sta SCREENB,x
        sta SCREENB + $100,x
        sta SCREENB + $200,x
        sta SCREENB + $2e8,x
        inx
        bne -
        ldx #24
-       lda rowLo,x
        sta DZP
        lda rowHi,x
        clc
        adc #($d800 - SCREEN) >> 8
        sta DZP+1
        ldy #39
--      lda colColour,y
        sta (DZP),y
        dey
        bpl --
        dex
        bpl -
        rts

; ---------------------------------------------------------------- state
dSidRev !byte 0              ; 0: 8580, 1: 6581 (detected at start)
dT0     !byte 0
dT0H    !byte 0
dT1     !byte 0
dT1H    !byte 0
dBrightTab !byte 1, 7, 13, 3, 15, 14, 10, 5   ; bright colours for the letters and the lens
dBit    !byte 1, 2, 4, 8, 16, 32, 64, 128
dMul5   !byte 0, 5, 10, 15, 20, 25, 30, 35
dFrameFlag !byte 0
dFrameCount !byte 0
dDrawCount !byte 0
dPending !byte 0
dSplitI !byte 0
dSplitN !byte 0
dSplitL !fill MAXSPL, 0
dSplitC !fill MAXSPL, 0
dSplitK !fill MAXSPL, 0
dTop    !byte 0
dBorder !byte 0
dD018   !byte D018A
dNewN   !byte 0, 0          ; the two published sets (dPublish), the boundary's from dPubSel
dNewTop !byte 0, 0
dNewBorder !byte 0, 0
dNewD011 !byte D011N, D011N
dNewD016 !byte $08, $08
dNewBank !byte 3, 3
dD011   !byte D011N
dD016   !byte $08
dBank   !byte 3
dNewD018 !byte D018A, D018A
dFrD018 !byte D018A          ; this frame's screen (dSplitsBody), to dNewD018 when the frame is done
dNewSpr !byte 0, 0
dPubSel !byte 0
dPubBase !byte 0, MAXSPL
dFrTop  !byte 0             ; this frame's values (dSplitsBody, dSprites), published when it is done
dFrBorder !byte 0
dFrD011 !byte D011N
dFrD016 !byte $08
dFrBank !byte 3
dFrSpr  !byte 0
dFrN    !byte 0
dSect   !byte $ff
dMode   !byte 0
dD      !byte 0
dBack   !byte 0
dRedraw !byte 2
dBeatLo !byte 0
dBeatHi !byte 0
dSixteenth !byte 0
dPhase  !byte 0
dCur    !byte 0, 0, 0
dHist   !byte 0
dHistBuf !fill 64, 0
dLastAcc !byte 0
dFlash  !byte 0
dSlamI  !byte 0
dCol    !byte 0
dColB   !byte 0             ; the column plus zBuf: its index into the per-screen state
dBuf    !byte 0             ; the panels' screen drawn next: 0 A, 1 P
dSkip   !byte 0             ; 1: this frame leaves the panels (their last picture still waits for its boundary)
dBufD018 !byte D018A, D018P
dE      !byte 0
dOv     !byte 0
dBase   !byte 0
dLo     !byte 0
dHi     !byte 0
dFull   !byte 0
dPart   !byte 0
dTmp    !byte 0
dTmp2   !byte 0
dTmp3   !byte 0
dWv     !byte 0
dTmp5   !byte 0
dTmp6   !byte 0
dD64    !byte 0
dPrevE  !byte 0
dScrX   !byte 0
dScrInit !byte 0
dLevel  !byte 0
dShift  !byte 0
dTmp4   !byte 0
dSecBeat !byte 0
dOpen   !byte 0
dSpr    !byte 0
dRestN  !byte 0
dGFull  !byte 0
dGPart  !byte 0
dGEmpty !byte 0

; ---------------------------------------------------------------- the restart (outside $4000-$4fff)
        * = $5e00           ; (after FONT; the tables at $5000 reach past $5a00)
; the demo's code and state ($4000-$4fff) as loaded, kept at $c000 (free RAM) by dStart
dSnap   lda #$40
        sta dSnS+2
        lda #$c0
        sta dSnD+2
        ldy #16
        ldx #0
dSnS    lda $4000,x
dSnD    sta $c000,x
        inx
        bne dSnS
        inc dSnS+2
        inc dSnD+2
        dey
        bne dSnS
        rts
; a movement's start (the loader has loaded it): the engine as loaded, then its start (the SID told apart,
; the player's init, the screens, the interrupts)
dRestore
        sei
        ldx #$ff
        txs
        lda #$7f            ; no interrupt until the start has set them up again
        sta $dc0d
        lda $dc0d
        lda #0
        sta $d01a
        lda #$ff
        sta $d019
        lda $dd00           ; bank 0
        ora #3
        sta $dd00
        lda #$c0
        sta dRsS+2
        lda #$40
        sta dRsD+2
        ldy #16
        ldx #0
dRsS    lda $c000,x
dRsD    sta $4000,x
        inx
        bne dRsS
        inc dRsS+2
        inc dRsD+2
        dey
        bne dRsS
        jmp dStart
