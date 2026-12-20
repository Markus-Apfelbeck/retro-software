; hw.inc - the Toshiba T100 and Pasopia PA7010 hardware as this program uses it. TR = T100 Technical Reference (Toshiba
; Australia, 1985), page; PB = ASCII, Pasopia no naibu kouzou (1983), section; DS = the chip's data sheet; OBS =
; observed black-box on the real ROM in the project's emulator. After the T100 Tour's asm/hw.inc (MIT, this repository).

; --- video (TR pp.14, 34-43)
V_ADDRL   EQU 00h       ; out: address 7-0
V_DATA    EQU 01h       ; out: write data 7-0
V_PPI2    EQU 03h       ; 8255 control word: 89h (OBS)
V_MODE    EQU 08h       ; out: bit 7 high resolution, 6 graphics, 5 80 columns, 2-0 background G R B
V_STAT    EQU 09h       ; in: bit 6 busy (a read sets it), 5 vertical sync
V_ADDRH   EQU 0Ah       ; out: bit 7 write data bit 8, 6 read (1) or write (0), 5-0 address 13-8
V_PPI1    EQU 0Bh       ; 8255 control word: 82h (OBS)
V_BUSY    EQU 40h
V_RD      EQU 40h       ; in V_ADDRH: the read signal
V_BIT8    EQU 80h       ; in V_ADDRH: the ninth bit, "this byte is dots"
V_COLOUR  EQU 0F8h      ; a byte F8h + colour without the ninth bit colours the text after it, shown blank (TR p.39)
CRTC_REG  EQU 10h       ; HD46505S
CRTC_DATA EQU 11h
MODE_TEXT EQU 20h       ; 80 x 25 text
MODE_STD  EQU 60h       ; 160 x 100 dots of 8 colours and 80-column text: SCREEN 1 (TR pp.34-37)
MODE_FINE EQU 0E0h      ; 160 x 200 dots of 8 colours and 80-column text: "mode 1.5" (PB 3-5-1; not seen on a real
                        ; machine by this project: the program offers it and never depends on it)
BLACK     EQU 0         ; colours: bit 2 green, 1 red, 0 blue (TR p.35)
BLUE      EQU 1
RED       EQU 2
MAGENTA   EQU 3
GREEN     EQU 4
CYAN      EQU 5
YELLOW    EQU 6
WHITE     EQU 7

; --- Z80 CTC (TR p.16; DS), clock 3.9936 MHz (TR pp.6-8)
CTC0      EQU 28h
CTC1      EQU 29h       ; the speaker: its zero count divided by two, gated by PIO A7 (TR pp.16, 25)
CTC2      EQU 2Ah       ; the program's tick
CTC3      EQU 2Bh
CTC_STOP  EQU 03h       ; software reset, no interrupt
CTC_T16   EQU 07h       ; timer, prescaler 16, time constant follows, reset
CTC_T256I EQU 0A7h      ; interrupt, timer, prescaler 256, time constant follows, reset

; --- Z80 PIO (TR pp.16, 18-22; DS)
PIO_A     EQU 30h       ; out: bit 7 speaker on, 6-4 keyboard scan block, 3-0 scan line
PIO_B     EQU 31h       ; in: the keyboard's eight return lines, low = key down
PIO_AC    EQU 32h
PIO_BC    EQU 33h
SPEAKER   EQU 80h

; --- floppy unit PA7200U, uPD765 (TR pp.17, 54-57; DS)
FD_TCOFF  EQU 0E0h      ; any access: terminal count off
FD_TCON   EQU 0E2h      ; any access: terminal count on
FD_STAT   EQU 0E4h      ; in: bit 7 request for master, 6 to the CPU, 5 execution phase, 4 busy
FD_DATA   EQU 0E5h
FD_CTRL   EQU 0E6h      ; out: bit 6 motor on
