; MMC5 cartridge self-test, version 1 (ACME 0.97; MIT License, see LICENSE).
;
; The first program to run on a flash cartridge's MMC5 before the chess ROM is trusted on it. It checks what the
; chess program relies on (PRG mode 3, four 8 KB PRG-RAM banks R0-R3 in every slot, ExRAM as CPU RAM,
; the NMI frame clock) and a little more, then shows one verdict: a green screen with PASS in letters 7 tiles
; high, or a red screen with FAIL and the first failing check, its bank, slot and address, the byte expected and
; the byte read. Made to be read from a photograph of a television.
;
; Checks, in the order they run (the number is the one shown on FAIL):
;   01 REGION         the frame length in a 17-cycle counting loop: NTSC, PAL or Dendy, else FAIL
;   02 NMI CLOCK      the chess clock's NMI: ticks while I = 0, deferred (counted) while I = 1, caught up after
;   03 PRG-RAM SIZE   8 KB banks 0-7 at $6000 by marker: 0-3 must exist (the engine's 32 KB); 4-7 are reported
;   04 RAM PATTERN    every byte of every present bank, written through one slot and read through another; two
;                     passes (the pattern and its complement) put every bank through all four slots
;   05 ROM BANK       PRG-ROM banks 0-2 read through $8000, $A000, $C000 (bit 7 of $5114-$5116 set)
;   06 ROM WRITE      writes to a slot holding ROM change nothing
;   07 RAM UNDER ROM  ... nor the RAM bank whose number the register's low bits name
;   08 WRITE PROTECT  $5102/$5103 other than 2/1 block RAM writes, in each slot
;   09 EXRAM MODE 2   $5C00-$5FFF read and written as RAM
;   10 EXRAM MODE 3   $5C00-$5FFF read only
;   11 MULTIPLIER     $5205 x $5206
;   12 SCANLINE IRQ   the scanline IRQ ($5203 = 100) fires once a frame with the picture on
;
; Every failure stops the run at once, except 08: the chess program never relies on the write protection, and an
; MMC5 core in a flash cartridge may leave it out (one published FPGA core decodes $5102/$5103 but never gates a
; write with them). A failing 08 is kept, 09-12 still run, and it is shown at the end if they pass: FAIL 08 on the
; screen means that every other check passed.
;
; For automated runs the result also stands in console RAM: $07F0 'P' or 'F' (0 while running), $07F1 the failing
; check, $07F2 the present-bank mask, $07F3 the region (0 NTSC, 1 PAL, 2 Dendy), $07F4/5 the frame count.

!cpu 6502
!to "selftest.nes", plain

; ------------------------------------------------------------------ zero page and console RAM
PTR	= $00			; (2) the pointer of the fill and verify loops
PG	= $02			; page index XOR key, per page
KEY	= $03			; the pattern key
NPAGES	= $04			; pages to fill or verify
SLOT	= $05			; 0-3: $6000, $8000, $A000, $C000
BANK	= $06			; the register value under test
VALID	= $07			; bit b: RAM bank b present
PASSN	= $08			; pattern pass 0 or 1
T0	= $09			; (2) scratch
TMP	= $0B
CNT	= $0C			; (2) the region loop's count
I	= $0E			; loop index
NMICNT	= $10			; counts every NMI
TPEND	= $11			; NMI ticks deferred while I = 1
IRQCNT	= $12			; MMC5 scanline IRQs taken
REGION	= $13			; 0 NTSC, 1 PAL, 2 Dendy, $FF unknown
DEFER	= $14			; 8 when check 08 failed (kept for the end), else 0
TIMER	= $3C			; (2) the frame clock, at the chess engine's address for it
FCHK	= $20			; the first failing check (0 = none)
FBANK	= $21
FSLOT	= $22
FADDR	= $23			; (2)
FEXP	= $25
FGOT	= $26
SP	= $28			; (2) string pointer
FILLHI	= $2A			; the first page of FILLAT/VERIFYAT
DFAIL	= $30			; (6) check 08's FBANK-FGOT, kept while 09-12 run
RES	= $07F0			; the result block for automated runs (see the head)
OAM	= $0200			; the sprite table, copied by OAM DMA at each PICON

PPUCTRL	= $2000
PPUMASK	= $2001
PPUSTAT	= $2002
PPUSCRL	= $2005
PPUADDR	= $2006
PPUDATA	= $2007

; ------------------------------------------------------------------ NES 2.0 header
	* = 0
	!text "NES", $1a
	!byte 2			; PRG-ROM 2 x 16 KB: four 8 KB banks, 0-2 signatures, 3 this program
	!byte 1			; CHR-ROM 1 x 8 KB
	!byte $50		; mapper 5 (low nibble), horizontal arrangement (unused: the MMC5 maps the nametables)
	!byte $08		; NES 2.0
	!byte 0, 0
	!byte $0a		; PRG-RAM 64 << 10 = 64 KB, volatile
	!byte 0
	!byte 2			; timing: multiple regions (the program detects the region)
	!byte 0, 0
	!byte 1			; default expansion device: standard controllers

; ------------------------------------------------------------------ PRG-ROM banks 0-2: the signatures
; byte o of bank k = (o AND $FF) XOR (o >> 8) XOR ROMKEY(k): every byte differs between banks, and from every RAM
; pattern (the keys below), so a wrong bank, a RAM/ROM mix-up or an address line fault shows as a mismatch
!macro romkey .k { !byte ($a7 + .k * $5b) & $ff }
!for k, 0, 2 {
	!for o, 0, 8191 { !byte ((o & $ff) XOR (o >> 8) XOR ($a7 + k * $5b)) & $ff }
}

; ------------------------------------------------------------------ PRG-ROM bank 3: the program (fixed at $E000)
!pseudopc $e000 {
CODE

!zone reset
RESET	sei
	cld
	ldx #$ff
	txs
	inx
	stx PPUCTRL		; NMI off
	stx PPUMASK		; picture off
	stx $4010		; DMC IRQ off
	lda #$40
	sta $4017		; APU frame IRQ off
	bit PPUSTAT
-	bit PPUSTAT		; the first vertical blank
	bpl -
	txa
-	sta $00,x		; clear console RAM
	sta $0100,x
	sta $0200,x
	sta $0300,x
	sta $0400,x
	sta $0500,x
	sta $0600,x
	sta $0700,x
	inx
	bne -
-	bit PPUSTAT		; the second: the PPU is ready for writes
	bpl -
	; the MMC5 as the chess program sets it
	lda #3
	sta $5100		; PRG mode 3: four 8 KB slots, $E000 fixed
	lda #0
	sta $5101		; CHR mode 0: one 8 KB bank
	sta $5127
	sta $512b
	sta $5130
	sta $5105		; all four nametables: CIRAM page 0
	sta $5204		; scanline IRQ off
	lda #2
	sta $5102		; PRG-RAM writes on (2, 1)
	sta $5104		; ExRAM mode 2: CPU RAM
	lda #1
	sta $5103
	lda #$ff
	sta $5117
	lda #$ff
	sta REGION
	lda #$80
	sta PPUCTRL		; NMI on (the handler only counts)

; ------------------------------------------------------------------ 01 region
!zone region
	jsr WAITNMI
	lda #0
	sta CNT
	sta CNT+1
	lda NMICNT
	sta TMP
.l	inc CNT			; 5
	bne +			; 3
	inc CNT+1
+	lda NMICNT		; 3
	cmp TMP			; 3
	beq .l			; 3: 17 cycles a count
	lda CNT
	sta RES+4
	lda CNT+1
	sta RES+5
	; NTSC 29,780.7 cycles a frame -> about 1,748; PAL 33,247.5 -> about 1,952; Dendy 35,464 -> about 2,084
	ldx #0
	ldy #0
.c	lda CNT			; the limits below are (inclusive low, exclusive high) per region
	cmp RLIMLO,y
	lda CNT+1
	sbc RLIMHI,y
	bcc .no			; below this region's low limit
	lda CNT
	cmp RLIMLO+1,y
	lda CNT+1
	sbc RLIMHI+1,y
	bcs .no			; at or above its high limit
	stx REGION
	stx RES+3
	jmp .ok
.no	iny
	inx
	cpx #3
	bne .c
	lda CNT
	sta FADDR
	lda CNT+1
	sta FADDR+1
	lda #1
	jmp FAIL
.ok

; ------------------------------------------------------------------ 02 NMI clock
!zone nmiclock
	cli			; no IRQ source is on (APU frame IRQ, DMC and the MMC5's are off)
	jsr WAITNMI
	sei
	lda TIMER
	sta T0
	lda TIMER+1
	sta T0+1
	jsr WAITNMI
	jsr WAITNMI
	jsr WAITNMI
	ldx #3			; three frames under I = 1: three deferred ticks (FADDR 0) ...
	lda TPEND
	cmp #3
	bne .bad
	ldx T0			; ... and the clock unchanged (FADDR 1)
	inc FADDR
	lda TIMER
	cmp T0
	bne .bad
	cli
	jsr WAITNMI		; one tick and the three deferred (FADDR 2)
	sei
	inc FADDR
	lda T0
	clc
	adc #4
	tax
	lda TIMER
	cpx TIMER
	bne .bad		; (an unchanged TIMER also lands here: T0 + 4 <> T0)
	ldx #0			; and nothing left pending (FADDR 3)
	inc FADDR
	lda TPEND
	beq .ok
.bad	sta FGOT		; A read, X expected, FADDR the step
	stx FEXP
	lda #2
	jmp FAIL
.ok

; ------------------------------------------------------------------ 03 PRG-RAM size
!zone size
	ldx #7			; markers from bank 7 down: an aliased bank then holds the lower bank's marker
.w	stx $5113
	lda RAMKEY,x
	sta $6000
	eor #$ff
	sta $6001
	dex
	bpl .w
	lda #0
	sta VALID
	ldx #7
.r	stx $5113
	lda RAMKEY,x
	cmp $6000
	bne .n
	eor #$ff
	cmp $6001
	bne .n
	lda BITS,x
	ora VALID
	sta VALID
.n	dex
	bpl .r
	lda VALID
	sta RES+2
	and #$0f
	cmp #$0f
	beq .ok
	ldx #0			; the first missing bank of 0-3
-	lda BITS,x
	and VALID
	beq +
	inx
	bne -
+	stx FBANK
	stx $5113
	lda RAMKEY,x
	sta FEXP
	lda $6000
	sta FGOT
	lda #$00
	sta FADDR
	lda #$60
	sta FADDR+1
	lda #3
	jmp FAIL
.ok

; ------------------------------------------------------------------ 04 RAM pattern
!zone pattern
	lda #32
	sta NPAGES
	lda #0
	sta PASSN
.pass	ldx #0			; write every present bank b through slot (b + 2 * pass) AND 3
	stx BANK
.wb	jsr PRESENT
	bcc .wn
	lda BANK
	jsr SLOTFOR
	jsr MAPRAM
	jsr KEYFOR
	jsr FILL
.wn	inc BANK
	lda BANK
	cmp #8
	bne .wb
	lda #0			; then read every one back through slot (b + 2 * pass + 1) AND 3
	sta BANK
.rb	jsr PRESENT
	bcc .rn
	lda BANK
	clc
	adc #1
	jsr SLOTFOR
	jsr MAPRAM
	jsr KEYFOR
	jsr VERIFY
	bcc .rn
	lda #4
	jmp FAILAT
.rn	inc BANK
	lda BANK
	cmp #8
	bne .rb
	inc PASSN
	lda PASSN
	cmp #2
	bne .pass
	; every present bank now holds the complement pattern (pass 1): checks 07 and 08 rely on it

; ------------------------------------------------------------------ 05-07 ROM banks, ROM writes, RAM under ROM
!zone rom
	lda #1
	sta SLOT
.slot	lda #0
	sta I
.bank	lda I			; ROM bank I through this slot
	ora #$80
	sta BANK
	ldx SLOT
	sta $5113,x
	ldx I
	lda ROMKEY,x
	sta KEY
	jsr VERIFY
	bcc +
	lda #5
	jmp FAILAT
+	jsr SPOIL		; write the complement of the signature over the slot's first page
	jsr VERIFY
	bcc +
	lda #6
	jmp FAILAT
+	lda I			; the RAM bank of the same number, which the ROM writes must not have reached
	sta BANK
	ldx SLOT
	sta $5113,x
	lda #1
	sta PASSN
	jsr KEYFOR
	jsr VERIFY
	bcc +
	lda #7
	jmp FAILAT
+	inc I
	lda I
	cmp #3
	bne .bank
	inc SLOT
	lda SLOT
	cmp #4
	bne .slot

; ------------------------------------------------------------------ 08 write protect
!zone protect
	lda #0
	sta I
	sta BANK
	sta DEFER
.case	ldx I			; case I: slot I, the protect pair (P1(I), P2(I))
	stx SLOT
	lda #0
	sta $5113,x
	lda PROT1,x
	sta $5102
	lda PROT2,x
	sta $5103
	lda #1
	sta PASSN
	jsr KEYFOR
	jsr SPOIL		; must be refused
	lda #2
	sta $5102
	lda #1
	sta $5103
	jsr VERIFY
	bcc +
	lda #8			; a write got through: kept, and the run goes on (see the head)
	sta DEFER
	lda BANK
	sta FBANK
	lda SLOT
	sta FSLOT
	ldx #5
-	lda FBANK,x
	sta DFAIL,x
	dex
	bpl -
	bmi .done		; (always)
+	inc I
	lda I
	cmp #4
	bne .case
.done

; ------------------------------------------------------------------ 09, 10 ExRAM
!zone exram
	lda #4
	sta NPAGES
	lda #$5c
	sta FILLHI
	lda #$96
	sta KEY
	jsr FILLAT
	jsr VERIFYAT
	bcc +
	lda #9
	jmp FAILAT
+	lda #3
	sta $5104		; read only
	lda #$69
	sta KEY
	jsr FILLAT		; must be refused
	lda #$96
	sta KEY
	jsr VERIFYAT
	php
	lda #2
	sta $5104
	plp
	bcc +
	lda #10
	jmp FAILAT
+

; ------------------------------------------------------------------ 11 multiplier
!zone mul
	ldx #0
.m	lda MULA,x
	sta $5205
	lda MULB,x
	sta $5206
	lda $5205
	cmp MULLO,x
	bne .bad
	lda $5206
	cmp MULHI,x
	bne .bad
	inx
	cpx #3
	bne .m
	jmp .ok
.bad	sta FGOT
	lda MULA,x
	sta FADDR
	lda MULB,x
	sta FADDR+1
	lda #11
	jmp FAIL
.ok

; ------------------------------------------------------------------ 12 scanline IRQ (with the picture on)
!zone irq
	lda #0
	jsr SCREEN		; the RUNNING screen
	jsr PICON
	lda #100
	sta $5203
	lda #$80
	sta $5204
	lda #0
	sta IRQCNT
	jsr WAITNMI
	cli
	jsr WAITNMI
	jsr WAITNMI
	jsr WAITNMI
	sei
	lda #0
	sta $5204
	lda IRQCNT		; three frames: three IRQs (2-4 allowed for the frame edges)
	cmp #2
	bcc .bad
	cmp #5
	bcc .ok
.bad	sta FGOT
	lda #3
	sta FEXP
	lda #12
	jmp FAIL
.ok	lda DEFER		; 08 failed earlier: shown now, with what it found
	beq +
	ldx #5
-	lda DFAIL,x
	sta FBANK,x
	dex
	bpl -
	lda DEFER
	jmp FAIL
+	lda #0
	sta FCHK
	jmp REPORT

; ================================================================== subroutines

!zone sub
; WAITNMI: return after the next NMI
WAITNMI	lda NMICNT
-	cmp NMICNT
	beq -
	rts

; PRESENT: C = 1 if RAM bank BANK is present
PRESENT	ldx BANK
	lda BITS,x
	and VALID
	cmp #1			; C = 1 if non-zero
	rts

; SLOTFOR: SLOT = (A + 2 * PASSN) AND 3
SLOTFOR	clc
	adc PASSN
	adc PASSN
	and #3
	sta SLOT
	rts

; MAPRAM: RAM bank BANK into slot SLOT
MAPRAM	ldx SLOT
	lda BANK
	sta $5113,x
	rts

; KEYFOR: KEY = RAMKEY(BANK AND 7), complemented in pass 1
KEYFOR	lda BANK
	and #7
	tax
	lda RAMKEY,x
	ldx PASSN
	beq +
	eor #$ff
+	sta KEY
	rts

; FILL / VERIFY: NPAGES pages from slot SLOT's base; byte y of page p = y XOR p XOR KEY, p = the page's number
; AND $1F (the bank's page index: every slot base is a multiple of $2000). VERIFY: C = 1 on the first
; mismatch, with FADDR, FEXP and FGOT set. FILLAT/VERIFYAT: from page FILLHI instead.
FILL	ldx SLOT
	lda SLOTHI,x
	sta FILLHI
; FILLAT: FILL from page FILLHI (see above).
FILLAT	lda FILLHI
	sta PTR+1
	lda #0
	sta PTR
	ldx NPAGES
.fp	lda PTR+1
	and #$1f
	eor KEY
	sta PG
	ldy #0
.fb	tya
	eor PG
	sta (PTR),y
	iny
	bne .fb
	inc PTR+1
	dex
	bne .fp
	rts

; VERIFY: check slot SLOT's pages against the pattern FILL wrote (see above).
VERIFY	ldx SLOT
	lda SLOTHI,x
	sta FILLHI
; VERIFYAT: VERIFY from page FILLHI.
VERIFYAT lda FILLHI
	sta PTR+1
	lda #0
	sta PTR
	ldx NPAGES
.vp	lda PTR+1
	and #$1f
	eor KEY
	sta PG
	ldy #0
.vb	tya
	eor PG
	cmp (PTR),y
	bne .bad
	iny
	bne .vb
	inc PTR+1
	dex
	bne .vp
	clc
	rts
.bad	sta FEXP
	lda (PTR),y
	sta FGOT
	sty FADDR
	lda PTR+1
	sta FADDR+1
	sec
	rts

; SPOIL: write the complement of the KEY pattern over slot SLOT's first page
SPOIL	ldx SLOT
	lda SLOTHI,x
	sta PTR+1
	and #$1f
	eor KEY
	eor #$ff
	sta PG
	lda #0
	sta PTR
	tay
-	tya
	eor PG
	sta (PTR),y
	iny
	bne -
	rts

; FAILAT: check A failed at BANK, SLOT (FADDR, FEXP, FGOT set by VERIFY)
FAILAT	ldx BANK
	stx FBANK
	ldx SLOT
	stx FSLOT
	; fall through
FAIL	sta FCHK
	sei
	jmp REPORT

; ------------------------------------------------------------------ the screen
; PICOFF / PICON: the picture off or on at the next vertical blank (scroll 0, NMI on, both pattern tables 0).
; PICON also copies the sprite table: the four corner marks (CORNERS), every other sprite below the picture.
PICOFF	jsr WAITNMI
	lda #0
	sta PPUMASK
	rts
; PICON: the picture on (see PICOFF above): the sprite table cleared, the corner marks set.
PICON	ldx #0
	lda #$ff
-	sta OAM,x
	inx
	bne -
	ldx #15
-	lda CORNERS,x
	sta OAM,x
	dex
	bpl -
	jsr WAITNMI
	lda #0
	sta $2003
	lda #>OAM
	sta $4014		; OAM DMA: 513 or 514 cycles, inside the vertical blank
	lda #0
	sta PPUSCRL
	sta PPUSCRL
	lda #$80
	sta PPUCTRL
	lda #$1e		; background and sprites on, also in the left 8 pixels
	sta PPUMASK
	rts

; SCREEN: A = 0 the RUNNING screen (grey), 1 the PASS screen (green), 2 the FAIL screen (red); picture off
SCREEN	pha
	jsr PICOFF
	lda #$3f
	sta PPUADDR
	lda #$00
	sta PPUADDR
	pla
	pha
	tax
	lda BGCOL,x
	sta PPUDATA
	lda #$30		; white text
	sta PPUDATA
	lda #$0f
	sta PPUDATA
	lda #$30
	sta PPUDATA
	lda #$3f		; sprite palette 0, colour 1: white
	sta PPUADDR
	lda #$11
	sta PPUADDR
	lda #$30
	sta PPUDATA
	lda #$20		; nametable 0: spaces, attributes 0
	sta PPUADDR
	lda #$00
	sta PPUADDR
	ldx #0
	ldy #4
	lda #$20
-	cpy #1
	bne +
	cpx #$c0
	bcc +
	lda #0			; the last 64 bytes: the attribute table
+	sta PPUDATA
	inx
	bne -
	dey
	bne -
	ldx #2
	ldy #3
	lda #<STITLE
	jsr PRINTAT
	pla
	bne +
	ldx #14
	ldy #9
	lda #<SRUN
	jmp PRINTAT
+	rts

; PRINTAT: the string at STRS + A (zero-terminated, low byte only: every string is in one page) at row X,
; column Y
PRINTAT	sta SP
	lda #>STRS
	sta SP+1
	jsr AT
; PRINT: the string at SP onward
PRINT	ldy #0
-	lda (SP),y
	beq +
	sta PPUDATA
	iny
	bne -
+	rts

; AT: the PPU address of row X, column Y in nametable 0
AT	txa
	lsr
	lsr
	lsr
	ora #$20
	sta PPUADDR
	txa
	asl
	asl
	asl
	asl
	asl
	sta TMP
	tya
	ora TMP
	sta PPUADDR
	rts

; PHEX: A as two hex digits
PHEX	pha
	lsr
	lsr
	lsr
	lsr
	tax
	lda HEX,x
	sta PPUDATA
	pla
	and #$0f
	tax
	lda HEX,x
	sta PPUDATA
	rts

; S: print the string at STRS + A at the current address
S	sta SP
	lda #>STRS
	sta SP+1
	jmp PRINT

; BIG: the four large letters at BIGTAB + A (4 letter offsets into GLYPH) in rows 5-11, columns 4-26
BIG	sta NPAGES		; (the tests are over: NPAGES is free; AT uses TMP)
	lda #0
	sta I			; the glyph row
.row	lda I
	clc
	adc #5
	tax
	ldy #4
	jsr AT
	lda #0
	sta T0			; the letter
.let	lda NPAGES
	clc
	adc T0
	tax
	lda BIGTAB,x		; the letter's offset in GLYPH
	clc
	adc I
	tax
	lda GLYPH,x		; bits 4-0: the 5 columns
	asl
	asl
	asl			; bit 4 to bit 7
	sta T0+1
	ldy #5
-	lda T0+1
	asl
	sta T0+1
	lda #$20
	bcc +
	lda #$01		; the solid block
+	sta PPUDATA
	dey
	bne -
	lda #$20		; the gap between letters
	sta PPUDATA
	inc T0
	lda T0
	cmp #4
	bne .let
	inc I
	lda I
	cmp #7
	bne .row
	rts

; REPORT: the verdict screen; then the result block; then idle
REPORT	ldx #1			; the screen: 1 PASS, 2 FAIL
	lda FCHK
	beq +
	inx
+	txa
	pha
	jsr SCREEN
	pla
	cmp #1
	bne .fail
	lda #0			; PASS
	jsr BIG
	ldx #18
	ldy #6
	lda #<SALL
	jsr PRINTAT
	jmp .common
.fail	lda #4			; FAIL
	jsr BIG
	ldx #18
	ldy #3
	lda #<SCHK
	jsr PRINTAT
	ldx FCHK
	lda BCD,x
	jsr PHEX
	lda #' '
	sta PPUDATA
	lda FCHK
	asl
	tax
	lda CHKNAME,x
	sta SP
	lda CHKNAME+1,x
	sta SP+1
	jsr PRINT
	ldx #20
	ldy #3
	lda #<SBANK
	jsr PRINTAT
	lda FBANK
	jsr PHEX
	lda #<SSLOT
	jsr S
	ldx FSLOT
	lda SLOTHI,x
	jsr PHEX
	lda #0
	jsr PHEX
	ldx #22
	ldy #3
	lda #<SADDR
	jsr PRINTAT
	lda FADDR+1
	jsr PHEX
	lda FADDR
	jsr PHEX
	lda #<SWANT
	jsr S
	lda FEXP
	jsr PHEX
	lda #<SGOT
	jsr S
	lda FGOT
	jsr PHEX
.common	ldx #14			; the RAM banks present, bank 0 first
	ldy #3
	lda #<SRAM
	jsr PRINTAT
	ldx #0
-	lda BITS,x
	and VALID
	beq +
	lda #'1'
	!byte $2c		; bit abs: skip the next two bytes
+	lda #'0'
	sta PPUDATA
	inx
	cpx #8
	bne -
	lda VALID
	cmp #$ff
	bne +
	lda #<S64K
	jsr S
	jmp ++
+	cmp #$0f
	bne ++
	lda #<S32K
	jsr S
++	ldx #16
	ldy #3
	lda #<SREG
	jsr PRINTAT
	ldx REGION
	inx			; $FF (unknown) -> 0
	lda REGNAME,x
	jsr S
	lda #<SFRAME
	jsr S
	lda CNT+1
	jsr PHEX
	lda CNT
	jsr PHEX
	jsr PICON
	lda FCHK		; the result block last: a reader that sees 'P' or 'F' sees a finished screen
	sta RES+1
	lda #'P'
	ldx FCHK
	beq +
	lda #'F'
+	sta RES
-	jmp -

; ------------------------------------------------------------------ interrupts
; NMI: the frame clock. TIMER (the engine's) advances once a frame, but never under code that runs with I = 1:
; the engine reads the two bytes of TIMER between SEI and CLI (ELAPS), which an NMI ignores, so a tick there is
; counted in TPEND and added at the next NMI that interrupts code with I = 0. No tick is lost.
NMI	pha
	txa
	pha
	inc NMICNT
	tsx
	lda $0103,x		; the interrupted code's P (pushed by the NMI, under A and X)
	and #$04
	bne .defer
	lda TPEND
	sec			; this frame's tick
	adc TIMER
	sta TIMER
	bcc +
	inc TIMER+1
+	lda #0
	sta TPEND
	beq .out
.defer	inc TPEND
.out	pla
	tax
	pla
	rti

; IRQ: the MMC5 scanline IRQ, acknowledged by reading $5204. Past 100 IRQs (an unacknowledged source) it returns
; with I = 1, so a stuck line cannot hang the program: check 12 then fails on the count.
IRQ	pha
	lda $5204
	inc IRQCNT
	lda IRQCNT
	cmp #100
	bcc +
	txa
	pha
	tsx
	lda $0103,x
	ora #$04
	sta $0103,x
	pla
	tax
+	pla
	rti

; ------------------------------------------------------------------ tables
RAMKEY	!for b, 0, 7 { !byte ($c1 + b * $3d) & $ff }
ROMKEY	!for k, 0, 2 { +romkey k }
; the corner marks: (Y - 1, tile, attributes, X); attributes $40 flip H, $80 flip V
CORNERS	!byte 8 - 1, 2, $00, 8
	!byte 8 - 1, 2, $40, 240
	!byte 224 - 1, 2, $80, 8
	!byte 224 - 1, 2, $c0, 240
BITS	!byte $01, $02, $04, $08, $10, $20, $40, $80
SLOTHI	!byte $60, $80, $a0, $c0
PROT1	!byte 0, 2, 3, 2	; the four refused protect pairs, case I in slot I
PROT2	!byte 1, 0, 1, 3
MULA	!byte 200, 255, 0
MULB	!byte 123, 255, 77
MULLO	!byte <(200 * 123), <(255 * 255), 0
MULHI	!byte >(200 * 123), >(255 * 255), 0
; region limits on the 17-cycle count: [low(r), low(r + 1)) with lows 1600, 1850, 2020 and the top 2200
RLIMLO	!byte <1600, <1850, <2020, <2200
RLIMHI	!byte >1600, >1850, >2020, >2200
BGCOL	!byte $00, $1a, $16	; grey, green, red
HEX	!text "0123456789ABCDEF"
BCD	!byte $00, $01, $02, $03, $04, $05, $06, $07, $08, $09, $10, $11, $12
REGNAME	!byte <SUNK, <SNTSC, <SPAL, <SDENDY
BIGTAB	!byte 0, 7, 14, 14	; P A S S
	!byte 21, 7, 28, 35	; F A I L
GLYPH	!byte %00011110, %00010001, %00010001, %00011110, %00010000, %00010000, %00010000	; P
	!byte %00001110, %00010001, %00010001, %00011111, %00010001, %00010001, %00010001	; A
	!byte %00001111, %00010000, %00010000, %00001110, %00000001, %00000001, %00011110	; S
	!byte %00011111, %00010000, %00010000, %00011110, %00010000, %00010000, %00010000	; F
	!byte %00001110, %00000100, %00000100, %00000100, %00000100, %00000100, %00001110	; I
	!byte %00010000, %00010000, %00010000, %00010000, %00010000, %00010000, %00011111	; L
CHKNAME	!word 0, N01, N02, N03, N04, N05, N06, N07, N08, N09, N10, N11, N12

	!align 255, 0
STRS
STITLE	!text "MMC5 CARTRIDGE SELF-TEST 1", 0
SRUN	!text "RUNNING", 0
SALL	!text "ALL 12 CHECKS PASSED", 0
SCHK	!text "CHECK ", 0
SBANK	!text "BANK $", 0
SSLOT	!text "  SLOT $", 0
SADDR	!text "ADDR $", 0
SWANT	!text " WANT $", 0
SGOT	!text " GOT $", 0
SRAM	!text "RAM 0-7 ", 0
S64K	!text "  64K", 0
S32K	!text "  32K", 0
SREG	!text "REGION ", 0
SUNK	!text "?", 0
SNTSC	!text "NTSC", 0
SPAL	!text "PAL", 0
SDENDY	!text "DENDY", 0
SFRAME	!text "  FRAME $", 0
STRSEND
!if STRSEND - STRS > 256 { !error "the strings must fit one page" }
N01	!text "REGION", 0
N02	!text "NMI CLOCK", 0
N03	!text "PRG-RAM SIZE", 0
N04	!text "RAM PATTERN", 0
N05	!text "ROM BANK", 0
N06	!text "ROM WRITE", 0
N07	!text "RAM UNDER ROM", 0
N08	!text "WRITE PROTECT", 0
N09	!text "EXRAM MODE 2", 0
N10	!text "EXRAM MODE 3", 0
N11	!text "MULTIPLIER", 0
N12	!text "SCANLINE IRQ", 0

	!fill $fffa - *, $ff
	!word NMI, RESET, IRQ
}

; ------------------------------------------------------------------ CHR-ROM
	!binary "selftest.chr"
