; The C64 demos' music player (first written for the Messiah demo): three SID voices from three event
; streams, a tempo map and a dynamics map, called at 100 Hz (CIA 1 timer A, PAL). Our own code, MIT.
; A build assembles it together with a piece's music data: a main file that !sources this file and then
; the piece's music.asm (labels freqLo/Hi, tempoTab, dynTab, volTab, resTab, susTab, fcTab, kickTab,
; the instrument tables i*, stream0-2, NBEATS). The music data carries its own licence.
;
; Time: `phase` is the fraction of the current semiquaver (16 bits); every tick adds the beat's
; increment from tempoTab (65536 * bpm / 1500). A carry is a new semiquaver; every fourth one is a
; new beat, which loads the next tempo and dynamic level. So the tempo is a curve, not one value.
; Dynamics: the level (0-15) sets the master volume, the filter's target cutoff (per SID revision),
; its resonance and the sustain levels of the three voices. The cutoff slews one step a tick.
; Streams: $00-$5F note (pitch index = MIDI - 24) + duration in semiquavers; $60 rest + duration;
; $70+i instrument i; $80 accent (attack 0, louder sustain, filter kick) for the next note;
; $C0+n a chord of n pitch indexes + duration, played as an arpeggio; $FF the end.
;
; Entry: $1000 init (A = 0: voiced for the 8580, 1: the 6581 fallback), $1003 play. The demo passes
; the chip its SID detection finds; the PSID's song 1 is the 8580 voicing, song 2 the 6581 fallback.

        !cpu 6510
        !ifndef PLAYERORG { PLAYERORG = $1000 }   ; a build may place a second copy elsewhere (the end credits' chorale)
        * = PLAYERORG

ZP      = $fb               ; two bytes: the stream pointer while reading

        jmp init
        jmp play

; ---------------------------------------------------------------- state
rev     !byte 0             ; 0 = 8580, 1 = 6581
phaseLo !byte 0
phaseHi !byte 0
incLo   !byte 0
incHi   !byte 0
pos16   !byte 0             ; the semiquaver within the beat (0-3)
beatLo  !byte 0
beatHi  !byte 0
tpLo    !byte 0             ; tempo table pointer
tpHi    !byte 0
dpLo    !byte 0             ; dynamics table pointer
dpHi    !byte 0
level   !byte 0
fcCur   !byte 0
fcTgt   !byte 0
nextB   !byte 0             ; 1: this is the last tick before a semiquaver boundary
done    !byte 0
accentCount !byte 0         ; counts the accented note-ons (read by a host, never reset)
regOff  !byte 0, 7, 14
ptrLo   !byte 0, 0, 0
ptrHi   !byte 0, 0, 0
rem     !byte 0, 0, 0       ; semiquavers left in the event
inst    !byte 0, 0, 0
ctrl    !byte 0, 0, 0       ; the control register's value
gateArm !byte 0, 0, 0
accent  !byte 0, 0, 0
ended   !byte 0, 0, 0
arpN    !byte 0, 0, 0
arpI    !byte 0, 0, 0
arpT    !byte 0, 0, 0
arpNote !byte 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
baseLo  !byte 0, 0, 0
baseHi  !byte 0, 0, 0
vibT    !byte 0, 0, 0
vibPh   !byte 0, 0, 0
vibStep !byte 0, 0, 0
vibOLo  !byte 0, 0, 0
vibOHi  !byte 0, 0, 0
pwLo    !byte 0, 0, 0
pwHi    !byte 0, 0, 0
pwDir   !byte 0, 0, 0
stateEnd

; ---------------------------------------------------------------- init
init    and #1
        tax
        lda #0
        ldy #stateEnd-phaseLo-1
-       sta phaseLo,y
        dey
        bpl -
        stx rev
        lda #0                ; regOff was cleared with the state
        sta regOff
        lda #7
        sta regOff+1
        lda #14
        sta regOff+2
        ldx #$18
        lda #0
-       sta $d400,x
        dex
        bpl -
        lda #<stream0
        sta ptrLo
        lda #>stream0
        sta ptrHi
        lda #<stream1
        sta ptrLo+1
        lda #>stream1
        sta ptrHi+1
        lda #<stream2
        sta ptrLo+2
        lda #>stream2
        sta ptrHi+2
        lda #1
        sta rem
        sta rem+1
        sta rem+2
        sta incLo             ; the first tick is a boundary
        lda #$ff
        sta phaseLo
        sta phaseHi
        lda #<tempoTab
        sta tpLo
        lda #>tempoTab
        sta tpHi
        lda #<dynTab
        sta dpLo
        lda #>dynTab
        sta dpHi
        lda #$ff
        sta level             ; forces the first level to be applied
        ; CIA 1 timer A: 100 Hz on PAL (985248 / 100 - 1)
        lda #<9851
        sta $dc04
        lda #>9851
        sta $dc05
        rts

; ---------------------------------------------------------------- play (one tick)
play    lda done
        beq +
        rts
+       clc
        lda phaseLo
        adc incLo
        sta phaseLo
        lda phaseHi
        adc incHi
        sta phaseHi
        bcc noBound
        jsr boundary
noBound ; is the next tick a boundary?
        clc
        lda phaseLo
        adc incLo
        lda phaseHi
        adc incHi
        lda #0
        rol
        sta nextB
        ldx #2
-       jsr tickCh
        dex
        bpl -
        jmp filter

; a new semiquaver
boundary
        lda pos16
        bne +
        jsr newBeat
+       ldx #2
-       lda ended,x
        bne nextCh
        dec rem,x
        bne armChk
        jsr readEv
        jmp nextCh
armChk  lda rem,x
        cmp #1
        bne nextCh
        jsr arm
nextCh  dex
        bpl -
        inc pos16
        lda pos16
        and #3
        sta pos16
        lda ended
        and ended+1
        and ended+2
        sta done
        rts

; the beat's tempo and level
newBeat lda beatHi
        cmp #>NBEATS
        bcc +
        lda beatLo
        cmp #<NBEATS
        bcs nbDone            ; past the end: keep the last values
+       lda tpLo
        sta ZP
        lda tpHi
        sta ZP+1
        ldy #0
        lda (ZP),y
        sta incLo
        iny
        lda (ZP),y
        sta incHi
        clc
        lda tpLo
        adc #2
        sta tpLo
        bcc +
        inc tpHi
+       lda dpLo
        sta ZP
        lda dpHi
        sta ZP+1
        ldy #0
        lda (ZP),y
        inc dpLo
        bne +
        inc dpHi
+       cmp level
        beq +
        jsr setLevel
+       inc beatLo
        bne nbDone
        inc beatHi
nbDone  rts

; A = the new level
setLevel
        sta level
        tay
        lda resTab,y
        asl
        asl
        asl
        asl
        ora #%00000111        ; all three voices through the filter
        sta $d417
        lda rev               ; the chip's half of the volume and cutoff tables
        beq +
        tya
        clc
        adc #16
        tay
+       lda volTab,y
        ora #$10              ; low pass
        sta $d418
        lda fcTab,y
        sta fcTgt
        rts

; arm the gate-off in the note's last semiquaver (X = channel)
arm     ldy inst,x
        lda iGate,y
        cmp #$ff
        beq +
        lda #1
        sta gateArm,x
+       rts

; ---------------------------------------------------------------- the stream
fetch   ldy #0
        lda (ZP),y
        inc ZP
        bne +
        inc ZP+1
+       rts

readEv  lda ptrLo,x
        sta ZP
        lda ptrHi,x
        sta ZP+1
rdLoop  jsr fetch
        cmp #$60
        bcc evNote
        beq evRest
        cmp #$80
        bcc evInst
        beq evAcc
        cmp #$ff
        beq evEnd
        ; $C0+n: a chord
        and #7
        sta arpN,x
        sta tmpN
        txa
        asl
        asl
        sta tmpI
-       jsr fetch
        ldy tmpI
        sta arpNote,y
        inc tmpI
        dec tmpN
        bne -
        jmp evOn
evNote  pha
        txa
        asl
        asl
        tay
        pla
        sta arpNote,y
        lda #1
        sta arpN,x
        jmp evOn
evInst  and #$0f
        sta inst,x
        jmp rdLoop
evAcc   lda #1
        sta accent,x
        jmp rdLoop
evRest  jsr fetch
        sta rem,x
        jsr saveP
        lda #0
        sta gateArm,x
        sta arpN,x
        ldy regOff,x
        lda ctrl,x
        and #$fe
        sta ctrl,x
        sta $d404,y
        rts
evEnd   lda #1
        sta ended,x
        jsr saveP
        ldy regOff,x
        lda ctrl,x
        and #$fe
        sta $d404,y
        rts
saveP   lda ZP
        sta ptrLo,x
        lda ZP+1
        sta ptrHi,x
        rts

tmpN    !byte 0
tmpI    !byte 0
tmpS    !byte 0

; note on: the pitches are in arpNote, their count in arpN
evOn    jsr fetch
        sta rem,x
        jsr saveP
        lda #0
        sta arpI,x
        sta arpT,x
        sta vibT,x
        sta vibPh,x
        sta vibOLo,x
        sta vibOHi,x
        sta gateArm,x
        txa
        asl
        asl
        tay
        lda arpNote,y
        jsr setBase
        ; vibrato step: the frequency / 512
        lda baseHi,x
        lsr
        sta vibStep,x
        ; the instrument
        ldy inst,x
        lda iPw,y
        sta pwHi,x
        lda #0
        sta pwLo,x
        sta pwDir,x
        ; sustain: the level's (dynamic instruments) or the instrument's own
        lda iFlags,y
        and #1
        beq fixedS
        txa                   ; susTab + 16 * channel + level
        asl
        asl
        asl
        asl
        clc
        adc level
        sty tmpS
        tay
        lda susTab,y
        ldy tmpS
        clc
        adc iBoost,y
        ; the metric accent: the first semiquaver of a beat a step louder
        pha
        lda iFlags,y
        and #4
        beq +
        lda pos16
        bne +
        pla
        clc
        adc #2
        pha
+       pla
        jmp haveS
fixedS  lda iSR,y
        lsr
        lsr
        lsr
        lsr
haveS   ; the accent: attack 0, sustain +3, a filter kick
        pha
        lda accent,x
        beq noAcc
        pla
        clc
        adc #3
        pha
        lda #0
        sta accent,x
        inc accentCount       ; for a host (the demo's light): one more accented note-on
        lda fcCur
        ldy rev
        clc
        adc kickTab,y
        bcc +
        lda #$ff
+       sta fcCur
        ldy inst,x
        lda iAD,y
        and #$0f
        jmp haveAD
noAcc   ldy inst,x
        lda iAD,y
haveAD  sta tmpN
        pla
        cmp #16
        bcc +
        lda #15
+       asl
        asl
        asl
        asl
        sta tmpI
        lda iSR,y
        and #$0f
        ora tmpI
        sta tmpI              ; SR
        lda iWave,y
        sta ctrl,x
        ldy regOff,x
        sta $d404,y           ; gate off (a restart from the release)
        lda tmpN
        sta $d405,y
        lda tmpI
        sta $d406,y
        lda baseLo,x
        sta $d400,y
        lda baseHi,x
        sta $d401,y
        lda ctrl,x
        ora #1
        sta ctrl,x
        sta $d404,y
        lda rem,x
        cmp #1
        bne +
        jsr arm
+       rts

; A = pitch index -> baseLo/baseHi
setBase tay
        lda freqLo,y
        sta baseLo,x
        lda freqHi,y
        sta baseHi,x
        rts

; ---------------------------------------------------------------- per tick, per channel (X)
tickCh  lda ended,x
        beq +
        rts
+       ldy inst,x
        ; the gate-off in the last semiquaver
        lda gateArm,x
        beq noGate
        lda phaseHi
        cmp iGate,y
        bcc noGate
        lda #0
        sta gateArm,x
        lda ctrl,x
        and #$fe
        sta ctrl,x
        sty tmpS
        ldy regOff,x
        sta $d404,y
        ldy tmpS
noGate  ; the hard restart: the last tick before the next event
        lda iFlags,y
        and #8
        beq noHR
        lda nextB
        beq noHR
        lda rem,x
        cmp #1
        bne noHR
        lda ctrl,x
        and #$fe
        sta ctrl,x
        sty tmpS
        ldy regOff,x
        sta $d404,y
        lda #0
        sta $d405,y
        sta $d406,y
        ldy tmpS
noHR    ; the arpeggio
        lda arpN,x
        cmp #2
        bcc noArp
        inc arpT,x
        lda arpT,x
        cmp iArp,y
        bcc noArp
        lda #0
        sta arpT,x
        inc arpI,x
        lda arpI,x
        cmp arpN,x
        bcc +
        lda #0
        sta arpI,x
+       sty tmpS
        sta tmpN
        txa
        asl
        asl
        clc
        adc tmpN
        tay
        lda arpNote,y
        jsr setBase
        ldy tmpS
noArp   ; the vibrato: a triangle of 20 ticks after the instrument's delay
        lda iFlags,y
        and #2
        beq noVib
        lda vibT,x
        cmp iVib,y
        bcs +
        inc vibT,x
        jmp noVib
+       lda vibPh,x
        cmp #5
        bcc vibUp
        cmp #15
        bcc vibDn
vibUp   clc
        lda vibOLo,x
        adc vibStep,x
        sta vibOLo,x
        lda vibOHi,x
        adc #0
        sta vibOHi,x
        jmp vibNx
vibDn   sec
        lda vibOLo,x
        sbc vibStep,x
        sta vibOLo,x
        lda vibOHi,x
        sbc #0
        sta vibOHi,x
vibNx   inc vibPh,x
        lda vibPh,x
        cmp #20
        bcc noVib
        lda #0
        sta vibPh,x
noVib   ; the pulse-width sweep
        lda iPwSpd,y
        beq noPw
        sta tmpN
        lda pwDir,x
        bne pwDown
        clc
        lda pwLo,x
        adc tmpN
        sta pwLo,x
        bcc +
        inc pwHi,x
+       lda pwHi,x
        cmp iPwMax,y
        bcc noPw
        lda #1
        sta pwDir,x
        jmp noPw
pwDown  sec
        lda pwLo,x
        sbc tmpN
        sta pwLo,x
        bcs +
        dec pwHi,x
+       lda pwHi,x
        cmp iPwMin,y
        bcs noPw
        lda #0
        sta pwDir,x
noPw    ; write the frequency and the pulse width
        ldy regOff,x
        clc
        lda baseLo,x
        adc vibOLo,x
        sta $d400,y
        lda baseHi,x
        adc vibOHi,x
        sta $d401,y
        lda pwLo,x
        sta $d402,y
        lda pwHi,x
        and #$0f
        sta $d403,y
        rts

; ---------------------------------------------------------------- the filter's slew
filter  lda fcCur
        cmp fcTgt
        beq fDone
        bcc fUp
        dec fcCur
        jmp fDone
fUp     inc fcCur
fDone   lda #0
        sta $d415
        lda fcCur
        sta $d416
        rts


playerEnd                   ; (a build that splits the player from its music data cuts here)
