; quiet.asm: no interrupt from the PIAs or the GIME. For boot.asm and loader.asm.
        LDX #$FF01              ; the PIAs ask for nothing: no horizontal, field, serial or cartridge interrupt
        LDA ,X
        ANDA #$FE
        STA ,X
        LDA 2,X
        ANDA #$FE
        STA 2,X
        LDX #$FF21
        LDA ,X
        ANDA #$FE
        STA ,X
        LDA 2,X
        ANDA #$FE
        STA 2,X
        CLR >$FF92              ; nor does the GIME
        CLR >$FF93
