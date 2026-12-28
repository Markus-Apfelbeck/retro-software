;==============================================================================
; main.asm - CalcSim Chess MSX 2026.1: the program around the engine, top file
;
; What it is. The user interface of CalcSim Chess MSX for the MSX2, MSX2+
; and MSX turbo R: SCREEN 7 (the V9938's GRAPHIC 6, 512 x 212 pixels, 16 of
; 512 colours), a proportional Latin font and pieces of the project's own
; design, kanji read at run time from the machine's own Kanji ROM (never
; copied), English, German and Japanese, keyboard, MSX mouse and joystick.
; The engine (CHESSENG.BIN, engine/) is a separate file reached only through
; its jump table at 0100h.
;
; Lineage. The look, the keys and the tone are CalcSim Chess C64 LEO II's on the
; Commodore 64: the white and orange board in a brown frame, light-blue
; last-move brackets, green hint brackets, F1 "the computer plays", F5 the
; level, F8 help, the self-ironic title and the MIT licence line with Peter
; Jennings' credit. New on the MSX (decided 10 Dec 2026): the menu bar, the
; mouse and joystick, legal-target dots, a turned board, three languages and
; the turbo R's CPU switch (F10). The engine's ancestry runs back to
; MicroChess (c) 1976 Peter Jennings. MIT License.
;
; Why SCREEN 7. Twice SCREEN 5's horizontal resolution gives crisp letters and
; piece outlines; 16 colours are all the board scheme needs; and the V9938
; has two 64 KB pages, so page 1 holds the piece atlas and the save-unders
; off screen. Every drawing is a VDP command (HMMV, LMMV, LMMM, HMMC): the
; CPU sends a rectangle's 15 register bytes instead of its pixels [1].
;
; The performance rule: "strength before comfort". Nothing runs per frame
; during a search but the interrupt routine, which counts the frame and the
; engine's tick and reads one keyboard row for SPACE (move now); the screen
; is drawn between moves, and once per completed iteration (the thinking
; line). Measured on 11 Dec 2026 on the exhibit's Philips NMS 8245 (PAL, Z80)
; against a build whose interrupt only counts the tick (-DBARE), both
; searching 1,024 nodes: 207 against 206 ticks and 230 against 228, so the
; whole interface costs the search 0.5 % and 0.9 %, all of it the thinking
; line.
;
; How it runs:
;   - Disk BASIC runs AUTOEXEC.BAS, which BLOADs this file to 8000h and runs
;     it; no MSX-DOS system files are needed on the disk (they are not the
;     project's to ship). Files are read through Disk BASIC's BDOS entry [2].
;   - The machine facts are read while the BIOS still owns page 0 (SYSINIT);
;     the language tables go to VRAM, the engine file to 0100h; the title is
;     drawn; then pages 0 and 1 are switched to RAM and the program takes the
;     interrupt at 0038h (TAKEOVR). ENG_INIT and the data files run while the
;     title is on the screen. Measured 11 Dec 2026, frames from power-on to
;     the title's key wait: NMS 8245 1,051 (50 Hz, 21 s), FS-A1ST 1,498 and
;     FS-A1GT 1,570 (60 Hz, 25 and 26 s); the disk's rotation, not the CPU,
;     bounds the loading phases.
;
; Memory (RAM): 8000h-BFxxh this program, resident; C000h-CCE3h the files'
; read buffer at start, then the moves' notation and the game record;
; CD00h-CEFFh the engine's position mirrored (ENG_BOARD); D000h-D3FFh the
; variables and the key queue; D400h-D87Fh the text line buffer (also the
; disk buffer); D880h-DCFFh the stack; DD00h- Disk BASIC's work area, kept
; for disk I/O. VRAM: page 0 the screen; 0D400h- the language file; page 1
; the piece atlas, the glide's save-under, the thinking line's digits and
; the menus' save-under.
;
; Assemble: sh build.sh (sjasmplus 1.21.0).
;
; [1] Yamaha, V9938 MSX-VIDEO Technical Data Book (Hamamatsu: Nippon Gakki,
;     1985), the command engine (HMMC, HMMM, HMMV, LMMC, LMMM, LMMV).
; [2] ASCII Corporation, MSX2 Technical Handbook (Tokyo: ASCII, 1987), ch. 3:
;     the MSX-DOS system calls and the FCB; Disk BASIC's entry F37Dh.
;==============================================================================

;------------------------------------------------------------------------------
; The test builds. A few symbols, given on the command line (sjasmplus -DNAME),
; assemble measurement and test variants; the release build defines none of
; them. They stay in the source because the figures quoted in its comments
; were measured with them, and anyone can repeat a measurement with them:
;   BARE      the interrupt only counts the engine's tick: the A/B build that
;             measured what the interface costs the search (main.asm header)
;   ABNODE    both A/B builds search a fixed node budget, so the nodes are equal
;             by construction and the ticks are the cost
;   STPHASE   marks each start-up phase done (A5h at STPH + n), so a script can
;             time the phases frame by frame (the start-up figures)
;   TMEAS     frame counts around the help page and the move list (text.asm's
;             speed table)
;   NOSHOW    draws text without the HMMC stream (rendering against streaming)
;   STKMEAS   paints the stack below the iteration callback and keeps the
;             deepest use (the 20-24 bytes measured)
;   THTEST    the thinking line once with a given depth (its layout at two
;             digits)
;   KPKTEST   a K+P v K position instead of the start (the bitbase in play)
;   KPKVFY    reads each loaded data file back from its segment and sums it
;   XSEGTEST  a fixed, unordered segment list, as DOS2's ALL_SEG may give it
;   DKSTEP    counts each disk call and pauses, to image the disk between calls
;   NOROOM    the free-space check off (how the full-disk defect was found)
;   NODRAG    no dragged piece
;   DKPAD     bytes in front of the disk code: its exits must work at any address (#4657)
;------------------------------------------------------------------------------

        DEVICE NOSLOT64K

; The three editions, since release 2026.2 (build.sh assembles this file once for each):
;   (default)  the disk: CHESSMSX.BIN and its files on a 720 KB disk, started by AUTOEXEC.BAS
;   -DCART     the ROM cartridge: an ASCII8 MegaROM (cart.asm), the files in its banks
;   -DBINARC   CHESS.BIN: one file for BLOAD"CHESS.BIN",R, the files packed after the program
; The program is the same in all three; the two others differ only in where their BDOS calls go
; (fshim.asm) and, for the cartridge, in how it starts (init.asm SYSINIT).
        IFDEF   CART
        DEFINE  FSHIMON
        DEFINE  OUT_MSX "../build/cart/CHESSMSX.BIN"
        DEFINE  OUT_STR "../build/cart/CHESSSTR.BIN"
        DEFINE  OUT_STK "../build/cart/CHESSSTK.BIN"
        ELSE
        IFDEF   BINARC
        DEFINE  FSHIMON
        DEFINE  OUT_MSX "../build/bin/CHESSMSX.BIN"
        DEFINE  OUT_STR "../build/bin/CHESSSTR.BIN"
        DEFINE  OUT_STK "../build/bin/CHESSSTK.BIN"
        ELSE
        DEFINE  OUT_MSX "../build/CHESSMSX.BIN"
        DEFINE  OUT_STR "../build/CHESSSTR.BIN"
        DEFINE  OUT_STK "../build/CHESSSTK.BIN"
        ENDIF
        ENDIF

        MACRO   PHASE n                 ; test build -DSTPHASE: mark start-up phase n done
        IFDEF   STPHASE
        ld      a,0A5h
        ld      (STPH + n),a
        ENDIF
        ENDM

        INCLUDE "gen/engine.inc"
        INCLUDE "gen/layout.inc"
        INCLUDE "defs.asm"

;------------------------------------------------------------------------------
; The BLOAD header (7 bytes) directly before the program: FEh, start, end, run.
;------------------------------------------------------------------------------
        ORG     8000h - 7
BHEAD:  DB      0FEh
        DW      PSTART, PEND - 1, START

        ORG     8000h
PSTART:
START:  di
        ld      sp,STACKT
        call    VDPMODE                 ; first: GRAPHIC 6 (its VRAM interleave)
        call    SYSINIT                 ; machine facts, while the BIOS is in page 0
        call    VDPINIT                 ; SCREEN 7, palette, sprites
        call    ATLAS                   ; the pieces into VRAM page 1
        call    THSTRIP                 ; the thinking line's glyph cells into VRAM page 1
        ei
        PHASE   0
        call    STRLOAD                 ; CHESSSTR.BIN: the language tables to VRAM (BDOS)
        PHASE   1
        call    ENGLOAD                 ; CHESSENG.BIN from the disk to 0100h (BDOS, in two chunks)
        PHASE   2
        call    TDRAW                   ; the title, while the engine starts and the KPK files load
        PHASE   3
        call    SEGPRE                  ; DOS2's mapper segments, while the BIOS is in page 0
        call    TAKEOVR                 ; RAM in pages 0 and 1, our interrupt at 0038h
        PHASE   4
        ld      a,(ENGOK)
        or      a
        call    nz,ENGSTART             ; ENG_INIT: tables, mapper, the program's page-2 segment
        PHASE   5
        ld      a,(ENGOK)
        or      a
        jr      z,.nodl
        ld      a,S_STARTLD             ; the status in the title's language line
        call    TNOTE
        PHASE   7
        IF XAVERIV
        ld      hl,DLVRAM               ; the loader from VRAM into the text line buffer, where it runs
        ld      de,DLCODE
        ld      bc,DLLEN
        call    VGET
        ENDIF
        call    DATLOAD                 ; the KPK bitbase and the book into the engine's segments
        PHASE   8
        call    TLANG                   ; the language line again
.nodl:
        IF XAVERIV
        ld      hl,AVVRAM               ; avg.asm's code from VRAM to its place in page 3: DATLOAD was the last
        ld      de,AVCODE               ; to read files through C000h-CFFFh
        ld      bc,AVLEN
        call    VGET
        ELSEIF AVGLV
        ld      hl,AVVRAM               ; avg.asm's code from VRAM to its place in page 3: DATLOAD was the last
        call    VRADDR                  ; to read files through C000h-CFFFh
        ld      hl,AVCODE
.av:    in      a,(VDPD)                ; the whole gap, up to the variables at D000h
        ld      (hl),a
        inc     hl
        bit     4,h
        jr      z,.av
        ENDIF
        PHASE   6
        di                              ; the title under the BIOS's interrupt (ROM in pages
        call    ROMIN                   ; 0 and 1 again, the engine's RAM switched away
        ei                              ; meanwhile): the disk motor stops during its >= 3 s
        call    TITLEW                  ; the title's wait, language (keys from here)
        di
        call    RAMIN
        call    KQSCAN                  ; a key still held from the title (its RETURN) is
        ei                              ; no new press in the game; keys queued before the
        call    KQFLUSH                 ; title are no moves
        call    GAMEINI                 ; engine and game state
        call    FULLDRW                 ; the whole game screen (keys typed since TAKEOVR
        IFDEF   THTEST                  ; debug: the thinking line once with depth THTEST
        ld      a,S_THINKING            ; and d7-d5 (a 2-digit depth is rare in a game)
        ld      (STATID),a
        call    DRAWSTAT
        ld      ix,THTB
        call    CBTHINK
        ENDIF
        jp      MAINLP                  ; stay queued: ISR0K)
        IFDEF   THTEST
THTB:   DS      RESLEN
        ORG     THTB + R_BEST
        DB      63h, 43h
        ORG     THTB + R_DEPTH
        DB      THTEST
        ORG     THTB + RESLEN
        ENDIF

        INCLUDE "sys.asm"
        INCLUDE "vdp.asm"
        INCLUDE "text.asm"
        INCLUDE "board.asm"
        INCLUDE "input.asm"
        INCLUDE "engapi.asm"
        INCLUDE "game.asm"
        INCLUDE "panel.asm"
        INCLUDE "title.asm"
        INCLUDE "menu.asm"
        INCLUDE "stats.asm"
        INCLUDE "glide.asm"
        INCLUDE "disk.asm"
        INCLUDE "save.asm"
        IF !XAVERIV
        INCLUDE "datload.asm"
        ENDIF

; ---- resident data ----
        INCLUDE "gen/palette.inc"
        INCLUDE "gen/font.inc"
        ALIGN   16                      ; DBLN (the first table) is read by OR (text.asm TGLYPH)
        INCLUDE "gen/tables.inc"
        ASSERT  (DBLN & 0Fh) = 0
; The limit: with the average levels the resident part ends at C000h exactly. 8 bytes are left in front of the ALIGN
; above and none behind it; a longer addition needs space first. The build fails on the two ASSERTs.
RESEND:
        ASSERT  RESEND <= GAMEBUF, "the resident part reaches the game buffers"
        ASSERT  RESEND <= DKBUF, "the resident part reaches the disk buffer"

; ---- init-only data: used once at start (ATLAS), then the space is free ----
        INCLUDE "gen/pieces.inc"
        INCLUDE "init.asm"              ; start-up code that runs before STRLOAD
        IF AVGLV
        INCLUDE "avg.asm"               ; the average-time levels (VDPINIT puts the code into VRAM)
        ENDIF
        INCLUDE "fshim.asm"             ; the cartridge's and CHESS.BIN's file shim (SYSINIT copies it to page 3)
PIECEND:
PEND:
        ASSERT  PIECEND <= LOADMAX, "the piece shapes reach the program's variables (ATLAS runs after SYSINIT)"
        ASSERT  E_API_TAB = A_INIT, "the engine's jump table is not at 0100h"
        ASSERT  E_CODEEND <= 4000h, "the engine program reaches page 1 (its RAM)"
        ASSERT  E_FILEEND <= 4000h, "the engine file reaches page 1 (its RAM)"
        ASSERT  DKBUF + DKBSZ <= TBEND, "the disk buffer is the text line buffer"

        SAVEBIN OUT_MSX, BHEAD, PEND - BHEAD

; ---- CHESSSTR.BIN: the language tables, assembled for their VRAM address (GETSTR
; reads them there, so their labels are VRAM addresses); STRLOAD copies the file
; to VRAM at start. Assembled into the device's memory after the program's file
; was saved (they share no bytes of the files).
        ORG     STRVRAM
STRSRC:
        INCLUDE "gen/strings.inc"
STRSRCE:
        ASSERT  STRSRCE - STRSRC <= 0F000h - STRVRAM, "the language tables reach the sprite patterns"
        ASSERT  STRSRCE - STRSRC <= 2 * ENGCHK, "STRLOAD reads at most two chunks"
        SAVEBIN OUT_STR, STRSRC, STRSRCE - STRSRC

; ---- CHESSSTK.BIN: the same with the Japanese table in the program's own
; half-width kana (tools/strings_kana.py), loaded instead when no Kanji ROM
; answers (a Japanese MSX2 without one, such as the exhibit's NMS 8245 in its
; Japanese setting). Its LANGTAB and KANAF sit at the same VRAM addresses.
        ORG     STRVRAM
STKSRC:
        INCLUDE "gen/strings-k.inc"
STKSRCE:
        ASSERT  K_LANGTAB = LANGTAB && K_KANAF = KANAF, "the kana file's tables moved"
        ASSERT  STKSRCE - STKSRC <= 0F000h - STRVRAM, "the kana language tables reach the sprite patterns"
        ASSERT  STKSRCE - STKSRC <= 2 * ENGCHK, "STRLOAD reads at most two chunks"
        SAVEBIN OUT_STK, STKSRC, STKSRCE - STKSRC

        IFDEF   CART
; ---- the cartridge's bank 0 (cart.asm), assembled for 4000h, where no file of the
; program has bytes; tools/mkrom.py puts the other banks behind it ----
        INCLUDE "cart.asm"
        SAVEBIN "../build/cart/BANK0.BIN", 4000h, CBANK
        ENDIF

        IFDEF   BINARC
; ---- CHESS.BIN: the BLOAD part (the header and the program), then the members in
; this order, each where the one before ends (tools/mkbin.py packs them and checks
; these offsets against the file it writes) ----
A_STR   EQU 7 + PEND - PSTART
A_STK   EQU A_STR + STRSRCE - STRSRC
A_ENG   EQU A_STK + STKSRCE - STKSRC
A_KPKA  EQU A_ENG + E_FILEEND - E_API_TAB
A_KPKD  EQU A_KPKA + KPKLENA
A_BOOK  EQU A_KPKD + KPKLEND
        IF XAVERIV
A_TAB   EQU A_BOOK + BOOKLEN
        IF XNET
A_NENG  EQU A_TAB + TABLEN
A_NETA  EQU A_NENG + NENGLEN
A_NETB  EQU A_NETA + NETALEN
A_NETR  EQU A_NETB + NETBLEN
A_END   EQU A_NETR + NETRLEN
        ELSE
A_END   EQU A_TAB + TABLEN
        ENDIF
        ELSE
A_END   EQU A_BOOK + BOOKLEN
        ENDIF
        ENDIF
