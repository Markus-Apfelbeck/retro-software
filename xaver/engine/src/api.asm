;==============================================================================
; api.asm - the engine's interface to the program around it
;
; Purpose. Fifteen entry points behind the jump table at 0100h (core.asm):
; start-up, positions, moves, the search, the game state, the data files. The
; program (CHESSMSX.BIN) knows nothing else of the engine: no symbol, no
; address. The interface was proposed by the program's side on 10 Dec 2026
; and accepted with precisions; entries were appended twice since (ENG_BOARD,
; ENG_DATA), and none was ever moved. The test harness drives the engine by
; its internal symbols instead; nothing here runs in the node-identity tests
; (APIF = 0, NBUDG = 0 there), so those stay as they were.
;
; Memory contract.
;   - The engine owns 0100h-7FFFh and its stack (STKTOP 7F00h down to 7B00h,
;     1 KB, switched by ENG_THINK). The search's measured low-water mark is
;     222 bytes at ply 16 (11 Dec 2026), about 14 bytes a ply, so MAXPLY 40
;     bounds it near 580 bytes. The program's interrupt handler and the
;     iteration callback run on that stack too; together they may use at most
;     256 bytes of it (the callback was measured at 20-24 bytes on the
;     exhibit's machines).
;   - The interrupt handler must not use page 2 while ENG_INIT or ENG_THINK
;     runs (a table segment is mapped there with interrupts on; the callback
;     gets the program's segment back), and the caller's stack must not be in
;     page 2 (ENG_INIT clears the table there).
;
; Mapper segments. ENG_INIT takes up to 28 segments of 16 KB. With ENG_INIT B
; bit 2 the caller supplies them (HL = the list, C = the count): a program
; with the MSX-DOS2 mapper routines allocates user segments with ALL_SEG
; itself, while the BIOS is in page 0 [1]. Without bit 2, a size probe takes
; the segments from 4 up (Disk BASIC keeps its 64 KB in segments 0-3). The
; list is ESEGL (ESEGN entries); the table takes the first ETTN (a power of
; two, at most 16), the rest is for the bitbase and the book. A table segment
; is in page 2 only inside ENG_THINK; the program's page-2 segment (ENG_INIT's
; D) is put back before the iteration callback and before ENG_THINK returns.
; With no segment (a 64 KB machine) the table is off (TTOFF) and page 2 is
; never touched.
;
; The rule against BIOS calls (11 Dec 2026). The first exhibit run crashed in
; ENG_INIT's EXTBIO call on a Panasonic FS-A1ST: the hook at FFCAh is RST 30h,
; an inter-slot call, and ENG_INIT runs with RAM in page 0, where 0030h is not
; the BIOS's. The engine has never called EXTBIO or any BIOS or RST entry
; since; the program allocates the segments and hands over the list.
;
; [1] ASCII Corporation, MSX-DOS 2 Program Interface Specification, the
;     chapter "Mapper Support Routines" (the extended BIOS, device 4).
;==============================================================================

;------------------------------------------------------------------------------
; XLEGAL .. XSTATE, XYKEEP (2026.2): the entries that reach MAKE
; keep IX and IY for the caller.
;
; Why: since then MAKE holds the move's flag, mover, victim and victim square
; in IXL, IXH, IYH and IYL (the R800 pays 4 cycles and a data wait for each
; LD A,(nn) it replaces; the Z80 13 T against 8), and SEE has used IX and IY
; since it came (2026.1). Before 2026.2 only the entries that never reached SEE kept IX
; and IY, and ENG_THINK did not: the harness's api test checks every entry now.
; The MSX BIOS's inter-slot calls take IX and IY as arguments, so a UI may
; well keep values there between engine calls.
;
; How: each entry is "call XYKEEP" followed by the jump to its body. XYKEEP
; swaps the caller's IX with the address of that jump, saves IY, and enters
; the body with XYBACK as its return address; XYBACK restores both. No other
; register and no flag is touched (the bodies return results in A, BC, HL
; and the carry). Cost: about 120 T per API call, never per node.
; In:       the body's registers.  Out: the body's registers and flags.
; Clobbers: what the body clobbers, except IX and IY.
;------------------------------------------------------------------------------
XLEGAL: call    XYKEEP
        jp      ENG_LEGAL
XPLAY:  call    XYKEEP
        jp      ENG_PLAY
XTAKE:  call    XYKEEP
        jp      ENG_TAKEBACK
XTHINK: call    XYKEEP
        jp      ENG_THINK
XSTATE: call    XYKEEP
        jp      ENG_STATE
XYKEEP: ex      (sp),ix                 ; IX = the jump to the body, (SP) = the caller's IX
        push    iy
        ld      iy,XYBACK
        push    iy
        jp      (ix)
XYBACK: pop     iy
        pop     ix
        ret

;------------------------------------------------------------------------------
; ENG_INIT (0100h) - start the engine; call once
;
;   In:   A = the frame rate (50 or 60).
;         B = flags: bit 0 R800 paths allowed (none exist in 2026.2); bit 1
;             keep page 2: the engine never maps a segment there (for a
;             program whose page 2 is not in the mapper's slot), the table
;             is off, no segment is taken, B = 0 on return; bit 2 the
;             caller's segments: HL = their list, C = the count, taken as
;             given up to 28, no probe.
;         D = the program's page-2 segment (ignored with bit 1).
;   Out:  HL = the name string (00h-terminated), C = the first segment the
;         engine took, B = how many (0: none, the table off), DE = the list
;         of the engine's segments (ESEGL, B bytes: with the DOS2 routines
;         they need not be consecutive). The start position is set.
;   Clobbers: AF, BC, DE, HL, AF', BC', DE', HL'.
;   Cycles:   measured on 11 Dec 2026 (harness, Z80 T-states, frames at 60
;             Hz): 2,834,392 (47.5) with 8 segments (a 2-segment table),
;             3,499,281 (58.7) with 32 (a 16-segment table); 2,738,956 (45.9)
;             of that is the other tables, the rest the table clear.
;------------------------------------------------------------------------------
        FINIBEG 0
        RUNONCE 0BCBDh
ENG_INIT:
        ld      (AFRATE),a
        ld      a,b
        ld      (AFLAGS),a
        ld      (APTMP),hl              ; bit 2: the caller's list and count
        ld      a,c
        ld      (APTMP+2),a
        ld      a,d
        ld      (UISEG),a
        xor     a                       ; the API cells (the engine's RAM is not zeroed on a real MSX)
        ld      (APIF),a
        ld      (PVN),a
        ld      (ESEGN),a
        ld      (KPKOK),a
        ld      (KPKON),a
        IF !(FRTB && MACH = 0)
        ld      (BKLD),a
        ENDIF
        IF FQS0
        ld      (QSTG),a                ; (else the first legal moves could lack the captures)
        ENDIF
        ld      h,a
        ld      l,a
        IF FRTB && MACH = 0
        ASSERT  BKLD = RTSEG + 1
        ld      (RTSEG),hl              ; and BKLD
        ENDIF
        ld      (CBADR),hl
        ld      (NBUDG),hl
        ld      (TIMER),hl
        IF !FINI                        ; (the 48K has no segments: its program sets bit 1)
        ld      a,(AFLAGS)              ; bit 1, keep page 2: no segment at all
        and     2
        call    z,SEGALL                ; ESEGL/ESEGN
        ENDIF
        call    SEGDIV                  ; TTOFF, TTSM, TTJM, ETTN
        IF FONCE
        jp      ENGINB
        ENDIF
        RUNSEND 0BD00h
        RUNONCE 0B73Bh
ENGINB:
        IF MACH = 1 && ZXTT
        xor     a                       ; ZXTT: the flat table at WIN (TTSM = TTJM = 0, left so by SEGDIV)
        ld      (TTOFF),a
        IF FTT2T = 2
        ld      a,10h
        ld      (TTJM),a
        ENDIF
        ENDIF
        call    INITT                   ; (clears the table's segments)
        call    NEWPOS
        IF !FINI
        ld      a,(AFLAGS)
        and     2
        call    z,UIMAP0
        ENDIF
        ld      a,(ESEGN)
        ld      b,a
        ld      a,(ESEGL)
        ld      c,a
        ld      de,ESEGL
        ld      hl,ANAME
        ret
        FINIEND 0
ENGINE:
        RUNSEND 0B780h
        IFDEF TESTN
        IF TESTN > 9
ANAME:  DB      "Xaver test ", '0' + TESTN / 10, '0' + TESTN % 10, 0
        ELSE
ANAME:  DB      "Xaver test ", '0' + TESTN, 0   ; an engine without a released name carries a number
        ENDIF
        ELSE
        IF FNET = 2 && MACH != 0        ; (the MSX's engine with the network was released under the name below)
ANAME:  DB      "Xaver V", 0                    ; the network's engine
        IFDEF ANPAD
        DS      ANPAD                   ; the room of the test number, so that the code behind it stays where it was tested
        ENDIF
        ELSE
        IF FMU && FTP && FPP && FHM && FQSC && FHIST && TUSE && FASP && (TUNED = 11) && TTBNDFIX && (TTFW = 2) && TTBUMP && FSEE && (EPK1V = 16) && (EPK2V = 8) && FNULL
        IF (PSTV = 2) && FPPK && (PEND = 3) && FPPC && FTHR && !FLMP && !FQTT && (!FSEEO || (FAKK && FSEG && FCKD && (FAVD || MACH) && (FKPS || MACH)))
        IF FPPX && FPPF && FPPL && FPPS && FKEV && FEVI && FMK1 && FGCU && FGCJ && FSEU && F88 && FATK && FTHV && FEVF && FOVL
        IF FSEEO
        IF FF50 && FDEAD && FMVG
ANAME:  DB      "Xaver IV", 0                   ; XV 5: Xaver III.1 with the draw and material corrections (#4519 to #4521)
        ELSEIF FPVS
ANAME:  DB      "Xaver III.2", 0                ; Xaver III.1 with null windows for the later root moves (FPVS 3, FRSTP 1)
        ELSE
ANAME:  DB      "Xaver III.1", 0                ; 2026.6: Xaver III with FSPD2, the losing captures late, the avoid list and FKPS (the ZX
                                                ; Spectrum's builds without the avoid list: no room for it)
        ENDIF
        ELSE
ANAME:  DB      "Xaver III", 0                  ; 2026.5: Xaver II's search and evaluation with every speed option and the overlay layout
        ENDIF
        ELSE
        IF !FSEEO
ANAME:  DB      "Xaver II", 0                   ; 2026.4: Xaver 1 with the king-side shield, the passers' king terms and pawn endings, and FTHR
        ELSE
ANAME:  DB      "Xaver dev", 0                  ; Xaver II's options with Xaver III.1's search ones but not Xaver III's speed
        ENDIF
        ENDIF
        ELSE
        IF !PSTV && !FPPK && !PEND && !FTHR && !FLMP && !FQTT && !FSEEO
ANAME:  DB      "Xaver 1", 0                    ; Xaver, the Z80/R800 engine line, derived from CalcSim Chess C64's LEO line: LEO IV+, the null move and the soft stop
        ELSE
ANAME:  DB      "Xaver dev", 0                  ; Xaver 1's base with another choice of the Xaver II options
        ENDIF
        ENDIF
        ELSE
        IF FMU && FTP && FPP && FHM && FQSC && FHIST && TUSE && FASP && (TUNED = 11) && TTBNDFIX && (TTFW = 2) && TTBUMP && FSEE && (EPK1V = 16) && (EPK2V = 8)
ANAME:  DB      "CHESSMSX-2026 LEO IV+", 0      ; 2026.1: LEO IV + SEE + mop (renamed Xaver from 2026.2)
        ELSE
        IF FMU && FTP && FPP && FHM && FQSC && FHIST && TUSE && FASP && (TUNED = 11) && !TTBNDFIX && !FSEE && (EPK1V = 4)
ANAME:  DB      "CHESSMSX-2026 LEO III", 0      ; the whole LEO III set
        ELSE
ANAME:  DB      "CHESSMSX-2026 C5", 0           ; any other feature set
        ENDIF
        ENDIF
        ENDIF
        ENDIF
        ENDIF                           ; TESTN

; UIMAP0 - the program's segment back in page 2 (interrupts on). Clobbers A.
        IF !FNUM
UIMAP0: ld      a,(UISEG)
        di
        SEGOUT
        ei
        ret
        ENDIF

;------------------------------------------------------------------------------
; SEGALL - the engine's segments into ESEGL, ESEGN = their count (at most
; ESEGMX). ENG_INIT B bit 2: the caller's list (APTMP = its address, APTMP+2
; = the count), copied. Else the probe (MAPPRB): segments 4 .. n-1. No EXTBIO
; (see the header). Clobbers AF, BC, DE, HL.
;------------------------------------------------------------------------------
        IF !FINI
        RUNONCE 0B9D8h
SEGALL:
        IF !FNOD
        ld      a,(AFLAGS)
        and     4
        jr      z,.probe
        ENDIF
        ld      a,(APTMP+2)             ; the caller's count, at most ESEGMX
        or      a
        ret     z
        cp      ESEGMX
        jr      c,.c1
        ld      a,ESEGMX
.c1:    ld      (ESEGN),a
        ld      c,a
        ld      b,0
        ld      hl,(APTMP)
        ld      de,ESEGL
        ldir
        ret
        IF !FNOD
.probe: call    MAPPRB                  ; A = segments (4 .. 128; 0 = 256)
        sub     4                       ; 4 .. n-1 (n = 256: 252)
        ret     z                       ; 64 KB: none
        cp      ESEGMX
        jr      c,.p1
        ld      a,ESEGMX
.p1:    ld      (ESEGN),a
        ld      b,a
        ld      hl,ESEGL
        ld      a,4
.p2:    ld      (hl),a
        inc     hl
        inc     a
        djnz    .p2
        ret
        ENDIF
        ENDIF                           ; !FINI
        RUNSEND 0BA00h

;------------------------------------------------------------------------------
; SEGDIV: the table's share of ESEGL. Kept for the others: 4 segments (KPK x
; 2, book, pawn hash, in that order after the table's) from 8 segments up,
; else 2 (KPK x 2 on a 128 KB MSX2), none below 3. The table: the largest power of two in what is
; left, at most 16 (TTSM = count - 1, TTJM = 30h: four sub-tables a segment);
; none: TTOFF = 1 (TTSM = TTJM = 0).
;   128 KB MSX2 (4 free):  table 2 segments ( 4,096 entries), 2 others
;   256 KB turbo R (12):   table 8 segments (16,384 entries), 4 others
;   512 KB turbo R (28):   table 16 segments (32,768 entries), 12 others
; With FSEGB 3 are kept from 4 to 7 free segments, the third for FRTB's sets
; (ENG_DATA id 4): 4 free: table 1, 3 others; 6: table 2, not 4; 5 and 7 as
; before, where rounding the table down had left three already.
; FNET: 3 are kept up to 6, the network's (rows of sums 0-15, of sums 16-31, the
; routine with the book), and from 7 up 5, the bitbase behind them: 4 free: table
; 1 and no bitbase; 12: table 4; 28: table 16.
;------------------------------------------------------------------------------
        FINIBEG 1
        RUNONCE 0B048h
SEGDIV: xor     a
        ld      (TTSM),a
        ld      (TTJM),a
        ld      (ETTN),a
        inc     a
        ld      (TTOFF),a
        ld      a,(ESEGN)
        IF FNET && MACH = 0
        cp      7
        jr      c,.v1
        sub     2
.v1:    sub     3
        jr      nc,.v2
        xor     a
        ELSE
        IF FSEGB
        cp      3
        jr      c,.v2
        cp      4
        ccf
        sbc     a,2                     ; 3: 2 kept, 4 up: 3
        cp      5
        ccf
        sbc     a,0                     ; 8 up (5 left): 4
        ELSE
        cp      8
        jr      c,.v1
        sub     4
        jr      .v2
.v1:    cp      3
        jr      c,.v2
        sub     2
        ENDIF
        ENDIF
.v2:    or      a
        ret     z                       ; no segment: no table
        IF (NZONES = 2) && FONCE
        ld      a,1                     ; one bank: the second is the network's (TTSM stays 0)
        ld      (ETTN),a
        ld      a,30h
        ld      (TTJM),a
        xor     a
        ld      (TTOFF),a
        ret
        ELSE
        IF NZONES = 2
        ld      a,1                     ; the second bank is the network's
        ENDIF
        ld      b,16                    ; the largest power of two <= A, <= 16
.v3:    cp      b
        jr      nc,.v4
        srl     b
        jr      .v3
.v4:    ld      a,b
        ld      (ETTN),a
        dec     a
        ld      (TTSM),a
        ld      a,30h
        ld      (TTJM),a
        xor     a
        ld      (TTOFF),a
        ret
        ENDIF
        FINIEND 1
        RUNSEND 0B084h

;------------------------------------------------------------------------------
; ENG_DATA (0127h) - the data files the program loads into the engine's
; segments
;
;   In:   A = the file: 1 kpk-a.bin, 2 kpk-d.bin (12,288 bytes each, from
;         tools/kpkgen.py); 3 book.bin (at most 4,096 bytes); with FRTB
;         4 the table sets (8,960 bytes, tools/rtimage.py; made for one
;         engine build, never to be mixed).
;         B = 0 (ask): CY = the engine holds no segment for it; else A = the
;         segment and HL = the load address (8000h for the bitbase files,
;         B000h for the book). The program maps the segment into page 2,
;         loads the file at HL and puts its own segment back.
;         B = 1 (loaded): the file is in place; the bitbase is used from the
;         next ENG_THINK once both halves are loaded, the book from the next
;         ENG_THINK at once; for the book CY = its header is wrong (not used).
;   Segments: the two after the table's (ESEGL[ETTN], ESEGL[ETTN + 1]), when
;   the engine holds them; the book shares the second with kpk-d.bin (B000h-
;   BFFFh, after kpk-d's 8000h-AFFFh), so either may be loaded first, and a
;   128 KB MSX2 (four free segments: table 2, bitbase 2) has the book too.
;   With keep page 2 (ENG_INIT B bit 1) there are none. The table sets take
;   the third one whole; a mapper of 128 KB has none left, and the engine
;   then plays the plain set.
;   FNET: 5, 6 the network's rows (nets/, 16,384 bytes each), 7 its routine
;   (xnet.asm), all three at 8000h, in the three segments after the table's;
;   when 7 is reported, C = the segment of the engine's own RAM in page 1. The
;   engine has no other evaluation: ENG_THINK only after all three. The book
;   is in the routine's segment, the bitbase in the two after it; id 4 is
;   refused.
;   Clobbers: AF, C, DE, HL.
;------------------------------------------------------------------------------
        IF !FNOD
ENG_DATA:
        cp      3
        jr      z,BKDATA
        dec     a
        cp      2
        IF FNET = 2 && MACH = 0
        jp      nc,NDATA                ; ids 5 to 7 (netev.asm)
        ELSE
        IF FRTB && MACH = 0
        jp      nc,RTDATA               ; id 4, the table sets (cold.asm)
        ELSE
        ccf
        ret     c                       ; not a file of this engine
        ENDIF
        ENDIF
        IF FNET = 2 && MACH = 0
        add     a,3                     ; behind the network's
        ld      c,a
        call    SEGIX
        dec     c
        dec     c
        dec     c
        ELSE
        ld      c,a                     ; C = 0 / 1
        call    SEGIX                   ; CY: not held; A = the segment
        ENDIF
        ret     c
        inc     b
        dec     b
        jr      nz,.loaded
        ld      e,a
        ld      a,c
        add     a,KPKSA & 0FFh
        ld      l,a
        ld      h,KPKSA >> 8
        ld      (hl),e                  ; KPKSA / KPKSD
        ld      a,e
        ld      hl,WIN                  ; the load address
        or      a
        ret
.loaded:
        inc     c                       ; bit 0 or bit 1
        ld      a,(KPKOK)
        or      c
        ld      (KPKOK),a
        or      a
        ret

;------------------------------------------------------------------------------
; BKDATA - ENG_DATA id 3, the book (book.asm). Its segment is the second
; bitbase segment, ESEGL[ETTN + 1]; B = 0 gives A = it, HL = BKBASE and takes
; the book out of use until B = 1 reports it loaded; B = 1 checks the header's
; "FBK2" (the segment mapped under DI, the program's put back) and sets BKLD.
;------------------------------------------------------------------------------
BKDATA:
        IF FNET = 2 && MACH = 0
        ld      c,2
        ELSE
        ld      c,1
        ENDIF
        call    SEGIX                   ; CY: not held
        ret     c
        ld      (BKSEG),a
        ld      c,a                     ; C = the segment
        xor     a
        ld      (BKLD),a                ; out of use until checked
        or      b
        jr      nz,.chk
        ld      a,c                     ; ask: A = the segment, HL = the address
        ld      hl,BKBASE
        or      a
        ret
.chk:   ld      a,c
        di
        SEGOUT
        ld      hl,(BKBASE)             ; "FB"
        ld      de,(BKBASE+2)           ; "K2"
        ld      a,(UISEG)
        SEGOUT
        ei
        ld      bc,'B' * 256 + 'F'      ; "FB", then "K2", as two words (2026.2's size pass)
        or      a
        sbc     hl,bc
        jr      nz,.bad
        ld      hl,'2' * 256 + 'K'
        sbc     hl,de                   ; (NC from the equal words above)
        jr      nz,.bad
        ld      a,1
        ld      (BKLD),a
        or      a                       ; NC
        ret
.bad:   scf
        ret

; SEGIX (2026.2's size pass, which freed 100 bytes of cold code for the null move): A = ESEGL[ETTN + C] with NC; CY when the engine does not hold
; that index (>= ESEGN). Clobbers HL.
SEGIX:  ld      a,(ETTN)
        add     a,c
        ld      hl,ESEGN
        cp      (hl)
        ccf
        ret     c
        add     a,ESEGL & 0FFh          ; (ESEGL + ESEGMX in one page: no carry)
        ld      l,a
        ld      h,ESEGL >> 8
        ld      a,(hl)
        ret
        ASSERT  ((ESEGL + ESEGMX) >> 8) == (ESEGL >> 8) && (KPKSA & 0FFh) < 0FFh

;------------------------------------------------------------------------------
; MAPPRB - A = the mapper's segment count (4, 8, ..., 128; 0 = 256)
;
; Page 2 is used for the probe, under DI: segment 0's first byte is saved, a
; marker is written to segment k (k = 4, 8, ...) and segment 0 checked for it
; (k aliases 0: k is the size). Segment 0's byte and the program's page-2
; segment are put back. Clobbers AF, B, E.
;------------------------------------------------------------------------------
MAPPRB: di
        xor     a
        SEGOUT
        ld      a,(WIN)
        ld      e,a                     ; E = segment 0's byte
        ld      b,4
.p1:    xor     a
        SEGOUT
        ld      a,0AAh
        ld      (WIN),a
        ld      a,b
        SEGOUT
        ld      a,55h
        ld      (WIN),a
        xor     a
        SEGOUT
        ld      a,(WIN)
        cp      55h
        jr      z,.p2                   ; k aliases segment 0
        ld      a,b
        add     a,a
        ld      b,a
        jr      nz,.p1                  ; (k = 256: B = 0)
.p2:    ld      a,e
        ld      (WIN),a
        ld      a,(UISEG)
        SEGOUT
        ei
        ld      a,b
        ret

        ENDIF                           ; FNOD
        IF FASK && MACH = 1
        ASKBB                           ; (ask.asm; on the 128K in genc.asm's gap)
        ENDIF

;------------------------------------------------------------------------------
; ENG_NEW (0103h) - the start position, a new game record.
; ENG_SETFEN (0106h) - HL = a FEN (00h-terminated, at most 120 characters).
;   CY = refused (the start position is set). With FHM the half-move clock is
;   read from the FEN.
;   Clobbers: AF, BC, DE, HL, BC', DE', HL'.
;------------------------------------------------------------------------------
ENG_NEW EQU NEWPOS                      ; (since the null move's port: the table jumps there directly)
ENG_SETFEN:
        ld      de,INBUF+1              ; FENCMD reads from INBUF+1 (the harness's "F" at INBUF
        ld      b,120                   ; is not read)
.s1:    ld      a,(hl)
        or      a
        jr      z,.s2
        ld      (de),a
        inc     hl
        inc     de
        djnz    .s1
.s2:    ld      a,13
        ld      (de),a
        jp      FENCMD                  ; returns through H0072 (NC) or H012C (CY)

;------------------------------------------------------------------------------
; ENG_LEGAL (0109h) - the legal moves
;   Out:  HL = the first entry (from, to, flag, -), BC = the count. Flag as
;         GENLEG: bits 0-2 promotion type, 20h double step, 40h castling,
;         80h e.p.
;   Clobbers: AF, BC, DE, HL, AF', BC', DE', HL'.
;------------------------------------------------------------------------------
; (moved into GCT's ALIGN gap for the null move's code room; back here since GENQ took the gap)
ENG_LEGAL:
        call    GENLEG
        ld      hl,(MVHI)
        ld      de,MVSTK
        or      a
        sbc     hl,de
        srl     h
        rr      l
        srl     h
        rr      l
        ld      b,h
        ld      c,l
        ld      hl,MVSTK
        ret

;------------------------------------------------------------------------------
; ENG_PLAY (010Ch) - play a game move
;   In:   B = from, C = to (0x88), D = the promotion type (2 N, 5 B, 6 R, 7 Q;
;         0 = queen).
;   Out:  CY = illegal (or the game record is full); else the move is played
;         as a game move: the game record, the keys, the half-move clock.
;   Clobbers: AF, BC, DE, HL, AF', BC', DE', HL'.
;------------------------------------------------------------------------------
        MACRO   ENGPLAYB                 ; (ENG_PLAY's body: assembled here, or with FCOLD in cold.asm)
        ld      a,d
        or      a
        jr      nz,.p0
        ld      a,7                     ; 0 = queen: the usual answer when the program does not ask
.p0:    ld      (APTMP),a
        push    bc
        call    ENG_LEGAL               ; the move must be in the engine's own legal list: the
        pop     de                      ; engine never trusts the program's idea of legality
.p1:    ld      a,b
        or      c
        scf
        ret     z                       ; not in the list: illegal
        ld      a,(hl)
        cp      d
        jr      nz,.p2
        inc     l
        ld      a,(hl)
        cp      e
        jr      nz,.p3
        inc     l
        ld      a,(hl)                  ; a promotion: the type asked for
        dec     l
        dec     l
        and     7
        jr      z,.ok
        push    hl
        ld      hl,APTMP
        cp      (hl)
        pop     hl
        jr      z,.ok
        jr      .p2
.p3:    dec     l
.p2:    inc     hl
        inc     hl
        inc     hl
        inc     hl
        dec     bc
        jr      .p1
.ok:    ld      de,(NPLY)               ; room in the game record?
        push    hl
        ld      hl,MAXNP - 1
        or      a
        sbc     hl,de
        pop     hl
        ret     c
        IF N48Z                         ; the record is the program's (RECMV)
        call    MAKEC
        ld      hl,UNDO0
        ld      (UNDOP),hl
        ELSE
        push    hl
        call    MAKEC
        ld      hl,UNDO0                ; a game move is final: undo records are only for the
        ld      (UNDOP),hl              ; search, so the stack starts empty again
        ld      hl,(NPLY)               ; GAME[NPLY] = from, to, flag
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,de
        ld      de,GAME
        add     hl,de
        ex      de,hl
        pop     hl
        ldi
        ldi
        ldi
        ENDIF
        ld      hl,(NPLY)
        inc     hl
        ld      (NPLY),hl
        call    KEYREC                  ; both keys for the repetition tests (game and search)
        or      a
        ret
        ENDM
        IF !FCOLD
ENG_PLAY: ENGPLAYB
        ENDIF
;------------------------------------------------------------------------------
; ENG_TAKEBACK (010Fh) - undo the last game move
;   Out:  CY = nothing to take back; else the game's start position is
;         restored and the record replayed, score and key rebuilt.
;   Clobbers: AF, BC, DE, HL, AF', BC', DE', HL'.
;------------------------------------------------------------------------------
ENG_TAKEBACK:
        ld      hl,(NPLY)
        ld      a,h
        or      l
        scf
        ret     z
        dec     hl
        ld      (NPLY),hl
        call    SNAPLD                  ; the game's start position, then every move but the last
        ld      bc,(NPLY)               ; again: no undo history needs to survive between moves
        ld      hl,GAME
.t1:    ld      a,b
        or      c
        jr      z,.t2
        push    bc
        IF N48Z
        call    RECMV
        ELSE
        push    hl
        call    MAKEC
        ld      hl,UNDO0
        ld      (UNDOP),hl
        pop     hl
        inc     hl
        inc     hl
        inc     hl
        ENDIF
        pop     bc
        dec     bc
        jr      .t1
.t2:    call    CALCSC                  ; the score and the key from scratch
        or      a
        ret

;------------------------------------------------------------------------------
; ENG_THINK (0112h) - search and choose a move. The side to move must have a
; legal move: no caller may ask in a finished game. Without FNLM the search
; then runs over the bytes behind the empty list; with FNLM the result is kind
; 3, the move 0, 0, and a score that means nothing (calcsim 4621).
;   In:   HL = the time budget (ticks of the program's interrupt), DE = a node
;         budget or 0, A = flags (bit 0 infinite: no time limit; bit 1 no
;         book randomness).
;   Out:  HL = the result block (ENG_RESULT). The PV always starts with the
;         returned move (see RLAST below).
;   Runs on the engine's stack, with the table's segment in page 2.
;   Clobbers: AF, BC, DE, HL, IX, IY, AF', BC', DE', HL'.
;------------------------------------------------------------------------------
ENG_THINK:
        ld      (ATHFL),a
        IF FSOFT
        ld      (ASOFT),bc              ; (read only with bit 2)
        ld      bc,0FFh                 ; APREV: none yet, so the first
        ld      (APREV),bc              ; iteration counts as unstable; APSC 0
        ld      c,b
        ld      (APSC),bc
        ENDIF
        rra
        jr      nc,.t0
        ld      hl,7FFFh                ; infinite: the largest budget
.t0:    ld      (MODE),hl
        IF FLATE
        call    LATES                   ; (ask.asm)
        ENDIF
        ld      (NBUDG),de
        ld      (ETSP),sp
        ld      sp,STKTOP
        xor     a
        ld      (PVN),a
        inc     a
        ld      (APIF),a
        IF !FINI
        call    TTMAP
        ENDIF
        call    THINK
        ld      a,(RLAST)               ; a cut-short iteration chose another best move (IDAB):
        or      a                       ; walk its PV, so that the PV starts with the move returned
        call    nz,PVWALK               ; (found on 11 Dec 2026: best d2d4 was shown with a PV e2e4 ...)
        IF !FINI
        call    UIMAP
        ENDIF
        call    APIRES
        xor     a
        ld      (APIF),a
        ld      sp,(ETSP)
        ld      hl,RESBLK
        ret

; TTMAP / UIMAP - the table's segment, or the program's, in page 2. Clobbers AF.
        IF !FINI                        ; (no segments: both only return)
TTMAP:
        IF MACH = 2
        ret                             ; MACH 2: the engine's RAM stays in; TTFIND pages each probe's bank
        ENDIF
        IF !(MACH = 2 && FNOD)
        ld      a,(TTOFF)               ; (TTFIND maps the segment of each
        or      a                       ; probe; this only takes the program's
        ret     nz                      ; segment out of page 2)
        ld      a,(ESEGL)
        SEGOUT
        ret
        ENDIF
; UIMAP: the program's segment (UISEG) back into page 2, unless the
; transposition table is off (TTOFF), in which case page 2 never left the
; program.
UIMAP:  ld      a,(TTOFF)
        or      a
        ret     nz
        ld      a,(UISEG)
        SEGOUT
        ret

        ENDIF
;------------------------------------------------------------------------------
; APIIT - at the end of every completed iteration (THINK), only under
; ENG_THINK (APIF): the result block with the PV, then the callback (page 2 =
; the program's segment, interrupts on, IX = the result block). Keeps every
; register.
;------------------------------------------------------------------------------
APIIT:  push    af
        ld      a,(APIF)
        or      a
        jr      z,.x0
        push    bc
        push    de
        push    hl
        push    ix
        push    iy
        call    APIRES
        call    PVWALK
        ld      hl,(CBADR)
        ld      a,h
        or      l
        jr      z,.x1
        IF !FINI
        call    UIMAP
        ENDIF
        ld      ix,RESBLK
        ei
        call    .jhl
        IF !FINI
        call    TTMAP
        ENDIF
.x1:    pop     iy
        pop     ix
        pop     hl
        pop     de
        pop     bc
.x0:    pop     af
        ret
.jhl:   jp      (hl)

        ASSERT  (RSC = RBEST + 4) && (RDEP = RSC + 2) && (RKIND = RDEP + 1)
; APIRES - the result block's fields from RBEST, RSC, RDEP, RKIND, NODES, ELAPS
; (the PV is left as the last PVWALK made it, or the best move alone). Clobbers AF, BC, DE, HL.
APIRES: ld      hl,RBEST
        ld      de,RESBLK
        ldi
        ldi
        ldi
        inc     hl                      ; RSC, RDEP, RKIND follow RBEST after one byte
        ldi
        ldi
        ldi
        ldi
        ld      hl,NODES                ; DE = RESBLK + 7
        ldi
        ldi
        ldi
        ldi
        call    ELAPS
        ld      (RESBLK+11),hl
        ld      a,(PVN)
        or      a
        jr      nz,.r1
        inc     a                       ; no PV yet: the best move alone
        ld      (PVN),a
        ld      hl,RBEST
        ld      de,RESBLK+14
        ldi
        ldi
        ldi
.r1:    ld      a,(PVN)
        ld      (RESBLK+13),a
        ret

;------------------------------------------------------------------------------
; PVWALK - the principal variation from the table
;
; The best move, then the stored move of each following position while it is
; legal, at most 8 moves; every move is checked by generation, MAKE and ILLEG
; and taken back afterwards. The search is not affected (it runs between
; iterations; the next iteration sets up its own cells). The move list space
; above the root moves (RMHI) is used for the legality check.
;   Clobbers: AF, BC, DE, HL, AF', BC', DE', HL'.
;------------------------------------------------------------------------------
        MACRO   PVWALKB                 ; (PVWALK's body: assembled here, or with FOVL in ovl.asm)
        ld      hl,RBEST
        ld      de,RESBLK+14
        ldi
        ldi
        ldi
        ld      hl,RESBLK+14
        call    MAKEC
        ld      a,1
        ld      (PVN),a
.w1:    ld      a,(PVN)
        cp      8
        IF MACH = 2
        jp      nc,.back
        ELSE
        jr      nc,.back
        ENDIF
        ld      a,(TTOFF)
        or      a
        IF FSTK
        jp      nz,.back
        ELSE
        jr      nz,.back
        ENDIF
        TSTKIN
        call    TTFIND
        IF MACH = 2
        jr      c,.wf
        RAMBACK
        TSTKOUT
        IF FTUN && MACH = 2
        jr      .back
        ELSE
        jp      .back
        ENDIF
.wf:
        ENDIF
        jr      nc,.back
        ld      a,h
        add     a,4 - 2 * (FTT2 | FTTS)
        ld      h,a
        ld      c,(hl)                  ; C = from
        TTNEXT
        ld      b,(hl)                  ; B = to
        RAMBACK                         ; (MACH 2)
        TSTKOUT
        ld      a,c
        cp      0FFh
        jr      z,.back
        push    bc
        call    CHKME                   ; the legality check: the pseudo-legal
        ld      (INCHK),a               ; list, then MAKE and ILLEG
        xor     a
        ld      (QSTG),a
        call    NOKILL
        ld      hl,(RMHI)
        ld      (MVPUT),hl
        ld      (MVCUR),hl
        call    GEN
        pop     bc
        ld      hl,(MVCUR)
        ld      de,(MVPUT)
        call    FINDMV
        jr      nz,.back                ; not a move here
        ex      de,hl                   ; the entry to the PV (3 bytes)
        ld      a,(PVN)
        ld      l,a
        add     a,a
        add     a,l
        add     a,(RESBLK+14) & 0FFh
        ld      l,a
        ld      h,RESBLK >> 8           ; (the PV never crosses the page, asserted below)
        ex      de,hl
        push    de
        ldi
        ldi
        ldi
        pop     hl
        push    hl
        call    MAKEC
        call    ILLEG
        pop     hl
        jr      z,.w6
        call    UNMAKEC                  ; illegal: the PV ends before it
        jr      .back
.w6:    ld      hl,PVN
        inc     (hl)
        IF MACH = 2
        jp      .w1
        ELSE
        jr      .w1
        ENDIF
.back:  ld      a,(PVN)                 ; take the PV back, last move first
        ld      b,a
.b1:    ld      a,b
        or      a
        ret     z
        dec     a
        ld      l,a
        add     a,a
        add     a,l
        add     a,(RESBLK+14) & 0FFh
        ld      l,a
        ld      h,RESBLK >> 8
        push    bc
        call    UNMAKEC
        pop     bc
        dec     b
        jr      .b1
        ENDM
        IF !FOVL || (MACH = 2)    ; (MACH 2: PVWALK pages the table in and out, and outgrows its overlay chunk)
PVWALK: PVWALKB
        ENDIF
        ASSERT  ((RESBLK + 14 + 3 * 8) >> 8) == (RESBLK >> 8)   ; PVWALK's 8 PV moves in RESBLK's page

;------------------------------------------------------------------------------
; NBCHK - ABORT when NODES >= NBUDG (HL, not 0); NODEC calls it at its clock
; points, every 64 nodes. Clobbers AF, DE, HL.
;------------------------------------------------------------------------------
NBCHK:  ld      a,(NODES+2)
        ld      e,a
        ld      a,(NODES+3)
        or      e
        jr      nz,.over
        ld      de,(NODES)
        ex      de,hl
        or      a
        sbc     hl,de
        ret     c
        IF FNDI
.over:
        IF FTUN
        jr      ENG_ABORT
        ELSE
        jp      ENG_ABORT
        ENDIF
        ELSE
.over:  ld      a,1
        ld      (ABORT),a
        ret
        ENDIF

;------------------------------------------------------------------------------
; ENG_STATE (0115h) - the game state
;   Out:  A = bit 0 check, 1 mate, 2 stalemate, 3 fifty moves (HMC >= 100),
;         4 threefold (this position twice before, every second ply back
;         within HMC), 5 insufficient material (K-K, K+minor-K, KB-KB with
;         bishops on one colour).
;   Clobbers: AF, BC, DE, HL, AF', BC', DE', HL'.
;
; Threefold (2026.2): the positions are told
; apart by their 32-bit Zobrist keys in ZGK, the ones the search's REPS uses
; (KEYREC stores ZK for every game ply). In 2026.1 this test compared the
; 16-bit keys of CalcSim Chess Poly-88 (POSKEY: rotate, XOR the piece, XOR the
; square), and those collide often: the key is nearly linear in the board, so
; two queens that swap squares in step can keep it. In a match game against
; Colossus 4 (12 Dec 2026) 76...Qa4 77.Qb3 gave the key of 76.Qd3 Qe4, and
; 2026.1 declared a draw after 78.Qd3 at the position's second occurrence.
; Measured over 200 random games (54,055 positions): the old key hit a key of
; a different position 17,381 times, ZGK 0 times. The walk also stops at the
; game's first ply now: a FEN's half-move clock can be larger than the plies
; played (FHM reads it), and the old walk then read keys below the record.
;------------------------------------------------------------------------------
        MACRO   ENGSTATEB               ; (ENG_STATE's body: assembled here, or with FOVL in ovl.asm)
        call    CHKME
        ld      (APTMP),a               ; bit 0
        call    ENG_LEGAL
        ld      a,b
        or      c
        jr      nz,.s1
        ld      a,(APTMP)               ; no legal move: mate or stalemate
        or      a
        ld      a,02h
        jr      nz,.s0
        ld      a,04h
.s0:    ld      hl,APTMP
        or      (hl)
        ld      (hl),a
.s1:    ld      a,(HMC)
        cp      100
        jr      c,.s2
        ld      hl,APTMP
        set     3,(hl)
        IF FRING
.s2:    and     7Fh                     ; threefold, on the game's Zobrist keys (A = HMC still). The ring holds the last 128
        ld      c,a                     ;   positions; 100 plies after a capture or pawn move the game is drawn, bit 3 above
        ld      hl,(NPLY)               ; C = the plies to look back: min(HMC, NPLY)
        ld      a,h
        or      a
        jr      nz,.r0
        ld      a,l
        cp      c
        jr      nc,.r0
        ld      c,a
.r0:    add     hl,hl
        ld      h,ZGK >> 8              ; HL = this position's key
        ld      d,h
        ld      e,l                     ; DE walks back two plies a step
        srl     c
        inc     c                       ; C - 1 = the steps left
        ld      b,0                     ; B = earlier occurrences
.r1:    dec     c
        jr      z,.r3
        dec     e
        dec     e
        dec     e
        dec     e
        push    de
        push    hl
.r2:    ld      a,(de)                  ; two bytes in each of the ring's pages
        cp      (hl)
        jr      nz,.r4
        inc     e
        inc     l
        ld      a,(de)
        cp      (hl)
        jr      nz,.r4
        dec     e
        dec     l
        inc     d
        inc     h
        bit     0,h
        jr      z,.r2
        ASSERT  (ZGK >> 8) & 1
        ELSE
.s2:    ld      a,(HMC)                 ; threefold, on the game's Zobrist keys
        ld      c,a                     ; C = the plies to look back: min(HMC, NPLY)
        ld      hl,(NPLY)
        ld      a,h
        or      a
        jr      nz,.r0
        ld      a,l
        cp      c
        jr      nc,.r0
        ld      c,a
        IF FUST
.r0:    add     hl,hl                   ; (FUST: the keys lie 4 bytes apart)
        add     hl,hl
        ld      de,ZGK
        ELSE
.r0:    ld      de,ZGK
        ENDIF
        add     hl,de                   ; HL = byte 0 of this position's key
        ld      d,h
        ld      e,l                     ; DE walks back two plies a step
        ld      b,0                     ; B = earlier occurrences
.r1:    ld      a,c
        cp      2
        jr      c,.r3
        sub     2
        ld      c,a
        IF FUST
        ld      a,e
        sub     8
        ld      e,a
        jr      nc,.r1b
        dec     d
.r1b:   push    de
        push    hl
        ld      ixl,4                   ; the key's four bytes (IX: XSTATE keeps it for the caller)
        ELSE
        dec     de
        dec     de
        push    de
        push    hl
        ld      ixl,4                   ; the key's four planes, 200h apart (IX: XSTATE keeps it for the caller)
        ENDIF
.r2:    ld      a,(de)
        cp      (hl)
        jr      nz,.r4
        IF FUST
        inc     de
        inc     hl
        dec     ixl
        ELSE
        inc     d
        inc     d
        inc     h
        inc     h
        dec     ixl
        ENDIF
        jr      nz,.r2
        ENDIF
        inc     b
.r4:    pop     hl
        pop     de
        jr      .r1
.r3:    ld      a,b
        cp      2
        jr      c,.s3
        ld      hl,APTMP
        set     4,(hl)
.s3:    call    INSUF
        jr      nz,.s4
        ld      hl,APTMP
        set     5,(hl)
.s4:    ld      a,(APTMP)
        ret
        ENDM
        IF !FOVL
ENG_STATE: ENGSTATEB
        ENDIF

; INSUF - Z if the material cannot mate (the common cases of FIDE Laws of Chess, article 5.2.2)
        MACRO   INSUFB                  ; (INSUF's body: assembled here, or with FOVL in ovl.asm)
        ld      de,0                    ; D = knights, E = bishops
        IF !FBCO
        ld      (APTMP+1),de            ; the bishops' square colours (white, black)
        ENDIF                           ; (FBCO: E = the colours any bishop stands on, 1 and 2)
        ld      c,1
.i1:    ld      a,c
        and     0Fh
        jr      z,.i4                   ; the kings
        ld      l,c
        ld      h,PLISTH
        ld      a,(hl)
        cp      0CCh
        jr      z,.i4
        ld      b,a                     ; B = the square
        ld      l,a
        ld      h,BRDH
        ld      a,(hl)
        and     7
        cp      2
        jr      z,.kn
        cp      5
        ret     nz                      ; a pawn, rook or queen: NZ
        IF !FBCO
        inc     e                       ; a bishop: its colour (file + rank) bit 0, + 1
        ENDIF
        ld      a,b
        rrca
        rrca
        rrca
        rrca
        xor     b
        and     1
        inc     a
        IF FBCO
        or      e
        ld      e,a
        ELSE
        ld      hl,APTMP+1
        bit     4,c
        jr      z,.i3
        inc     hl
.i3:    ld      (hl),a
        ENDIF
        jr      .i4
.kn:    inc     d
.i4:    inc     c
        ld      a,c
        cp      32
        jr      c,.i1
        IF FBCO
        dec     d
        jp      m,.nokn
        ld      a,d                     ; one knight and nothing else
        or      e
        ret
.nokn:  ld      a,e                     ; no knight: a draw unless bishops stand on both colours
        cp      3
        jr      nz,.yes
        or      a                       ; (NZ)
        ret
        ELSE
        ld      a,d
        add     a,e
        cp      2
        jr      c,.yes                  ; at most one minor piece
        ld      a,d
        or      a
        ret     nz
        ld      a,e
        cp      2
        ret     nz                      ; (NZ)
        ld      a,(APTMP+1)             ; one bishop each, the same colour
        ld      hl,APTMP+2
        cp      (hl)
        ret
        ENDIF
.yes:   xor     a
        ret
        ENDM
        IF !FOVL
INSUF:  INSUFB
        ENDIF

;------------------------------------------------------------------------------
; ENG_RESULT (0118h) - HL = the result block: best move (from, to, flag),
;   score (2, biased by 8000h), depth, kind (0 search, 1 book, 2 only move),
;   nodes (4), ticks used (2), PV length, up to 8 PV moves (from, to, flag).
; ENG_ABORT (011Bh) - the search stops at its next node (callable from the
;   interrupt). Clobbers A.
; ENG_SETCB (011Eh) - HL = the iteration callback or 0.
; ENG_TIMER (0121h) - HL = the tick counter the program's interrupt advances.
;------------------------------------------------------------------------------
ENG_RESULT:
        ld      hl,RESBLK
        ret
ENG_ABORT:
        push    af
        IF FABR
        ASSERT  FNDI
        ld      a,0C9h                  ; RET
        ld      (SRABT),a
        ELSE
        ld      a,1
        ENDIF
        ld      (ABORT),a
        IF FNDI
        xor     a
        ld      (SRMSK),a
        ENDIF
        pop     af
        ret
ENG_SETCB:
        ld      (CBADR),hl
        ret
ENG_TIMER:
        ld      hl,TIMER
        ret

;------------------------------------------------------------------------------
; ENG_BOARD (0124h) - copies the position to DE (102 bytes) for the program, so it
; reads no engine symbol: 64 bytes of board, square index 8 x rank + file (a1
; = 0, h8 = 63), each the piece code or 0 (bit 3 colour: 0 white, 8 black;
; type 1 pawn, 2 knight, 3 king, 5 bishop, 6 rook, 7 queen); then the position
; block as the engine holds it (38 bytes): the piece list (32 slots: the 0x88
; square, 0CCh when captured; slot 0 the white king, 16 the black king), the
; side to move (0 white, 8 black), the castling rights (1 W O-O, 2 W O-O-O, 4
; B O-O, 8 B O-O-O), the e.p. target (0x88, 0CCh none), the half-move clock,
; the score (2, white's view, biased by 8000h). Out: HL = the buffer, BC =
; 102. Clobbers A, DE.
;------------------------------------------------------------------------------
        IF !(FOVM && FAVD)
        ENGBRDB
        ENDIF

