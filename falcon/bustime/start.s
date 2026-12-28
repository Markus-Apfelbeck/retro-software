| start.s -- BUSTIME's entry from GEMDOS, the system calls and the timed loops.
| GNU as, Motorola syntax (--register-prefix-optional), 68030. MIT licence, see LICENSE at the top of the repository.

	.section .text.start,"ax"
	.globl	start
start:
	move.l	4(sp),a5			| the basepage
	lea	stack_top,sp
	move.l	sp,d0
	sub.l	a5,d0
	move.l	d0,-(sp)
	move.l	a5,-(sp)
	clr.w	-(sp)
	move.w	#0x4a,-(sp)			| Mshrink: the rest of the memory goes back
	trap	#1
	lea	12(sp),sp
	jsr	bustime
	clr.w	-(sp)				| Pterm0
	trap	#1

	.text
| long trap_call(long trap, const short *words, long count): the words stand as on the stack, the call's number first
	.globl	trap_call
trap_call:
	link	a6,#0
	movem.l	d2/a2,-(sp)
	move.l	16(a6),d0
	move.l	12(a6),a0
	lea	(a0,d0.l*2),a0
	bra.s	2f
1:	move.w	-(a0),-(sp)
2:	dbra	d0,1b
	move.l	8(a6),d0
	cmp.w	#1,d0
	beq.s	3f
	trap	#14
	bra.s	4f
3:	trap	#1
4:	movem.l	-8(a6),d2/a2
	unlk	a6
	rts

| long irq_off(void) and void irq_set(long sr), in supervisor mode
	.globl	irq_off, irq_set
irq_off:
	moveq	#0,d0
	move.w	sr,d0
	move.w	#0x2700,sr
	rts
irq_set:
	move.l	4(sp),d0
	move.w	d0,sr
	rts

| long cache_set(long cacr): sets the 68030's cache control register, returns the old value
	.globl	cache_set
cache_set:
	movec	cacr,d0
	move.l	4(sp),d1
	movec	d1,cacr
	rts

| void timers_start(void): timer A counts 200 and timer B 4 periods of 2.4576 MHz a step, both down from 256.
| long timers_read(void): stops both; returns A in the upper and B in the lower word.
	.globl	timers_start, timers_read
timers_start:
	lea	0xfffffa00,a0
	clr.b	0x19(a0)
	clr.b	0x1b(a0)
	clr.b	0x1f(a0)
	clr.b	0x21(a0)
	move.b	#7,0x19(a0)
	move.b	#1,0x1b(a0)
	rts
timers_read:
	lea	0xfffffa00,a0
	clr.b	0x1b(a0)
	clr.b	0x19(a0)
	moveq	#0,d0
	move.b	0x1f(a0),d0
	swap	d0
	move.b	0x21(a0),d0
	rts

| void loop_NAME(void *memory, long turns): 16 equal instructions a turn. Each fits into the instruction cache.
	.macro	timed name, body
	.globl	loop_\name
	.balign	16
loop_\name:
	move.l	4(sp),a0
	move.l	8(sp),d0
	subq.l	#1,d0
	moveq	#0,d1
	.balign	16
1:
	.rept	16
	\body
	.endr
	dbra	d0,1b
	rts
	.endm

	timed	register, "add.l d1,d1"
	timed	readword, "move.w (a0)+,d1"
	timed	readlong, "move.l (a0)+,d1"
	timed	writelong, "move.l d1,(a0)+"
	timed	nop, "nop"
