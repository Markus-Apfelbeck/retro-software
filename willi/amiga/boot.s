| boot.s -- the boot block of the disk of CalcSim Chess Amiga 500 (tools/mkadf.py --boot): boot.c with its way in and out.
|
| The ROM reads blocks 0 and 1, checks the sum and calls the code at byte 12 with exec in a6 and an open request for the
| disk in a1. With 0 in d0 it goes on at the address in a0.
|
| GNU as, Motorola syntax (--register-prefix-optional). Our own code, MIT licence.

	.section .text.start,"ax"
	.ascii	"DOS\0"
	.long	0, 880				| mkadf.py sets the sum
	.globl	start
start:
	movem.l	d2-d7/a2-a6,-(sp)
	lea	keys(pc),a0
	move.l	a0,-(sp)
	pea	entry(pc)
	move.l	a1,-(sp)
	move.l	a6,-(sp)
	jsr	_boot(pc)
	lea	16(sp),sp
	move.l	entry(pc),a0
	movem.l	(sp)+,d2-d7/a2-a6
	tst.l	d0
	ble.s	back				| 0: AmigaDOS's own start, a0; below 0: no start
	jsr	-636(a6)			| CacheClearU: the hunks came as data, and a 68040 may hold them back
	move.l	entry(pc),a1
	lea	record(pc),a0
	jmp	(a1)				| the intro's second entry (intro.s)
back:	rts

	.globl	_exec
_exec:	move.l	a6,-(sp)
	movem.l	8(sp),d0/a0-a1/a6		| base, offset, d0, d1: in the order of the registers' numbers
	exg	d0,a6				| a6 the base, d0 the fourth
	move.l	d0,d1
	move.l	a1,d0
	move.l	24(sp),a1
	jsr	0(a6,a0.l)
	move.l	(sp)+,a6
	rts
	.even
entry:	.long	0
record:	.long	0				| Bare (bare.h): no picture yet, and the keys at the end of the block
	.long	0, 0, 0

	.section .keys,"ax"
keys:	.long	0, 0, 0
