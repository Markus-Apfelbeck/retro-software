; messiah44.asm - Messiah on the NeXT: the DSP56001 voice engine at the full 44.1 kHz.
; Eight two-operator FM voices synthesised at 44.1 kHz (the old engine, messiah.asm, synthesised at
; 22.05 kHz and interpolated). Version 2 (26 Nov 2026, the timbre work): per-voice patches so that the
; sections sound like what they are (the review of 26 Nov 2026: "everything sounds like an organ positive"):
;   - per-voice attack and release rates (the choir's soft attack, the strings' bloom, crisp runs);
;   - a per-voice FM index envelope: the host sets the index at the onset (the strings' bow bite, or a
;     low index for the choir's soft start), the engine glides it to a target at a per-voice rate;
;   - a per-voice vibrato: a sine LFO of its own rate, its depth gliding to a target the host raises
;     after the onset (the vibrato sets in after the note has started);
;   - a shared noise source (a linear congruential generator, its multiplier as in the Music Kit's
;     unoise unit generator) through a two-pole resonator, sent to each voice's place on the stage by a
;     per-voice noise envelope (a burst the host triggers: the bow's scrape, the choir's breath);
;   - a ninth, quiet voice: the organ positive's continuo, an 8' and a 4' (the fundamental and its
;     octave, two sine-ROM lookups) at 11.025 kHz, its amplitude gliding at a host-set rate, its own place.
; The work is split by rate:
;   every frame (44.1 kHz)     the carriers (phase, + the modulator's term, sine lookup), the stereo mix
;                              (each voice x its left and right gain, both in one pass), the output
;   every 2 frames (22.05 kHz) the modulators (the fundamental's phase, sine lookup, x the FM index)
;   every 4 frames (11.025 kHz) the host's messages (the timed FIFO), the noise and the organ, the
;                              reverb (four combs, two all-passes), the wet output interpolated linearly
;   every 8 frames (5.5 kHz)    the envelopes and the voices' left/right/reverb gains (amplitude x gain)
;   every 32 frames (1.38 kHz)  vibrato, FM index glide, noise envelope (all voices), the organ's glide
; Host messages: (time, x: address, value) as before (layout.inc). Per voice (struct VS + 13 v):
;   +0 INCm +1 INCc +2 FMI (engine-written increments; the index: host sets, engine glides)
;   +3 LFR (vibrato rate) +4 VDT (depth target) +5 VDR (depth rate) +6 VD (depth now: host resets)
;   +7 BIM +8 BIC (the base increments: modulator 22.05 kHz, carrier 44.1 kHz) +9 FMT +10 FMR (index
;   target, rate) +11 NAMP (a noise burst: added to the noise envelope, then cleared) +12 NDEC (its decay)
; ATR + 2 v: attack, release rate. TGT + v: amplitude target. G3 + 3 v: send, left, right gains.
;   (all within the 512 words of on-chip program RAM: the NeXT's external RAM starts at $2000, Music Kit
;   memory map; the hot variables sit in x:$10-$3F, reached by short addresses)
; Measured headroom: see the project ledger (WORK method: extra cycles a frame until the stream underruns).
        include 'layout.inc'
FRAMES  equ     256             ; output frames a DMA buffer (64 blocks of 4)
PBC     equ     $FFE0
HCR     equ     $FFE8
HSR     equ     $FFE9
HTX     equ     $FFEB
HRX     equ     $FFEB
BCR     equ     $FFFE
IPR     equ     $FFFF
HRDF    equ     0
HTDE    equ     1
HF1     equ     4
HCIE    equ     2
DMREQ   equ     $050001
ATT2    equ     $078249         ; default attack an envelope step (5.5 kHz): the old 3 ms
REL2    equ     $00F854         ; default release: the old 24 ms
FB      equ     $6B851F         ; comb feedback 0.84
APG     equ     $400000         ; all-pass gain 0.5
WET     equ     $2E147B         ; the reverb in the output 0.36
LEAD    equ     8820            ; the first message plays 0.4 s after it arrives (22.05 kHz units)
FIFO    equ     $A800           ; x: image 2, 2048 words (above the all-passes)
FIFOLEN equ     2048
LCGM    equ     5609937         ; the noise generator's multiplier (1 mod 4; the Music Kit's unoise)
R1LEN   equ     C1LEN/2         ; the reverb at 11.025 kHz: half the old lengths (the same delay times)
R2LEN   equ     C2LEN/2
R3LEN   equ     C3LEN/2
R4LEN   equ     C4LEN/2
Q1LEN   equ     A1LEN/2
Q2LEN   equ     A2LEN/2
VSTR    equ     13              ; the voice struct's stride
; the engine's state
YPH     equ     $40             ; y: 8 modulator phases
YCP     equ     $48             ; y: 8 pairs (carrier phase, modulator term)
YAMP    equ     $58             ; y: 8 triples (send, left, right)
YCUR    equ     $70             ; y: 8 amplitudes
YB      equ     $78             ; y: 8 pairs (vibrato LFO phase, noise envelope)
XCARR   equ     $80             ; x: 8 carriers
G3      equ     GL              ; x: host: per voice send, left, right (24 words from GL)

        org     p:$0
        jmp     start
        org     p:$24
        bset    #0,x:FLAGS
        nop

        org     p:$40
start   movec   #6,omr
        bset    #0,x:PBC
        movep   #0,x:BCR
        movep   #$000C00,x:IPR
        bset    #HCIE,x:HCR
        andi    #$FC,mr
        clr     a
        move    #$10,r0
        do      #$F0,clr0       ; x: and y: $10..$FF
        move    a,x:(r0)
        move    a,y:(r0)+
clr0
        move    #$A000,r0       ; the delay lines (image 2: x: and y: 4K words each)
        do      #$800,clr1
        move    a,x:(r0)
        move    a,y:(r0)+
        move    a,x:(r0)
        move    a,y:(r0)+
clr1
        move    #C1BASE,r0
        move    r0,x:CP1
        move    #C2BASE,r0
        move    r0,x:CP2
        move    #C3BASE,r0
        move    r0,x:CP3
        move    #C4BASE,r0
        move    r0,x:CP4
        move    #A1BASE,r0
        move    r0,x:AP1
        move    #A2BASE,r0
        move    r0,x:AP2
        move    #FIFO,r0
        move    r0,x:QR
        move    r0,x:QW
        move    #$100,r1        ; the sine table (y: data ROM), 256 words
        move    #$FF,m1
        move    #>$000080,y1    ; 2^-16: phase -> sine index (y1 is reserved for it)
loop    jsr     rx
        jclr    #HTDE,x:HSR,loop
        movep   #DMREQ,x:HTX
ack     jsr     rx
        jclr    #HF1,x:HSR,ack
        do      #FRAMES/4,block
; ---------------------------------------------------------------- the block (11.025 kHz)
        jsr     rx
; the clock (22.05 kHz units, as the host's times), the host's words into the FIFO, one due message applied
        move    x:NOW,a
        move    #>2,x0
        add     x0,a
        move    a1,x:NOW
        move    #FIFOLEN-1,m2
        move    x:QW,a                          ; whole messages waiting: (QW - QR) mod 2048 >= 3
        move    x:QR,x0
        sub     x0,a
        move    #>FIFOLEN-1,x1
        and     x1,a
        move    a1,a
        move    #>3,x0
        cmp     x0,a
        jlt     qdone
        move    x:QR,r2
        jset    #2,x:FLAGS,qbase                ; the first message fixes the base: now + LEAD
        move    x:NOW,a
        move    #>LEAD,x0
        add     x0,a
        move    a1,x:BASE
        bset    #2,x:FLAGS
qbase   move    x:(r2)+,x0                      ; its time: due when now - (base + time) >= 0
        move    x:BASE,a
        add     x0,a
        move    a1,x0
        move    x:NOW,a
        sub     x0,a
        jlt     qdone
        move    x:(r2)+,r4                      ; due: its address and value
        move    x:(r2)+,a
        move    r2,x:QR
        move    a,x:(r4)
qdone   move    #-1,m2
; even blocks: the envelopes (A); odd blocks: every other one the vibrato work of two voices (B)
        bchg    #3,x:FLAGS
        jcs     bwork
; ---- A: amp += (target - amp) x rate (the voice's attack when rising, its release when falling);
; then send, left, right = amp x the voice's stage gains; the organ's envelope and gains
        move    #TGT,r2
        move    #YCUR,r4
        move    #G3,r0
        move    #YAMP,r6
        move    #ATR,r3
        do      #VOICES,envx
        move    x:(r2)+,b       y:(r4),a        ; target ; amplitude
        sub     a,b             x:(r3)+,x1      ; the difference ; x1 = attack
        move    x:(r3)+,x0      b,y0            ; x0 = release ; y0 = the difference
        jgt     env1
        move    x0,x1
env1    mac     y0,x1,a         x:(r0)+,x1      ; amplitude' ; x1 = send gain
        move    a,y0
        mpy     y0,x1,b         x:(r0)+,x1  a,y:(r4)+   ; b = send ; x1 = left gain ; amplitude stored
        mpy     y0,x1,b         x:(r0)+,x1  b,y:(r6)+   ; b = left ; x1 = right gain ; send stored
        mpy     y0,x1,b         b,y:(r6)+               ; b = right ; left stored
        move    b,y:(r6)+                               ; right stored
envx
        jmp     abx
; ---- B (every fourth odd block: each voice at 1.38 kHz): vibrato, FM index glide, noise envelope; the
; noise's stage gains; the organ's amplitude glide
bwork   bchg    #4,x:FLAGS
        jcs     abx
        bchg    #5,x:FLAGS
        jcs     abx
        move    #VS+3,r0
        move    #VS,r2
        move    #YB,r4
        move    #4,n0                           ; the cleared burst (+12) -> the next voice's LFR (+16)
        move    #11,n2                          ; FMI (+2) -> the next voice's INCm (+13)
        do      #VOICES,bvx
        move    x:(r0)+,x0      y:(r4),a        ; LFR ; the LFO's phase
        add     x0,a            x:(r0)+,b       ; phase' ; VDT
        move    a1,x0
        mpy     x0,y1,a         a1,y:(r4)+      ; its sine index ; phase' stored
        move    a1,n1
        move    x:(r0)+,x1                      ; VDR
        move    x:(r0),a                        ; VD
        sub     a,b             y:(r1+n1),y0    ; VDT - VD ; the LFO's sine
        move    b,x0
        mac     x0,x1,a                         ; VD'
        move    a,x:(r0)+                       ; VD stored
        move    a,x1
        mpy     x1,y0,a         x:(r0)+,x0      ; v = VD' x sine ; BIM
        move    a,y0
        mpy     x0,y0,b         x:(r0)+,x1      ; BIM x v ; BIC
        add     x0,b
        mpy     x1,y0,a         b,x:(r2)+       ; BIC x v ; INCm = BIM (1 + v) stored
        add     x1,a            x:(r0)+,b       ; INCc = BIC (1 + v) ; FMT
        move    a,x:(r2)+                       ; INCc stored
        move    x:(r2),a                        ; FMI
        sub     a,b             x:(r0)+,x1      ; FMT - FMI ; FMR
        move    b,x0
        mac     x0,x1,a         x:(r0)+,b       ; FMI' ; NAMP (a burst)
        move    a,x:(r2)+n2                     ; FMI stored ; the next voice's INCm
        move    x:(r0),x1       y:(r4),y0       ; NDEC ; the noise envelope
        mac     x1,y0,b         (r0)-           ; envelope' = burst + NDEC x envelope
        clr     a               b,y:(r4)+       ; envelope' stored
        move    a,x:(r0)+                       ; the burst cleared
        move    (r0)+n0                         ; the next voice's LFR
bvx
; the noise's left and right gains: sum of envelope x the voice's left / right gain
        move    #G3+1,r2
        move    #2,n2
        move    #YB+1,r4
        move    #2,n4
        clr     a
        clr     b
        move    x:(r2)+,x0      y:(r4)+n4,y0    ; GL 0 ; envelope 0
        do      #VOICES,nsx
        mac     x0,y0,a         x:(r2)+n2,x0                    ; left ; GR
        mac     x0,y0,b         x:(r2)+,x0      y:(r4)+n4,y0    ; right ; next GL ; next envelope
nsx
        move    a,x:NL
        move    b,x:NR
; the organ: amplitude += (target - amplitude) x its rate (the host sets the rate with each change)
        move    x:OTGT,b
        move    x:OAMP,a
        sub     a,b             x:ORATE,x1
        move    b,x0
        mac     x0,x1,a
        move    a,x:OAMP
abx
; ---- the noise (11.025 kHz): an LCG (as the Music Kit's unoise), through a two-pole resonator
        clr     b
        move    #>2,b0                          ; the offset 1, x 2 (the asr halves it)
        tfr     b,a             x:SEED,x0
        move    #>LCGM,x1
        mac     x0,x1,a
        asr     a                               ; a0 = seed x M + 1 (mod 2^24)
        move    a0,x0
        move    x0,x:SEED
        move    x:NG,y0
        mpy     x0,y0,a         x:NY1,x0        ; g x noise ; y[n-1]
        move    x:NB1H,y0
        mac     x0,y0,a
        mac     x0,y0,a         x:NY2,x1        ; + 2 b1h y[n-1] ; y[n-2]
        move    x:NB2,y0
        mac     -x1,y0,a        x0,x:NY2        ; - b2 y[n-2] ; y[n-2] := y[n-1]
        move    a,x:NY1
; ---- the organ (11.025 kHz): an 8' and a 4' (the octave at 0.45), x its amplitude, to its place
        move    x:OPH,a
        move    x:OINC,x0
        add     x0,a
        move    a1,x:OPH
        move    a1,x0
        mpy     x0,y1,b                         ; the 8's sine index
        asl     a                               ; the 4's phase
        move    b1,n1
        move    a1,x0
        mpy     x0,y1,b                         ; the 4's sine index
        move    y:(r1+n1),a                     ; the 8'
        move    b1,n1
        move    #>$399999,x0                    ; 0.45
        nop
        move    y:(r1+n1),y0                    ; the 4'
        mac     x0,y0,a         x:OAMP,y0
        asr     a                               ; (1 + 0.45) / 2: no overflow
        move    a,x1
        mpy     x1,y0,a         x:OGL,y0        ; the organ's sample x its amplitude
        move    a,x1
        mpy     x1,y0,a         x:OGR,y0        ; left
        mpy     x1,y0,b         x:NY1,x0        ; right ; x0 = the noise
        move    x:NL,y0
        mac     x0,y0,a         x:NR,y0         ; + noise left
        mac     x0,y0,b         x:OGS,y0        ; + noise right ; the organ's reverb send gain
        move    a,x:EXL
        mpy     x1,y0,a         b,x:EXR         ; the organ's reverb send
        move    a,x:EXS
; the reverb send: the carriers x their send gains (the last frame's carriers) + the organ's
        move    #XCARR,r0
        move    #YAMP,r4
        move    #3,n4
        move    x:EXS,a
        move    x:(r0)+,x0      y:(r4)+n4,y0
        rep     #VOICES
        mac     x0,y0,a         x:(r0)+,x0      y:(r4)+n4,y0
        move    a,x0                            ; the send
; the reverb (as messiah.asm, at 11.025 kHz with half the lengths)
        move    #>FB,x1
        clr     a
        move    #R1LEN-1,m4
        move    x:CP1,r4
        nop
        move    y:(r4),y0
        mpy     y0,x1,b
        add     x0,b
        move    b,y:(r4)+
        add     y0,a
        move    r4,x:CP1
        move    #R2LEN-1,m4
        move    x:CP2,r4
        nop
        move    y:(r4),y0
        mpy     y0,x1,b
        add     x0,b
        move    b,y:(r4)+
        add     y0,a
        move    r4,x:CP2
        move    #R3LEN-1,m4
        move    x:CP3,r4
        nop
        move    y:(r4),y0
        mpy     y0,x1,b
        add     x0,b
        move    b,y:(r4)+
        add     y0,a
        move    r4,x:CP3
        move    #R4LEN-1,m4
        move    x:CP4,r4
        nop
        move    y:(r4),y0
        mpy     y0,x1,b
        add     x0,b
        move    b,y:(r4)+
        add     y0,a
        move    r4,x:CP4
        asr     a
        asr     a
        move    #>APG,x1
        move    #Q1LEN-1,m4
        move    x:AP1,r4
        move    a,y0
        move    x:(r4),b
        mpy     -y0,x1,a
        add     b,a
        move    a,x0
        mpy     x0,x1,b
        add     y0,b
        move    b,x:(r4)+
        move    r4,x:AP1
        move    a,x:RVR
        move    #Q2LEN-1,m4
        move    x:AP2,r4
        move    a,y0
        move    x:(r4),b
        mpy     -y0,x1,a
        add     b,a
        move    a,x0
        mpy     x0,x1,b
        add     y0,b
        move    b,x:(r4)+
        move    r4,x:AP2
        move    a,x:RVL
        move    #-1,m4
; the wet output's step a frame: (target - now) / 4, target = reverb x WET + the noise + the organ
        move    #>WET,x1
        move    x:RVL,y0
        mpy     y0,x1,a         x:EXL,x0
        add     x0,a            x:WETL,x0
        sub     x0,a
        asr     a
        asr     a
        move    a,x:DWL
        move    x:RVR,y0
        mpy     y0,x1,a         x:EXR,x0
        add     x0,a            x:WETR,x0
        sub     x0,a
        asr     a
        asr     a
        move    a,x:DWR
        jsr     rx
; ---------------------------------------------------------------- two halves (22.05 kHz)
        do      #2,half
; the modulators: phase += increment; term = FM index x sin(phase)
        move    #VS,r0
        move    #VSTR,n0
        move    #VS+2,r2
        move    #VSTR,n2
        move    #YPH,r4
        move    #YCP+1,r6
        move    #2,n6
        do      #VOICES,modx
        move    x:(r0)+n0,x0    y:(r4),a        ; increment ; phase
        add     x0,a            x:(r2)+n2,x1    ; phase' ; FM index
        move    a1,x0
        mpy     x0,y1,b         a1,y:(r4)+      ; the sine index ; phase stored
        move    b1,n1
        nop
        move    y:(r1+n1),y0                    ; the modulator
        mpy     y0,x1,a
        move    a,y:(r6)+n6                     ; its term
modx
; ---------------------------------------------------------------- two frames (44.1 kHz)
        do      #2,frame2
; the carriers: phase += increment; carrier = sin(phase + the modulator's term)
        move    #VS+1,r0
        move    #VSTR,n0
        move    #YCP,r4
        move    #YCP,r5
        move    #2,n5
        move    #XCARR-1,r6                     ; (the first pass stores a dummy at XCARR-1)
        do      #VOICES,carx
        move    x:(r0)+n0,x0    y:(r4)+,a       ; increment ; phase
        add     x0,a            y:(r4)+,y0      ; phase' ; the modulator's term
        add     y0,a            a1,y:(r5)+n5    ; phase' + term ; phase' stored
        move    a1,x0
        mpy     x0,y1,a
        move    a1,n1
        move    x1,x:(r6)+                      ; the previous voice's carrier (in n1's pipeline slot)
        move    y:(r1+n1),x1                    ; the carrier
carx
        move    x1,x:(r6)+                      ; the last voice's
; the wet output, one step on
        move    x:WETL,a
        move    x:DWL,x0
        add     x0,a            x:WETR,b
        move    x:DWR,x0
        add     x0,b            a,x:WETL
        move    b,x:WETR
; the mix: left in a, right in b (on top of the wet values): carrier x (amplitude x gain)
        move    #XCARR,r0
        move    #YAMP+1,r4
        move    #2,n4
        nop
        move    x:(r0)+,x0      y:(r4)+,y0      ; carrier 0 ; left 0
        do      #VOICES,mixx
        mac     x0,y0,a         y:(r4)+n4,y0    ; left ; y0 = right
        mac     x0,y0,b         x:(r0)+,x0  y:(r4)+,y0  ; right ; next carrier ; next left
mixx
; out: 24 -> 16 bits with the master gain 0.6 (-4.4 dB), left then right (the host's words read in
; every wait)
        move    #>$004CCC,x0
        move    a,y0
        mpyr    y0,x0,a
        move    b,y0
        mpyr    y0,x0,b
w1      jset    #HTDE,x:HSR,w1x
        jsr     rx
        jmp     w1
w1x     movep   a,x:HTX
w2      jset    #HTDE,x:HSR,w2x
        jsr     rx
        jmp     w2
w2x     movep   b,x:HTX
        nop
frame2
        nop
half
        nop
block
done    jsr     rx
        jset    #0,x:FLAGS,fin
        jclr    #HTDE,x:HSR,done
        movep   #0,x:HTX
        jmp     done
fin     bclr    #0,x:FLAGS
ackend  jsr     rx
        jset    #HF1,x:HSR,ackend
        jmp     loop

; a word from the host into the FIFO, if one is waiting: called in every wait, so that the driver,
; which may be writing a long message block, never waits on us while we wait on it
rx      jclr    #HRDF,x:HSR,rxx
        move    #FIFOLEN-1,m2
        move    x:QW,r2
        nop
        movep   x:HRX,x:(r2)+
        move    r2,x:QW
        move    #-1,m2
rxx     rts
        end
