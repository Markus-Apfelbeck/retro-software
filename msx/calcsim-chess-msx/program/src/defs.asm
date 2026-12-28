;==============================================================================
; defs.asm - the program's constants, system addresses and RAM map
;
; Purpose. Every port, system variable and fixed address the program uses is
; named here, with its source; the variables are labels in the assembler's
; device memory at VARB (not saved in the file: the program clears them).
;
;   0000h-00FFh  our page-0 vectors once RAM is in page 0 (0038h JP ISR0,
;                ISR0 at 0070h, 0066h RETN)
;   0100h-3FFFh  the engine program (CHESSENG.BIN; 0100h-3CFFh up to 2026.4),
;                then its tables and RAM to 7FFFh
;   8000h-CFFFh  this program (the BLOAD image), resident part first,
;                init-only data last
;   C000h-CFFFh  after start: the files' read buffer (title time), then the
;                game buffers
;   D000h-D3FFh  the program's variables
;   D400h-D87Fh  the text line buffer (1 bit per pixel, 72 bytes x 16 rows)
;   D880h-DCFFh  the stack (top DD00h; Disk BASIC's HIMEM was measured at
;                DE79h on the NMS 8245 and DE67h on the FS-A1ST)
;   DD00h-       Disk BASIC's and the disk ROM's work area, system variables
;
; Sources: ASCII Corporation, MSX2 Technical Handbook (Tokyo: ASCII, 1987),
; ch. 2 (slots, system variables, the main ROM's ID bytes), ch. 5 (keyboard,
; PSG) and Appendix 6 (the I/O map); ASCII Corporation, MSX-Datapack, vol. 2
; (Tokyo: ASCII, 1991), part 3 (MSX-MUSIC) [DP2 below].
;==============================================================================

; ---- I/O ports [MSX2 Technical Handbook, Appendix 6] ----
VDPD    EQU 98h         ; VRAM data
VDPC    EQU 99h         ; register write / status read
VDPP    EQU 9Ah         ; palette
VDPI    EQU 9Bh         ; indirect register access (R#17)
PSGA    EQU 0A0h        ; PSG address
PSGW    EQU 0A1h        ; PSG data write
PSGR    EQU 0A2h        ; PSG data read
OPLLA   EQU 7Ch         ; MSX-MUSIC: the YM2413's register address (write only) [DP2 3.1.2]
OPLLD   EQU 7Dh         ; ... its data (write only)
PPIB    EQU 0A9h        ; keyboard matrix columns (read)
PPIC    EQU 0AAh        ; keyboard row select (bits 0-3)
PSLOT   EQU 0A8h        ; primary slot register
KJLO    EQU 0D8h        ; Kanji ROM (JIS level 1): character number bits 5-0
KJHI    EQU 0D9h        ; bits 11-6; reading returns the 32 font bytes in turn

; ---- main ROM and system variables [MSX2 Technical Handbook, ch. 2 and Appendix 4] ----
ROMID   EQU 002Bh       ; bits 0-3 character set (0 Japanese), bits 4-6 date format, bit 7 50 Hz
ROMKB   EQU 002Ch       ; bits 0-3 keyboard (0 Japanese, 1 international, 2 French, 3 UK, 4 German)
ROMVER  EQU 002Dh       ; 0 MSX1, 1 MSX2, 2 MSX2+, 3 MSX turbo R
CHGCPU  EQU 0180h       ; turbo R: A = 80h + mode (0 Z80, 1 R800 ROM, 2 R800 DRAM), LED updated
GETCPU  EQU 0183h       ; turbo R: A = the current mode
RAMAD0  EQU 0F341h      ; slot of the RAM in page 0 (set by the disk ROM)
RAMAD1  EQU 0F342h      ; ... page 1
        IFDEF   FSHIMON
BDOS    EQU FSHIM       ; the cartridge and CHESS.BIN builds: the file shim (fshim.asm) in front of
FSHIM   EQU 0D880h      ; Disk BASIC's entry DOSENT, at the bottom of the UI's stack area (fshim.asm: why)
        ELSE
BDOS    EQU 0F37Dh      ; Disk BASIC's system call entry (C = function)
        ENDIF
HREAD   EQU 0FF07h      ; H.READ: BASIC's "Ok"; the cartridge starts from its first call (cart.asm)
LDRFLG  EQU 0DB40h      ; (2026.3 r4) how the cartridge started (cart.asm): 0FFh by the BIOS or BASIC, 1 by a
                        ; loader, 2 by a loader and its files are in VRAM (fshim.asm STAGEP). In the stack's
                        ; room above the file shim and below the stack's deepest measured use (DC6Eh); CREADY
                        ; writes it before anything else of the program runs, and SYSINIT does not clear it.
HSTKE   EQU 0FEDAh      ; H.STKE: a loader pushes its address as the return of a cartridge's INIT (cart.asm CLOADR)
HIMEM   EQU 0FC4Ah
JIFFY   EQU 0FC9Eh      ; the BIOS's frame counter (before TAKEOVR)
EXPTBL  EQU 0FCC1h      ; per primary slot: 80h if expanded
SLTTBL  EQU 0FCC5h      ; per primary slot: the secondary slot register's value
RDSLT   EQU 000Ch       ; A = slot, HL = address: A = the byte (interrupts off)
WRSLT   EQU 0014h       ; A = slot, HL = address, E = the byte
RG9SAV  EQU 0FFE8h      ; the BIOS's copy of VDP R#9 (bit 1: 50 Hz)

; ---- memory map ----
GAMEBUF EQU 0C000h
ENGBUF  EQU 0C000h      ; title time only: the engine file's chunks
ENGCHK  EQU 1000h       ; chunk size
; The game's two records (2026.3). Every ply is kept twice: as the engine's move
; (3 bytes: from, to, flag;
; take back, forward and GAME.SAV replay it) and as its SAN (at most 7 characters and 00h, for the move list and
; the PGN). 2026.1 and 2026.2 kept both in C000h-CCE3h, 8 + 3 bytes for each of 300 plies, and nothing stopped a
; game at ply 300. The Lichess game bFSg7QbR (13 Dec 2026, a bot against a bot) reached ply 310: the SAN of ply 300
; onwards overwrote the first plies of the record, and the record of ply 309 ran into the board mirror at CD00h,
; so the move typed as f6d7 read back as f6a1.
; The limit is now the engine's own. Its record (GAME) holds E_MAXNP plies, 400, and ENG_PLAY refuses a move past
; it; a longer record here would buy nothing without an engine change (its key planes, ZGK, bound it at 511).
; 400 x 11 bytes do not fit page 3 (C000h-CCFFh, 3,328 bytes), so the SAN moved to VRAM (SANV, read and written
; 8 bytes at a time: game.asm SANPTR, SANPUT) and the record stays in RAM, where REPLAY walks it once per take
; back. At ply MAXGP the game ends drawn (S_DRLIM) and DOMOVE refuses any further move (game.asm GPFULL).
MAXGP   EQU E_MAXNP     ; the longest game in plies: 400 (200 moves)
        ASSERT MAXGP = 400, "S_DRLIM says 200 moves (tools/strings.py, strings_kana.py)"
SVHL    EQU 34          ; GAME.SAV's header (save.asm)
GMHDR   EQU 0C000h      ; GAME.SAV's header is built here, in front of the record: GMSAVE writes both in one piece
GMREC   EQU GMHDR + SVHL    ; the game's moves: from, to, flag per ply (redo kept above GPLY)
GMEND   EQU GMREC + 3 * MAXGP
SVBUF   EQU GMEND       ; GMLOAD reads GAME.SAV here and checks it before the game's own record is touched;
SVBSZ   EQU SVHL + 3 * MAXGP + 1    ; one byte more than the longest valid file, so that a longer one shows
        ASSERT SVBUF + SVBSZ <= UBRD
SANV    EQU 1C000h      ; VRAM page 1, y 448-460: the SAN of every ply, 8 bytes each (below it, y 320-418 at most,
                        ; the menus' save-under; menu.asm asserts it)
SANVB   EQU SANV >> 14  ; ... its R#14 (A16-A14), the same for every entry:
        ASSERT (SANV & 3FFFh) = 0 && 8 * MAXGP <= 4000h, "the SAN table must lie in one 16 KB VRAM bank"
; the engine's position as ENG_BOARD gives it, mirrored in page 3 (engapi.asm EBSYNC): the drawing reads these,
; never the engine's RAM (the engine's interface is its jump table alone), and they stay readable while the
; disk calls hold the ROMs
UBRD    EQU 0CD00h      ; the board as 0x88 (left halves; [sq] = piece code or 0), 256-byte aligned
UPLIST  EQU 0CD80h      ; the position block: the piece list (32 slots, 0x88, 0CCh captured)
USTM    EQU UPLIST + 32 ; ... the side to move (0 white, 8 black), castling, e.p., half-move clock, score
UPOSLN  EQU 38
EBBUF   EQU 0CE00h      ; ENG_BOARD's 102-byte answer
        ASSERT EBBUF + 64 + UPOSLN <= 0D000h
; page-3 scratch after the board mirror (11 Dec): free once DATLOAD has run (its 4 KB blocks went to C000h-CFFFh),
; so only buffers that are filled before use, never data the BLOAD image brings
SCR3    EQU 0CE80h
NIB2    EQU SCR3        ; TSHOW: 4 pixels -> 2 bytes of the box's colours (32 bytes, 32-byte aligned for OR)
KGB     EQU SCR3 + 32   ; KFIDX: one kana glyph (12)
MENUX   EQU KGB + 12    ; MENUBAR: each menu title's left edge (2 x 9)
SCNAMB  EQU MENUX + 18  ; SCSAVE: the score file's name (11)
D32     EQU SCNAMB + 11 ; stats.asm: 32-bit work (3 x 4)
M32     EQU D32 + 4
T32     EQU M32 + 4
SANRB   EQU T32 + 4     ; game.asm: one ply's SAN between VRAM and its reader or writer (8)
SCR3END EQU SANRB + 8
        ASSERT EBBUF + 64 + UPOSLN <= SCR3
        ASSERT SCR3END <= 0D000h
        IFNDEF  XAVERIV
        DEFINE  XAVERIV 1       ; 1: the engine is Xaver IV, with TABLES.BIN (datload.asm): 2026.8; 0: Xaver III.1, 2026.7 r2 byte for byte
        ENDIF
        IFNDEF  AVGLV
        DEFINE  AVGLV 1         ; 1: a level's seconds are an average (avg.asm); 0: a limit, the program as in 2026.6
        ENDIF
        IF AVGLV
AVCODE  EQU SCR3END             ; avg.asm's code, from the end of DATLOAD on; it ends below D000h
AVVRAM  EQU 0FB00h              ; ... until then in VRAM page 0, behind the sprite attributes (FA00h-FA7Fh)
        ENDIF
        ASSERT  AVGLV || !XAVERIV
        ASSERT (NIB2 & 1Fh) = 0
E_BRD   EQU UBRD        ; (the names the drawing code used for the engine's own cells)
E_STM   EQU USTM
E_PLIST EQU UPLIST
LOADMAX EQU 0D000h
STRVRAM EQU 0D400h      ; VRAM page 0, y 212-239 (below the sprite patterns at F000h): the language tables
GSBLEN  EQU 100         ; the longest string (strings.py checks it) + 1
VARB    EQU 0D000h
TB      EQU 0D400h      ; text buffer, TBS bytes per row
TBS     EQU 72
TBEND   EQU TB + TBS * 16
STACKT  EQU 0DD00h

; ---- the program's variables: labels in the (unsaved) device memory at VARB ----
        ORG     VARB
MSXV    DS 1           ; ROMVER
PAL50   DS 1           ; 1: 50 Hz
HZ      DS 1           ; 50 or 60
KANJI   DS 1           ; 1: a Kanji ROM answers
LANG    DS 1           ; 0 EN, 1 DE, 2 JA
CPUM    DS 1           ; turbo R CPU mode (0 Z80, 1/2 R800), 0FFh on an MSX2
ROMSLT  DS 1           ; slot of the main ROM (EXPTBL+0 bit 7)
RAM0    DS 1           ; RAMAD0
RAM1    DS 1           ; RAMAD1
FRAMES  DS 2           ; our frame counter (ISR)
THINKF  DS 1           ; 0: page 2 is the program's; 1: the engine searches (the ISR watches SPACE);
                       ; 2: an engine call that may map page 2 (no SPACE watch)
FCOL    DS 1           ; fill colour
TFG     DS 1           ; text colours
TBG     DS 1           
TH      DS 1           ; text box height (rows)
TLOFF   DS 1           ; Latin glyph row offset in the box (3 in a 16-row box)
TW      DS 2           ; text box width (pixels, even)
TX      DS 2           ; text pen (pixels, relative to the box)
PAIR    DS 4           ; 2 pixels -> byte, for the current colours
OB      DS 5           ; glyph bits being shifted
KBUF    DS 32          ; one Kanji ROM glyph
CMDB    DS 15          ; VDP command block, R#32-R#46
KEYNOW  DS 11          ; keyboard matrix rows 0-10 now (0 = pressed)
KEYPRV  DS 11          ; ... the frame before
REPK    DS 1           ; the key repeating (row * 8 + bit, 0FFh none)
REPT    DS 1           ; frames to its next repeat
MOUSE   DS 1           ; 1: a mouse answers in port 1
MSX     DS 2           ; pointer x (0-511)
MSY     DS 1           ; pointer y (0-211)
MSBT    DS 1           ; buttons now (bit 0 left, bit 1 right)
MSBP    DS 1           ; ... before
MSMOV   DS 1           ; 1: the pointer moved this frame
MSDOWN  DS 1           ; square under the left button's press, 0FFh none
NOMS    DS 1           ; frames the mouse looked absent
JOYP    DS 1           ; joystick lines (port 2, and port 1 without a mouse), 1 = pressed
JOYPV   DS 1           
FLIP    DS 1           ; 1: black at the bottom
CURSQ   DS 1           ; keyboard cursor square (0-63)
CURV    DS 1           ; 1: the cursor is shown
SELSQ   DS 1           ; selected square, 0FFh none
LASTF   DS 1           ; last move's squares (0-63), 0FFh none
LASTT   DS 1           
HINTF   DS 1           ; hint squares, 0FFh none
HINTT   DS 1           
HINTG   DS 1           ; hint's flag byte
DOTS    DS 64          ; 1: a legal target of the selected piece
WANTP   DS 64          ; square contents wanted: piece code, flags
WANTF   DS 64          
SHADP   DS 64          ; ... and as drawn (0FFh: unknown)
SHADF   DS 64          
GPLY    DS 2           ; plies played
GTOP    DS 2           ; plies recorded (redo above GPLY)
COMPS   DS 1           ; the side the computer plays: 0 white, 8 black, 0FFh none
PAUSE   DS 1           ; 1: the computer waits (after take back / forward)
OVER    DS 1           ; 0 playing, else the result string id
LEVEL   DS 1           ; 1-6
SOUND   DS 1           ; 1 on
CLKW    DS 2           ; seconds used by White, Black
CLKB    DS 2           
CLKF    DS 1           ; frames into the current second
STATID  DS 1           ; status string id
THDEP   DS 1           ; last search depth, best move (for the status line)
THMV    DS 8           
NUMBUF  DS 12          
STRB    DS 40          ; a string being built
ENGOK   DS 1           ; 1: the engine file was loaded
NODESL  DS 4           ; last search's nodes and ticks
TICKSL  DS 2           
FCB     DS 40          ; the BDOS file control block
STATSV  DS 1           ; 1: the statistics block in the move list's place
STN     DS 2           ; statistics (stats.asm): the computer's searches,
STDEP   DS 2           ; ... their depths summed,
STNOD   DS 4           ; ... their nodes,
STTIK   DS 4           ; ... their ticks,
STLONG  DS 2           ; ... the longest (ticks)
STEND:
KQ      DS 16          ; the key queue (sys.asm KQSCAN): keys that went down
KQR     DS 1           ; ... read index
KQW     DS 1           ; ... write index
KQPRV   DS 11          ; ... the matrix at the last scan
MSLAT   DS 1           ; mouse buttons seen down by the interrupt (bits 4-5, 1 = down)
UISEG   DS 1           ; the program's page-2 mapper segment (SEGPRB), 0FFh: not found
P1SEG   DS 1           ; page 1's segment at the probe
SEGSAV  DS 16          ; SEGPRB's save of 4000h-400Fh
THX     DS 2           ; CBTHINK: x of the depth/move cells in the status line (DRAWSTAT)
THCX    DS 2           ; ... the next cell's x
THB     DS 2           ; ... the iteration's best move (from, to)
DKBC    DS 2           ; DSKCALL (disk.asm): the call's registers,
DKDE    DS 2
DKHL    DS 2
DKSP    DS 2           ; ... its stack pointer (for the abort exit)
DKO1    DS 2           ; ... the disk ROM's three exits as they were
DKO2    DS 2
DKO3    DS 2
DKHIT   DS 1           ; ... 1: a physical error came (DKCODE: the disk ROM's error byte); 2: no BDOS (cartridge)
DKCODE  DS 1
PGNERR  DS 1           ; PGNSAVE: the first write failure (DK_*)
PGNP    DS 2           ; ... the buffer's fill pointer
PGNCOL  DS 1           ; ... the movetext line's length
PGNSTM  DS 1           ; ... the side to move, the engine's name (copied before the disk calls)
PGNNMB  DS 32
PGNSC   DS 1           ; ... 1: the score file's tags too (SCSAVE)
STPGN   DS 1           ; stats.asm: 1 = the statistics lines go to the PGN file as tags
PNAME   DS 15          ; the player's name (save.asm NAMEIN), 00h-terminated, up to 14 characters
NAMOLD  DS 15          ; ... as it was before the entry (ESC)
SCDONE  DS 1           ; 1: this game's score file was written (or tried)
        IFDEF   STPHASE
STPH    DS 1           ; test build: A5h into STPH + i when start-up phase i is done (read by a test script on the exhibit)
STPH1   DS 1
STPH2   DS 1
STPH3   DS 1
STPH4   DS 1
STPH5   DS 1
STPH6   DS 1
STPH7   DS 1
STPH8   DS 1
        ENDIF
        IFDEF   TMEAS
TMS     DS 8           ; test build: FRAMES at HELP's start / page drawn, DRAWMVS's start / end
        ENDIF
FMOK    DS 1           ; 1: MSX-MUSIC (a YM2413 on ports 7Ch/7Dh) answers (init.asm FMPROBE)
SCNUM   DS 2           ; SCSAVE: the highest SCOREnnn.PGN number found
TIMERP  DS 2           ; the engine's tick counter (ENG_TIMER); the interrupt counts it
TDUMMY  DS 2           ; ... before ENGSTART
ESEG0   DS 1           ; ENG_INIT: the first mapper segment the engine took,
ESEGN   DS 1           ; ... how many (0: its table is off)
XSEGN   DS 1           ; SEGPRE: the segments DOS2's ALL_SEG gave (engapi.asm), their list
XSEGL   DS 28
KCOPY   DS 10          ; kpkload.asm: the copy into an engine segment (code, put here at start: page 3)
ESEGLP  DS 2           ; ... the list of its segments (DE; not consecutive under the DOS2 mapper routines)
ENAME   DS 2           ; ... its name string
RESB    DS RESLEN      ; the last ENG_THINK's result block (engapi.asm R_*)
GSFLIP  DS 1           ; GETSTR's two string buffers, used in turn
GSB0    DS GSBLEN
GSB1    DS GSBLEN
        IF AVGLV
AVT     DS 2           ; avg.asm: the level's average, ticks
BANK    DS 2           ; ... the time saved against it
ASLK    DS 2           ; ... the time left to the bound of L a move
AVLV    DS 1           ; ... the level they belong to, 0: start empty
        IF XNET
AVST    DS 1           ; decide.asm: LOST (bits 0-1) and WON (bits 4-5)
        ENDIF
        ENDIF
        IF XAVERIV
RTST    DS 1           ; TABLES.BIN (datload.asm): 0 not loaded, 1 no mapper segment for it, 2 the engine plays with it;
                       ; 3 the engine plays with the network (XNET)
        ENDIF
DOS2    DS 1           ; 1: the disk system is MSX-DOS 2 (SYSINIT asks BDOS 6Fh); DSKCALL then keeps off F1E6h
        IFDEF   CART
CARTSL  DS 1           ; the cartridge's slot id (cart.asm CINIT leaves it in H.READ + 1)
        ENDIF
VAREND:
        ASSERT VAREND <= TB
