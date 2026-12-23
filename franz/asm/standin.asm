; standin.asm: 32 KB in the place of the Color Computer 3's own ROM, for tests without it. After a reset it sets the ports as the
; Service Manual describes them (SM 1.4, 5.5) and jumps to the cartridge at $C000, as the machine's ROM does when it finds one.
        CPU 6809
        ORG $8000
RESETV  ORCC #$50
        LDS #$0300
        CLRA
        TFR A,DP
        LDX #$FF00              ; IC5: rows in, columns out
        LDD #$0034
        STA 1,X
        STA ,X
        STB 1,X
        STA 3,X
        LDA #$FF
        STA 2,X
        STB 3,X
        LDX #$FF20              ; IC4: DAC and serial out; display bits out
        CLRA
        STA 1,X
        LDA #$FE
        STA ,X
        STB 1,X
        CLRA
        STA 3,X
        LDA #$F8
        STA 2,X
        STB 3,X
        CLR 2,X
        LDA #$88                ; 16 KB of this ROM, 16 KB of the cartridge
        STA >$FF90
        JMP $C000
        ORG $FFF0               ; the words the machine's ROM has here (DESIGN.md, section 5)
        FDB $0000,$FEEE,$FEF1,$FEF4,$FEF7,$FEFA,$FEFD,RESETV
