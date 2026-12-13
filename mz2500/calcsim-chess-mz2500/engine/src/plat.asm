;==============================================================================
; plat.asm: the engine's whole contact with the machine it runs on
; (CalcSim Chess MZ-2500, M-004, 13 Dec 2026)
;
; Xaver (released as Xaver 1 in CalcSim Chess MSX 2026.2, engine revision
; cdf3681) was written for the MSX, but it was kept clean of the machine from
; the start (engine log X-020:
; "the engine never calls EXTBIO or any BIOS/RST entry"). What is left of the
; machine in the engine is one thing only: it selects which 16 KB of extra RAM
; is visible in page 2 (8000h-BFFFh), where its transposition table, KPK
; bitbase and opening book live. Everything else a chess program needs from
; its machine (the clock tick, the keyboard, the screen, the disk) belongs to
; the program around the engine, behind the API at 0100h.
;
; So the platform layer of the engine is this one macro, PG2SEL, plus the
; rule that on a machine without an MSX memory mapper the caller names the
; engine's segments (ENG_INIT B bit 2); the probe exists only for the MSX.
;
; MACHINE = 1, the MSX: a segment is an MSX memory-mapper segment number; the
;   mapper's page-2 register is port FEh. PG2SEL is "OUT (FEh),A": 11 T + the
;   MSX's M1 wait, 2 bytes. Built so, the engine is Xaver 1 byte for byte
;   (the gate "plat-msx": sha256 of core.bin = 171b6130...).
; MACHINE = 2, the MZ-2500: page 2 is the memory controller's windows 4 and 5
;   (MR4, MR5; the TC17G14AF gate array, I/O map pp. 2-3). A segment is named
;   by the number of its first 8 KB block, which must be even; the second half
;   is the next block. PG2SEL calls MZSEG (api.asm): B4h selects MR4, two B5h
;   writes set MR4 and MR5 (MRSEL steps by one after each). 124 T with the
;   M1 waits, against 12 T on the MSX: once per table probe, under 1 % of a
;   node (M-006 measures it).
;   Rule for the program around the engine on the MZ-2500: its interrupt
;   handler never writes B4h or B5h (MZSEG's three writes are not atomic).
;==============================================================================

MACH_MSX        EQU     1
MACH_MZ         EQU     2

        IFNDEF MACHINE
        DEFINE MACHINE 1                ; the MSX: Xaver 1 as released
        ENDIF
        IF (MACHINE != MACH_MSX) && (MACHINE != MACH_MZ)
        DISPLAY "MACHINE must be 1 (MSX) or 2 (MZ-2500)"
        ASSERT  0
        ENDIF

; PG2SEL: page 2 shows segment A. Keeps every register and every flag.
        MACRO   PG2SEL
        IF MACHINE = MACH_MSX
        out     (0FEh),a
        ELSE
        call    MZSEG
        ENDIF
        ENDM
