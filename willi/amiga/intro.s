| intro.s -- the intro's entry from the AmigaDOS CLI (amiga/intro.c). It runs on the CLI's own stack, and then calls the
| program that it has loaded with the registers the CLI gave, so the argument line is that program's.
|
| GNU as, Motorola syntax (--register-prefix-optional). Our own code, MIT licence.

	.section .text.start,"ax"
	.globl	start
start:
	movem.l	d2-d7/a2-a6,-(sp)
	movem.l	d0/a0,-(sp)
	move.l	4.w,a6
	move.l	a6,_amiga_sysbase
	lea	dosname(pc),a1
	moveq	#0,d0
	jsr	-552(a6)			| OpenLibrary("dos.library", 0)
	move.l	d0,_amiga_dosbase
	beq.s	no_dos
	jsr	_intro				| intro.c: the first hunk of the program, a BPTR, or 0
	move.l	d0,program
	movem.l	(sp)+,d0/a0
	move.l	program,d1
	beq.s	no_program
	lsl.l	#2,d1
	move.l	d1,a1
	jsr	4(a1)
	move.l	d0,-(sp)
	move.l	program,d1
	move.l	_amiga_dosbase,a6
	jsr	-156(a6)			| UnLoadSeg
	move.l	a6,a1
	move.l	4.w,a6
	jsr	-414(a6)			| CloseLibrary
	move.l	(sp)+,d0
	movem.l	(sp)+,d2-d7/a2-a6
	rts

no_dos:
	movem.l	(sp)+,d0/a0
no_program:
	moveq	#20,d0				| RETURN_FAIL
	movem.l	(sp)+,d2-d7/a2-a6
	rts

dosname:
	.asciz	"dos.library"
	.even

| amigaos.s has these two for the program itself; the calls behind them are the same.
	.globl	_amiga_call
_amiga_call:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	48(sp),a6
	move.l	52(sp),d7
	movem.l	56(sp),d0-d5
	movem.l	80(sp),a0-a1
	jsr	0(a6,d7.l)
	movem.l	(sp)+,d2-d7/a2-a6
	rts

	.globl	_amiga_tune_server
_amiga_tune_server:
	jsr	_amiga_tune_tick
	lea	0xdff000,a0
	moveq	#0,d0
	rts

	.globl	_amiga_next_hunk
_amiga_next_hunk:
	lea	start,a0
	move.l	-(a0),d0
	lsl.l	#2,d0
	rts

	.section .data
	.even
	.globl	_amiga_sysbase, _amiga_dosbase
_amiga_sysbase:	.long	0
_amiga_dosbase:	.long	0
program:	.long	0
