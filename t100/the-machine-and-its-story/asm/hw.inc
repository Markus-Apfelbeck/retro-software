; The T100 and Pasopia PA7010 hardware as this software uses it. Every line names its source:
; TR = Toshiba T100 Technical Reference (Toshiba Australia, 1985), page; DS = the chip's data
; sheet; OBS = observed black-box on the real ROM running on the project's emulator
; (tools/observe-ipl.ts). REAL-HARDWARE.md has the whole list and what is verified.

; --- video (TR pp.14, 34-43)
V_ADDRL   EQU 00h       ; out: video memory address 7-0
V_DATA    EQU 01h       ; out: video memory write data 7-0
V_READ    EQU 02h       ; in:  video memory read data 7-0
V_PPI2    EQU 03h       ; 8255 control word (89h: A and B out, C in; OBS)
V_MODE    EQU 08h       ; out: bit 7 high resolution, 6 graphics, 5 80 columns, 2-0 background G R B
V_STAT    EQU 09h       ; in:  bit 7 read data bit 8, 6 busy, 5 vertical sync, 4 CRT (1) or LCD (0)
V_ADDRH   EQU 0Ah       ; out: bit 7 write data bit 8, 6 read (1) or write (0), 5-0 address 13-8
V_PPI1    EQU 0Bh       ; 8255 control word (82h: A and C out, B in; OBS)
V_BUSY    EQU 40h
V_VSYNC   EQU 20h
V_RD      EQU 40h       ; in V_ADDRH: the read signal
V_BIT8    EQU 80h       ; in V_ADDRH: the ninth bit (reverse video in text, "this is a dot pattern" in graphics)
V_80COL   EQU 20h
V_GRAPH   EQU 40h
V_HIRES   EQU 80h
CRTC_REG  EQU 10h       ; HD46505S register select
CRTC_DATA EQU 11h       ; HD46505S register data
V_COLOUR  EQU 0F8h      ; a byte F8h+colour (ninth bit 0) sets the colour of what follows and shows blank (TR p.39)

; colours: bit 2 green, bit 1 red, bit 0 blue (TR p.35)
BLACK     EQU 0
BLUE      EQU 1
RED       EQU 2
MAGENTA   EQU 3
GREEN     EQU 4
CYAN      EQU 5
YELLOW    EQU 6
WHITE     EQU 7

; --- Z80 CTC (TR p.16; DS): the clock is 3.9936 MHz (TR pp.6-8)
CTC0      EQU 28h       ; cassette and serial clock in the ROM's use
CTC1      EQU 29h       ; the speaker: zero-count output, divided by two, gated by PIO A7 (TR pp.16, 25)
CTC2      EQU 2Ah       ; keyboard timing in the ROM's use
CTC3      EQU 2Bh       ; system clock in the ROM's use; its clock input is channel 2's output
CTC_STOP  EQU 03h       ; control word: software reset, no interrupt
CTC_T16   EQU 07h       ; timer, prescaler 16, time constant follows, reset
CTC_T256  EQU 27h       ; timer, prescaler 256, time constant follows, reset
CTC_INT   EQU 80h       ; interrupt enable

; --- Z80 PIO (TR pp.16, 18-22; DS)
PIO_A     EQU 30h       ; out: bit 7 speaker on, 6-4 keyboard scan block C B A, 3-0 scan line
PIO_B     EQU 31h       ; in:  the keyboard's eight return lines, low = key down
PIO_AC    EQU 32h
PIO_BC    EQU 33h
SPEAKER   EQU 80h

; --- memory mode (TR pp.10-13, 17)
MEMMODE   EQU 3Ch       ; out: bit 2 reset, bit 1 all RAM, bit 0 ROM PACK
MEM_RAM   EQU 02h

; --- floppy unit PA7200U, uPD765 (TR pp.17, 54-57; DS)
FD_TCOFF  EQU 0E0h      ; any access: terminal count off
FD_TCON   EQU 0E2h      ; any access: terminal count on
FD_STAT   EQU 0E4h      ; in: bit 7 request for master, 6 data direction (1 = to the CPU), 5 execution phase, 4 busy
FD_DATA   EQU 0E5h
FD_CTRL   EQU 0E6h      ; out: bit 7 reset, bit 6 motor on

; --- the boot sector's services (boot.z80)
BOOT      EQU 0D000h    ; where the IPL loads cylinder 1, side 0, record 1; entered if its first byte is F3h (OBS)
BOOT_READ EQU BOOT+3    ; reads tracks: HL = destination, E = first track, B = how many; carry = error
