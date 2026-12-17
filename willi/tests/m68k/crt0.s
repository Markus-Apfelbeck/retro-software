| crt0.s: the entry of Willi's freestanding 68k test build. tools/m68k-run starts the program
| here in supervisor mode with argc at (sp) and argv at 4(sp); main's result is the exit status.
| GNU as, Motorola syntax (--register-prefix-optional). Our own code, MIT licence.
	.section .text.start,"ax"
	.globl	start
start:
	move.l	4(sp),-(sp)		| argv
	move.l	4(sp),-(sp)		| argc: the push moved the old (sp) to 4(sp)
	jsr	_main
	addq.l	#8,sp
	move.l	d0,d1			| exit(status)
	moveq	#1,d0
	trap	#0
1:	bra.s	1b			| not reached: the runner ends the run at the call
