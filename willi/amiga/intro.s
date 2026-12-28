| intro.s -- the intro's entry from the AmigaDOS CLI (amiga/intro.c). It runs on the CLI's own stack, and then calls the
| program that it has loaded with the registers the CLI gave, so the argument line is that program's.
|
| GNU as, Motorola syntax (--register-prefix-optional). Our own code, MIT licence.

	.section .text.start,"ax"
	.globl	start
start:
	bra.w	from_cli
| Entered here by the boot block (boot.c) on a machine without AmigaDOS: a0 the Bare record, which moves into what stays.
	lea	record(pc),a1
	moveq	#3,d0
copy:	move.l	(a0)+,(a1)+
	dbra	d0,copy
	lea	record(pc),a0
	move.l	a0,_amiga_bare
	move.l	4.w,a6
	move.l	a6,_amiga_sysbase
	movem.l	d2-d7/a2-a6,-(sp)
	movem.l	d0/a0,-(sp)
	bra.s	go
from_cli:
	movem.l	d2-d7/a2-a6,-(sp)
	movem.l	d0/a0,-(sp)
	move.l	4.w,a6
	move.l	a6,_amiga_sysbase
	lea	dosname(pc),a1
	moveq	#0,d0
	jsr	-552(a6)			| OpenLibrary("dos.library", 0)
	move.l	d0,_amiga_dosbase
	beq.w	no_dos
go:	jsr	_intro				| intro.c: the first hunk of the program, a BPTR, or 0
	move.l	d0,d4
	beq.w	no_program
	move.l	_amiga_dosbase,d5
	tst.l	_intro_known
	beq.s	run
| All that is left of the intro while the program runs is this first piece: its BSS and the rest of its code hunk go back
| to the system. Before a hunk's contents stand the next hunk (a BPTR) and, before that, the size to free.
	move.l	4.w,a6
	lea	start(pc),a2
	move.l	-(a2),d0
	clr.l	(a2)
	lsl.l	#2,d0
	move.l	d0,a1
	move.l	-(a1),d0
	jsr	-210(a6)			| FreeMem
	move.l	-(a2),d0
	sub.l	#keep-start+8,d0
	move.l	#keep-start+8,(a2)
	lea	keep(pc),a1
	jsr	-210(a6)
run:
	movem.l	(sp)+,d0/a0
	move.l	d4,-(sp)
	move.l	d5,-(sp)
	lsl.l	#2,d4
	move.l	d4,a1
	tst.l	d5				| no AmigaDOS: the other entry, a0 the record; it does not come back
	bne.s	call_it
	jmp	8(a1)
call_it:
	jsr	4(a1)
	move.l	d0,d2
	move.l	(sp)+,a6
	move.l	(sp)+,d1
	jsr	-156(a6)			| UnLoadSeg
	move.l	a6,a1
	move.l	4.w,a6
	jsr	-414(a6)			| CloseLibrary
	move.l	d2,d0
	movem.l	(sp)+,d2-d7/a2-a6
	rts

no_program:
	tst.l	_amiga_bare
	beq.s	no_dos
	move.l	4.w,a6
restart:
	jsr	-726(a6)			| ColdReboot(), in exec since version 36
	bra.s	restart
no_dos:
	movem.l	(sp)+,d0/a0
	moveq	#20,d0				| RETURN_FAIL
	movem.l	(sp)+,d2-d7/a2-a6
	rts

dosname:
	.asciz	"dos.library"
	.globl	_intro_name			| of its screen: screen.c looks for it when the rest is gone
_intro_name:
	.asciz	"willi.intro"
	.balign	4,0
record:	.long	0, 0, 0, 0			| Bare (bare.h)
	.balign	8,0
keep:					| a multiple of 8 from the hunk's block, as exec frees memory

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

| bare.c: input.device calls its handlers with the list of events in a0 and takes in d0 what is left of it: none. And the server of the
| vertical blank, as the tune's.
	.globl	_amiga_input_handler
_amiga_input_handler:
	move.l	a0,-(sp)
	jsr	_amiga_input_events
	addq.l	#4,sp
	moveq	#0,d0
	rts

	.globl	_amiga_field_server
_amiga_field_server:
	jsr	_amiga_field_count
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
	.globl	_amiga_bare, _amiga_sysbase, _amiga_dosbase
_amiga_sysbase:	.long	0
_amiga_bare:	.long	0
_amiga_dosbase:	.long	0
