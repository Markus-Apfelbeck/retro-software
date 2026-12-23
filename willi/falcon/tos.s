| tos.s -- the Falcon program's entry from the desktop, the step into the operating system, and the two
| routines that TOS calls at interrupts.
|
| GEMDOS starts a program at its first byte with the address of its basepage at 4(sp) and all free memory in
| its hands; the entry keeps the program's own part (basepage, text, data, BSS, whose end is the stack) and
| gives the rest back with Mshrink (The Atari Compendium, 2.11 and 2.12).
|
| GNU as, Motorola syntax (--register-prefix-optional). Our own code, MIT licence.

	.section .text.start,"ax"
	.globl	start
start:
	move.l	4(sp),a5			| the basepage
	lea	_willi_stack_top,sp
	move.l	a5,_tos_basepage
	move.l	sp,d0
	sub.l	a5,d0
	move.l	d0,-(sp)
	move.l	a5,-(sp)
	clr.w	-(sp)
	move.w	#0x4a,-(sp)			| Mshrink
	trap	#1
	lea	12(sp),sp
	jsr	_tos_main			| tos.c; does not come back

| long tos_call(long trap, const void *args, long bytes): the arguments of a GEMDOS (1), BIOS (13) or
| XBIOS (14) call, laid out as they stand on the stack, the call's number first. TOS may change d0 to d2
| and a0 to a2, GCC expects d2 and a2 back.
	.globl	_tos_call
_tos_call:
	link	a6,#0
	movem.l	d2/a2,-(sp)
	move.l	16(a6),d0
	move.l	12(a6),a0
	add.l	d0,a0
	lsr.l	#1,d0
	bra.s	2f
1:	move.w	-(a0),-(sp)
2:	dbra	d0,1b
	move.l	8(a6),d0
	cmp.w	#1,d0
	beq.s	3f
	cmp.w	#13,d0
	beq.s	4f
	trap	#14
	bra.s	5f
3:	trap	#1
	bra.s	5f
4:	trap	#13
5:	movem.l	-8(a6),d2/a2
	unlk	a6
	rts

| const void *const *tos_fonts(void): Line-A $A000, the system's font headers (Compendium, 8.11)
	.globl	_tos_fonts
_tos_fonts:
	movem.l	d2/a2,-(sp)
	.word	0xa000
	move.l	a1,a0				| GCC takes a pointer from a0
	movem.l	(sp)+,d2/a2
	rts

| short *tos_line_a(void): the address of Line-A's variables (Compendium, 8.3 to 8.5)
	.globl	_tos_line_a
_tos_line_a:
	movem.l	d2/a2,-(sp)
	.word	0xa000
	movem.l	(sp)+,d2/a2
	rts

| The keyboard processor's mouse packets (KBDVECS, mousevec: the packet's address in a0) and the vertical
| blank (a slot of the VBL queue). Every register is kept.
	.globl	_tos_mousevec, _tos_vbl
_tos_mousevec:
	movem.l	d0-d2/a0-a2,-(sp)
	move.l	a0,-(sp)
	jsr	_mouse_packet			| screen.c
	addq.l	#4,sp
	movem.l	(sp)+,d0-d2/a0-a2
	rts
_tos_vbl:
	movem.l	d0-d2/a0-a2,-(sp)
	jsr	_vertical_blank			| screen.c
	movem.l	(sp)+,d0-d2/a0-a2
	rts
