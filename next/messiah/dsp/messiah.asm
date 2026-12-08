; messiah.asm - Messiah on the NeXT: the DSP56001 voice engine, bite 3.
; Synthesis at 22.05 kHz, output at 44.1 kHz (each pair of output frames: the mean of the previous and
; the new sample, then the new one), which doubles the cycles a sample: eight voices, the stage mix
; (left/right gains and a reverb send per voice, from the shared stage map), a reverb (four combs,
; two all-passes) at 22.05 kHz. A voice: a modulator phase (the fundamental) and a carrier phase
; (K x the fundamental: a formant-like carrier for the choir, K = 1 for the strings), FM index,
; amplitude gliding to its target fast when rising (attack) and slower when falling (release).
; Host messages, timed: [time, x: address, value], the time in 22.05 kHz samples from the first
; message; the host sends them ahead (up to about half a second), the DSP keeps them in a FIFO
; (x:$A800, 2K words) and applies each when its time has come, so the host's own timing jitter does not
; reach the music. Layout: layout.inc.
        include 'layout.inc'
FRAMES  equ     256             ; output frames a DMA buffer (128 synthesis samples)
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
ATT     equ     $01EB85         ; attack a sample: 0.015 (about 3 ms at 22.05 kHz)
REL     equ     $003F00         ; release a sample: 0.0019 (about 24 ms)
FB      equ     $6B851F         ; comb feedback 0.84
APG     equ     $400000         ; all-pass gain 0.5
WET     equ     $2E147B         ; the reverb in the output 0.36
LEAD    equ     8820            ; the first message plays 0.4 s after it arrives
FIFO    equ     $A800           ; x: image 2, 2048 words (above the all-passes)
FIFOLEN equ     2048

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
        do      #$C0,clr0       ; x: and y: $10..$CF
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
        move    #$100,r1
        move    #$FF,m1
        move    #>$000080,y1    ; 2^-16: phase -> sine index
loop    jsr     rx
        jclr    #HTDE,x:HSR,loop
        movep   #DMREQ,x:HTX
ack     jsr     rx
        jclr    #HF1,x:HSR,ack
        do      #FRAMES/2,frame
; the voices, one 22.05 kHz sample each into y:SAMP
        move    #PH,r0          ; [phase, carrier phase] a voice
        move    #INC,r2         ; [increment, carrier increment] a voice
        move    #CUR,r3
        move    #TGT,r5
        move    #FMI,r6
        move    #SAMP,r7
        do      #VOICES,voice
        move    x:(r0)+,a                       ; the phase
        move    x:(r2)+,x0
        add     x0,a            x:(r0)-,b       ; + increment; the carrier phase
        move    x:(r2)+,x0
        add     x0,b            a1,x:(r0)+      ; + its increment; the phase stored
        move    a1,x0
        mpy     x0,y1,a         b1,x:(r0)+      ; the modulator's index; the carrier phase stored
        move    a1,n1
        move    b1,x0
        move    x:(r6)+,x1                      ; FM index
        move    y:(r1+n1),y0                    ; the modulator
        mpy     y0,x1,a
        add     x0,a                            ; carrier phase + index x modulator
        move    a1,x0
        mpy     x0,y1,a
        move    a1,n1
        move    x:(r3),a                        ; the amplitude
        move    x:(r5)+,b                       ; its target
        sub     a,b
        move    #>REL,y0
        jle     vfall                           ; falling: the release's rate
        move    #>ATT,y0                        ; rising: the attack's
vfall   move    b,x1
        mac     x1,y0,a
        move    a,x:(r3)+
        move    a,x1
        move    y:(r1+n1),y0                    ; the carrier
        mpy     y0,x1,a
        move    a,y:(r7)+
voice
; the mix: left, right, reverb send
        move    #SAMP,r4
        move    #GL,r0
        nop
        clr     a       x:(r0)+,x0      y:(r4)+,y0
        rep     #VOICES
        mac     x0,y0,a x:(r0)+,x0      y:(r4)+,y0
        move    a,x:SUML
        move    #SAMP,r4
        move    #GR,r0
        nop
        clr     a       x:(r0)+,x0      y:(r4)+,y0
        rep     #VOICES
        mac     x0,y0,a x:(r0)+,x0      y:(r4)+,y0
        move    a,x:SUMR
        move    #SAMP,r4
        move    #GS,r0
        nop
        clr     a       x:(r0)+,x0      y:(r4)+,y0
        rep     #VOICES
        mac     x0,y0,a x:(r0)+,x0      y:(r4)+,y0
        move    a,x0                            ; the send
; the reverb
        move    #>FB,x1
        clr     a
        move    #C1LEN-1,m4
        move    x:CP1,r4
        nop
        move    y:(r4),y0
        mpy     y0,x1,b
        add     x0,b
        move    b,y:(r4)+
        add     y0,a
        move    r4,x:CP1
        move    #C2LEN-1,m4
        move    x:CP2,r4
        nop
        move    y:(r4),y0
        mpy     y0,x1,b
        add     x0,b
        move    b,y:(r4)+
        add     y0,a
        move    r4,x:CP2
        move    #C3LEN-1,m4
        move    x:CP3,r4
        nop
        move    y:(r4),y0
        mpy     y0,x1,b
        add     x0,b
        move    b,y:(r4)+
        add     y0,a
        move    r4,x:CP3
        move    #C4LEN-1,m4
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
        move    #A1LEN-1,m4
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
        move    #A2LEN-1,m4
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
; out: dry + wet, 24 -> 16 bits; two frames: the mean with the previous sample, then the sample
        move    #>WET,x1
        move    #>$007FFF,x0
        move    x:RVL,y0
        move    x:SUML,a
        mac     y0,x1,a
        move    a,y0
        mpyr    y0,x0,a                         ; the new left
        move    x:RVR,y0
        move    x:SUMR,b
        mac     y0,x1,b
        move    b,y0
        mpyr    y0,x0,b                         ; the new right
        move    a,x:NEWL
        move    b,x:NEWR
        move    x:PREVL,x0
        add     x0,a
        asr     a                               ; (previous + new) / 2
        move    x:PREVR,x0
        add     x0,b
        asr     b
w1      jsr     rx
        jclr    #HTDE,x:HSR,w1
        movep   a,x:HTX
w2      jsr     rx
        jclr    #HTDE,x:HSR,w2
        movep   b,x:HTX
        move    x:NEWL,a
        move    x:NEWR,b
        move    a,x:PREVL
        move    b,x:PREVR
w3      jsr     rx
        jclr    #HTDE,x:HSR,w3
        movep   a,x:HTX
w4      jsr     rx
        jclr    #HTDE,x:HSR,w4
        movep   b,x:HTX
; the clock, the host's words into the FIFO (one a sample), due messages applied (one a sample)
        move    x:NOW,a
        move    #>1,x0
        add     x0,a
        move    a1,x:NOW
        jsr     rx
        move    #FIFOLEN-1,m2
        move    x:QW,a                          ; whole messages waiting: (QW - QR) mod 2048 >= 3
        move    x:QR,x0
        sub     x0,a
        move    #>FIFOLEN-1,x1
        and     x1,a
        move    a1,a                            ; (AND leaves A2: after a wrap the sum looked negative,
                                                ; and the queue stopped at 682 messages, 26 Nov)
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
        jlt     qdone                           ; not yet (a 24-bit difference: wraps cleanly)
        move    x:(r2)+,r4                      ; due: its address and value
        move    x:(r2)+,a
        move    r2,x:QR
        move    a,x:(r4)
qdone   move    #-1,m2
        nop
frame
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
; which may be writing a long message block, never waits on us while we wait on it (a deadlock seen
; 26 Nov: the stream stopped when the host wrote 300 words at once)
rx      jclr    #HRDF,x:HSR,rxx
        move    #FIFOLEN-1,m2
        move    x:QW,r2
        nop
        movep   x:HRX,x:(r2)+
        move    r2,x:QW
        move    #-1,m2
rxx     rts
        end
