| x68os.s -- the X68000 program's entry from Human68k, and the system's calls as C functions (GCC's m68k
| convention: arguments on the stack; d0, d1, a0 and a1 free to change; results in d0).
|
| Pages are those of the Programmer's Manual of Sharp's C compiler PRO-68K 2.0. Human68k starts a program in user
| mode (7.1, page 649) with a0 the program's memory block, a1 the end of its BSS, a2 its command line (a byte with
| the length, the characters, a zero), a4 the entry; the block reaches to the end of the free memory. The entry
|   - puts the stack at the end of the BSS, where tools/elf2x.py has left MACHINE_STACK bytes for it;
|   - gives the memory behind the program back (SETBLOCK, page 174), so that MALLOC finds some;
|   - goes to supervisor mode for the whole run (SUPER, page 117), because the graphics memory at $C00000 answers
|     no other; the stack stays where it is, so it carries the interrupts as well.
|
| GNU as, Motorola syntax (--register-prefix-optional). Our own code, MIT licence.

	.section .text.start,"ax"
	.globl	start
start:
	move.l	a1,sp
	move.l	a2,command_line
	lea	16(a0),a0
	sub.l	a0,a1
	move.l	a1,-(sp)
	move.l	a0,-(sp)
	.short	0xff4a				| SETBLOCK(block, length)
	addq.l	#8,sp
	clr.l	-(sp)
	.short	0xff20				| SUPER(0): supervisor mode, the old SSP in d0
	addq.l	#4,sp
	move.l	d0,user_ssp
	lea	_x68_bss_start,a0
	lea	_x68_bss_end,a1
	bra.s	2f
1:	clr.l	(a0)+
2:	cmp.l	a1,a0
	bcs.s	1b
	move.l	command_line,a0
	moveq	#0,d0
	move.b	(a0)+,d0
	move.l	d0,-(sp)
	move.l	a0,-(sp)
	jsr	_machine_run			| sys.c
	move.l	d0,-(sp)			| main()'s result, and no way back from the call it falls into:
	clr.l	-(sp)				| (a short branch to the next instruction does not exist)

| void machine_exit(int status): user mode again, then EXIT2 (page 181), from any depth of the stack
	.globl	_machine_exit
_machine_exit:
	move.l	4(sp),d2
	move.l	user_ssp,-(sp)
	.short	0xff20				| SUPER(SSP)
	addq.l	#4,sp
	move.w	d2,-(sp)
	.short	0xff4c				| EXIT2(status)

| long x68_read(long handle, void *to, long n), long x68_write(long handle, const void *from, long n):
| READ and WRITE (pages 160, 161); the handle is a word
	.globl	_x68_read, _x68_write
_x68_read:
	move.l	12(sp),-(sp)
	move.l	12(sp),-(sp)
	move.w	14(sp),-(sp)
	.short	0xff3f
	lea	10(sp),sp
	rts
_x68_write:
	move.l	12(sp),-(sp)
	move.l	12(sp),-(sp)
	move.w	14(sp),-(sp)
	.short	0xff40
	lea	10(sp),sp
	rts

| long x68_malloc(unsigned long n), x68_mfree(void *block): MALLOC and MFREE (pages 172, 173); negative: an error
	.globl	_x68_malloc, _x68_mfree
_x68_malloc:
	move.l	4(sp),-(sp)
	.short	0xff48
	addq.l	#4,sp
	rts
_x68_mfree:
	move.l	4(sp),-(sp)
	.short	0xff49
	addq.l	#4,sp
	rts

| long x68_conctrl(long mode, long value): CONCTRL (pages 122 to 127) for its modes with one word
	.globl	_x68_conctrl
_x68_conctrl:
	move.w	10(sp),-(sp)
	move.w	8(sp),-(sp)
	.short	0xff23
	addq.l	#4,sp
	rts

| long x68_iocs(long number, long d1, long d2, void *a1): a call of the machine's ROM, TRAP #15 (page 249)
	.globl	_x68_iocs, _x68_iocs_d1
_x68_iocs:
	movem.l	d2-d7/a2-a6,-(sp)		| 11 longs: the arguments start at 48
	movem.l	48(sp),d0-d2
	move.l	60(sp),a1
	trap	#15
	move.l	d1,_x68_iocs_d1
	movem.l	(sp)+,d2-d7/a2-a6
	rts

| In the data, not the BSS: set before the BSS is cleared.
	.section .data
	.even
_x68_iocs_d1:	.long	0
command_line:	.long	0
user_ssp:	.long	0
