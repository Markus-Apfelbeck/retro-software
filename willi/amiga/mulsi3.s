| mulsi3.s -- the product of two 32-bit numbers modulo 2^32, which GCC calls for on the 68000. The program has it in
| tests/m68k/libc.c; the intro, without a library, has it here. GCC 13 calls it there, GCC 14 does not, and then the link
| leaves this section out.
|
| GNU as, Motorola syntax (--register-prefix-optional). Our own code, MIT licence.

	.section .text.mulsi3,"ax"
	.globl	___mulsi3
___mulsi3:
	move.w	4(sp),d0			| a's high half by b's low half
	mulu.w	10(sp),d0
	move.w	6(sp),d1			| and a's low half by b's high half:
	mulu.w	8(sp),d1
	add.w	d1,d0				| of both only the low 16 bits count, in the high half
	swap	d0
	clr.w	d0
	move.w	6(sp),d1			| the low halves
	mulu.w	10(sp),d1
	add.l	d1,d0
	rts
