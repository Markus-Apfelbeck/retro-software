; MSX system addresses and ports used by CSTERM, with their documents.
;   MSX2 Technical Handbook (TH): Appendix 1 (BIOS), Appendix 4 (work area), Chapter 4 (VDP),
;   Chapter 5 (slots); MSX-Datapack Vol. 2 part 7 (RS-232C); turbo R Technical Handbook.

; ---- BIOS entries (TH Appendix 1)
CGTABL      EQU 0004h       ; word: address of the character font in the main ROM
ENASLT      EQU 0024h       ; A = slot, H = page's top byte: select the slot in that page
CHSNS       EQU 009Ch       ; Z if no key is waiting
BREAKX      EQU 00B7h       ; carry while CTRL+STOP is held (TH Appendix 1)
CHGET       EQU 009Fh       ; A = the next key (waits)
CHGMOD      EQU 005Fh       ; A = screen mode
RSLREG      EQU 0138h       ; A = the primary slot register
CHGCPU      EQU 0180h       ; turbo R: A = the CPU mode (0 Z80, 1 R800 ROM, 2 R800 DRAM; bit 7 the LED)
GETCPU      EQU 0183h       ; turbo R: A = the CPU mode now
MSXVER      EQU 002Dh       ; the main ROM's MSX version: 0 MSX1, 1 MSX2, 2 MSX2+, 3 turbo R

; ---- work area (TH Appendix 4, Chapter 5)
HOKVLD      EQU 0FB20h      ; bit 0 = EXTBIO is in use (TH Appendix 4)
EXTBIO      EQU 0FFCAh      ; the extended BIOS hook: D = the device, E = the function
EXPTBL      EQU 0FCC1h      ; 4 bytes: bit 7 = primary slot n is expanded
SLTTBL      EQU 0FCC5h      ; 4 bytes: the secondary slot register of each primary slot
H_STKE      EQU 0FEDAh      ; hook called once all cartridges are initialised (TH Chapter 3)
H_READ      EQU 0FF07h      ; hook called when BASIC waits for a line (the "Ok" prompt; TH Appendix 4)
HIMEM       EQU 0FC4Ah      ; the top of the RAM BASIC may use
H_KEYI      EQU 0FD9Ah      ; hook called on every interrupt, first (TH Appendix 4)
H_TIMI      EQU 0FD9Fh      ; hook called on every VDP interrupt (TH Appendix 4)
NEWKEY      EQU 0FBE5h      ; 11 bytes: the keyboard matrix as last scanned, 0 = pressed (TH Appendix 4)
GETPNT      EQU 0F3FAh      ; the key buffer's read pointer (TH Appendix 4)
PUTPNT      EQU 0F3F8h      ; the key buffer's write pointer (TH Appendix 4)
KEYBUF      EQU 0FBF0h      ; the key buffer: 40 bytes, a ring (TH Appendix 4)
RG8SAV      EQU 0FFE7h      ; R#8..R#23 as last written (R#n at RG8SAV+n-8)

; ---- VDP ports (TH Chapter 4)
VDP_DATA    EQU 98h
VDP_CTRL    EQU 99h
VDP_PAL     EQU 9Ah
VDP_INDR    EQU 9Bh         ; the register R#17 points at

; ---- kanji ROM ports (TH Appendix 6; Datapack Vol. 2 p. 670)
KANJI1_LO   EQU 0D8h        ; JIS level 1: bits 5-0 of the lower address (write)
KANJI1_HI   EQU 0D9h        ; bits 5-0 of the upper address (write); the font bytes (read)
KANJI2_LO   EQU 0DAh        ; JIS level 2, the same way
KANJI2_HI   EQU 0DBh

; ---- the standard RS-232C cartridge's chips (Datapack Vol. 2 part 7 ch. 1, table 7.1)
RS_DATA     EQU 80h         ; 8251 data
RS_STAT     EQU 81h         ; 8251 command (write) / status (read)
RS_SYS      EQU 82h         ; system status (read): D7 CTS, D6 OUT2, D1 RI, D0 CD, active low
RS_CNT0     EQU 84h         ; 8253 counter 0: the receiver's rate
RS_CNT1     EQU 85h         ; 8253 counter 1: the transmitter's rate
RS_PITCTL   EQU 87h         ; 8253 control word
