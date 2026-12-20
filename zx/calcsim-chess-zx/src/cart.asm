;==============================================================================
; cart.asm - CalcSim Chess ZX Spectrum on a Sinclair ZX Interface 2 ROM cartridge
;
; What it is. The Interface 2's cartridge is 16 KB of ROM that takes the place of the Spectrum's own ROM at
; 0000h-3FFFh while it is plugged in [1]; the machine starts in it at power-on. This cartridge holds the 48K tape's
; program (2026.2: the program, the engine with its transposition table, the title and key pages) compressed with
; ZX0, a small Z80 decoder, and a character set of its own:
;   0000h        DI, the stack, then BOOT
;   0038h        EI, RETI (IM 1's entry; never used: the program runs in IM 2)
;   0066h        RETN (the NMI)
;   0069h-       BOOT: the image decompressed to 6900h-BFFFh (the program at 6900h, the engine at 8100h with the
;                cold text in its free bytes), then JP 6900h, the tape's own start; the ZX0 decoder; the compressed
;                image
;   3D00h-3FFFh  the character set, chars 20h-7Fh (tools/font.py): where the program reads the ROM's (ROMFONT)
; The program and the engine are the tape's bytes (build.sh compares the decompressed image with them), so the
; engine searches node for node as on the tape. The RAM below 6900h and above BFFFh is not touched here; the program
; and the engine set up what they use, as they do after the tape (the ROM's own RAM test, which the tape's machine
; ran, does not run with the cartridge in).
;
; The decoder is ZX0's "standard" one (Einar Saukas and Urusergi, BSD 3-clause: third_party/zx0, unchanged), the
; image compressed by ZX0's optimal compressor (the same folder's src, built by build.sh).
;
; [1] Sinclair Research, ZX Interface 2 (1983): the cartridge's ROM is selected in place of the internal ROM over
;     the whole 0000h-3FFFh range; the two joystick sockets read as the keys 6-0 and 1-5 (left, right, down, up,
;     fire), which this program does not use (its digits are ranks).
;==============================================================================

        DEVICE  ZXSPECTRUM48

PAYORG    EQU 6900h                     ; the decompressed image's start: the program's START
PAYEND    EQU 0C000h
FONT      EQU 3D00h                     ; char 20h (main.asm ROMFONT 3C00h + 8 x 20h)

        ORG     0000h
        di
        ld      sp,PAYORG               ; below the image (the decoder's stack must not be written over; START sets
        jp      BOOT                    ; the program's own)

        ORG     0038h
        ei
        reti

        ORG     0066h
        retn

BOOT:   ld      hl,PACKED
        ld      de,PAYORG
        call    dzx0_standard
        jp      PAYORG

        INCLUDE "../third_party/zx0/dzx0_standard.asm"

PACKED: INCBIN  "../build/cart-payload.zx0"
PACKEND:
        DISPLAY "cartridge: compressed image ", /D, PACKEND - PACKED, " bytes at ", /H, PACKED, "; ", /D, FONT - PACKEND, " bytes spare"
        ASSERT  PACKEND <= FONT, "the compressed image reaches the character set"

        ORG     FONT
        INCLUDE "gen/font.inc"
        ASSERT  $ = 4000h

        SAVEBIN "../build/CART.ROM", 0, 4000h
