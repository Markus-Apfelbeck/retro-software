; fdc.inc - where things lie on the disk (tools/mkdisk.py writes it, boot.asm, stage.asm and disk.asm read it). Track 0
; is cylinder 1 side 0, track 1 cylinder 1 side 1, and so on: 16 records of 256 bytes each. The IPL reads only track
; 0's record 1; cylinder 0 is as on every T100 disk and not used.
BOOT      EQU 0D000h            ; where the IPL puts the boot sector
BOOT_READ EQU 0D003h            ; its read routine: HL = to, E = the first track, B = tracks; CY = not read
STAGE     EQU 8000h
T_STAGE   EQU 1
T_ENGINE  EQU 2                 ; 0000h-3FFFh
T_PROG    EQU 6                 ; C000h-FFFFh
T_LANG    EQU 10                ; three languages, a track each
T_SLOTS   EQU 13                ; eight games, a track each
NSLOTS    EQU 8
