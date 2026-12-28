| amigaos.s -- the A500 program's entry from the AmigaDOS CLI, and the AmigaOS calls that
| amigaos.c makes, each as a C function (GCC's m68k convention: arguments on the stack; d0, d1,
| a0 and a1 free to change; results in d0).
|
| The CLI enters the first hunk at its first byte with the argument line in a0 (its length in
| d0) and a stack of the CLI's size (4,000 bytes unless a Stack command raised it; the disk of
| this program carries none). The engine needs about 64 KB of stack in a search (the 512 KB runs
| of tests/m68k/run.py), so the entry allocates STACK_BYTES and moves the stack pointer there,
| with the task's tc_SPLower and tc_SPUpper set to match; amiga_return puts both back.
|
| The library vector offsets are those of the Amiga ROM Kernel Reference Manual's include files
| (exec/exec_lib, dos/dos_lib), which Kickstart 1.2 and 1.3 provide:
|   exec: OpenLibrary -552, CloseLibrary -414, AllocMem -198, FreeMem -210, AvailMem -216,
|         FindTask -294, SetSignal -306, AddTask -282, RemTask -288, Forbid -132
|   (those of the drawn board stand in screen.c)
|   dos:  Read -42, Write -48, Input -54, Output -60, DateStamp -192, Delay -198
|
| GNU as, Motorola syntax (--register-prefix-optional). Our own code, MIT licence.

	.equ	STACK_BYTES, 98304		| 96 KB: the 512 KB runs' deepest 64,100 bytes and a margin
	.equ	TC_SPLOWER, 58			| struct Task (exec/tasks.h)
	.equ	TC_SPUPPER, 62
	.equ	MEMF_PUBLIC, 1

	.section .text.start,"ax"
	.globl	start
start:
	bra.w	from_cli
| Entered here by the intro on a machine without AmigaDOS: a0 the Bare record (bare.h). There is no way back but a restart.
	move.l	a0,_amiga_bare
	lea	bare_line(pc),a0
	move.l	a0,_amiga_arg_line
	moveq	#6,d0
	move.l	d0,_amiga_arg_len
	move.l	4.w,a6
	move.l	a6,_amiga_sysbase
	bra.s	own_stack
from_cli:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	sp,cli_sp
	move.l	a0,_amiga_arg_line
	move.l	d0,_amiga_arg_len
	move.l	4.w,a6
	move.l	a6,_amiga_sysbase
	lea	dosname(pc),a1
	moveq	#0,d0
	jsr	-552(a6)			| OpenLibrary("dos.library", 0)
	move.l	d0,_amiga_dosbase
	beq.w	no_dos
own_stack:
	move.l	#STACK_BYTES,d0
	moveq	#MEMF_PUBLIC,d1
	jsr	-198(a6)			| AllocMem
	move.l	d0,stack_mem
	beq.s	no_stack
	sub.l	a1,a1
	jsr	-294(a6)			| FindTask(NULL): this process
	move.l	d0,a0
	move.l	TC_SPLOWER(a0),old_lower
	move.l	TC_SPUPPER(a0),old_upper
	move.l	stack_mem,d1
	move.l	d1,TC_SPLOWER(a0)
	add.l	#STACK_BYTES,d1
	move.l	d1,TC_SPUPPER(a0)
	move.l	d1,sp
	jsr	_amiga_main			| amigaos.c: the arguments, main(), the clean-up
	move.l	d0,-(sp)			| main's result is amiga_return's argument
	bsr.w	_amiga_return			| does not come back

no_stack:
	move.l	#STACK_BYTES,-(sp)		| amigaos.c: what is missing, said on the CLI's own stack
	jsr	_amiga_no_memory
	addq.l	#4,sp
	move.l	_amiga_sysbase,a6
	tst.l	_amiga_bare
	bne.s	restart
	move.l	_amiga_dosbase,a1
	jsr	-414(a6)			| CloseLibrary
no_dos:
	moveq	#20,d0				| RETURN_FAIL
	movem.l	(sp)+,d2-d7/a2-a6
	rts

| amiga_return(status): back to the CLI from any depth (main's end, exit()): the CLI's stack
| and the task's bounds again, the stack and dos.library given back, status as the return code.
	.globl	_amiga_return
_amiga_return:
	move.l	4(sp),d0
	move.l	d0,exit_status
	move.l	_amiga_sysbase,a6
	tst.l	_amiga_bare
	bne.s	restart
	sub.l	a1,a1
	jsr	-294(a6)			| FindTask(NULL)
	move.l	d0,a0
	move.l	cli_sp,sp
	move.l	old_lower,TC_SPLOWER(a0)
	move.l	old_upper,TC_SPUPPER(a0)
	move.l	stack_mem,a1
	move.l	#STACK_BYTES,d0
	jsr	-210(a6)			| FreeMem
	move.l	_amiga_dosbase,a1
	jsr	-414(a6)			| CloseLibrary
	move.l	exit_status,d0
	movem.l	(sp)+,d2-d7/a2-a6
	rts

restart:
	jsr	-726(a6)			| ColdReboot(), in exec since version 36
	bra.s	restart

dosname:
	.asciz	"dos.library"
bare_line:
	.ascii	"board\n"
	.even

| ---- dos.library ----

| long amiga_read(long fh, void *buf, long len); long amiga_write(long fh, const void *buf, long len)
	.globl	_amiga_read
_amiga_read:
	movem.l	d2-d3/a6,-(sp)
	movem.l	16(sp),d1-d3
	move.l	_amiga_dosbase,a6
	jsr	-42(a6)
	movem.l	(sp)+,d2-d3/a6
	rts

	.globl	_amiga_write
_amiga_write:
	movem.l	d2-d3/a6,-(sp)
	movem.l	16(sp),d1-d3
	move.l	_amiga_dosbase,a6
	jsr	-48(a6)
	movem.l	(sp)+,d2-d3/a6
	rts

| long amiga_input(void); long amiga_output(void): the CLI's file handles
	.globl	_amiga_input
_amiga_input:
	move.l	a6,-(sp)
	move.l	_amiga_dosbase,a6
	jsr	-54(a6)
	move.l	(sp)+,a6
	rts

	.globl	_amiga_output
_amiga_output:
	move.l	a6,-(sp)
	move.l	_amiga_dosbase,a6
	jsr	-60(a6)
	move.l	(sp)+,a6
	rts

| void amiga_datestamp(long ds[3]): days since 1 Jan 1978, minutes, ticks (1/50 s)
	.globl	_amiga_datestamp
_amiga_datestamp:
	move.l	a6,-(sp)
	move.l	8(sp),d1
	move.l	_amiga_dosbase,a6
	jsr	-192(a6)
	move.l	(sp)+,a6
	rts

| void amiga_delay(long ticks): the process sleeps for so many 1/50 s
	.globl	_amiga_delay
_amiga_delay:
	move.l	a6,-(sp)
	move.l	8(sp),d1
	move.l	_amiga_dosbase,a6
	jsr	-198(a6)
	move.l	(sp)+,a6
	rts

| ---- exec.library ----

| void amiga_add_child(struct Task *task): the task starts at child_entry
	.globl	_amiga_add_child
_amiga_add_child:
	movem.l	a2-a3/a6,-(sp)
	move.l	16(sp),a1
	lea	child_entry(pc),a2
	sub.l	a3,a3				| no other end than the one below
	move.l	_amiga_sysbase,a6
	jsr	-282(a6)			| AddTask
	movem.l	(sp)+,a2-a3/a6
	rts

child_entry:
	jsr	_amiga_child_body
	move.l	_amiga_sysbase,a6
	jsr	-132(a6)			| Forbid: ends with the task
	moveq	#1,d0
	move.l	d0,_amiga_child_ended
	sub.l	a1,a1
	jsr	-288(a6)			| RemTask(NULL): does not come back

| unsigned long amiga_allocmem(unsigned long size, unsigned long requirements): the address, or 0
	.globl	_amiga_allocmem
_amiga_allocmem:
	move.l	a6,-(sp)
	movem.l	8(sp),d0-d1
	move.l	_amiga_sysbase,a6
	jsr	-198(a6)
	move.l	(sp)+,a6
	rts

| void amiga_freemem(unsigned long address, unsigned long size)
	.globl	_amiga_freemem
_amiga_freemem:
	move.l	a6,-(sp)
	move.l	8(sp),a1
	move.l	12(sp),d0
	move.l	_amiga_sysbase,a6
	jsr	-210(a6)
	move.l	(sp)+,a6
	rts

| unsigned long amiga_availmem(unsigned long requirements)
	.globl	_amiga_availmem
_amiga_availmem:
	move.l	a6,-(sp)
	move.l	8(sp),d1
	move.l	_amiga_sysbase,a6
	jsr	-216(a6)
	move.l	(sp)+,a6
	rts

| unsigned long amiga_setsignal(unsigned long new, unsigned long mask): the signals before
	.globl	_amiga_setsignal
_amiga_setsignal:
	move.l	a6,-(sp)
	movem.l	8(sp),d0-d1
	move.l	_amiga_sysbase,a6
	jsr	-306(a6)
	move.l	(sp)+,a6
	rts

| ---- any library ----

| unsigned long amiga_call(unsigned long base, long offset, long d0, long d1, long d2, long d3,
|                          long d4, long d5, unsigned long a0, unsigned long a1):
| the routine at a library's vector offset, with these registers (screen.c, the drawn board)
	.globl	_amiga_call
_amiga_call:
	movem.l	d2-d7/a2-a6,-(sp)		| 11 longs: the arguments start at 48
	move.l	48(sp),a6
	move.l	52(sp),d7
	movem.l	56(sp),d0-d5
	movem.l	80(sp),a0-a1
	jsr	0(a6,d7.l)
	movem.l	(sp)+,d2-d7/a2-a6
	rts

| The tune's server in the chain of the vertical blank (sound.c). C keeps d2-d7 and a2-a6; a server hands the chain
| on with Z set, and a0 has to be the custom chips' base for the servers behind it.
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

| unsigned long amiga_next_hunk(void): the BSS hunk's place in the segment list that LoadSeg made: the long before a hunk
| holds a quarter of the next one's address
	.globl	_amiga_next_hunk
_amiga_next_hunk:
	lea	start,a0
	move.l	-(a0),d0
	lsl.l	#2,d0
	rts

| unsigned long amiga_stack_base(void): the lowest address of the program's own stack
	.globl	_amiga_stack_base
_amiga_stack_base:
	move.l	stack_mem,d0
	rts

| In the data, not the BSS: amiga_main clears the BSS before main() (the loader's clearing is
| not relied on), and these are set before it.
	.section .data
	.even
	.globl	_amiga_bare, _amiga_sysbase, _amiga_dosbase, _amiga_arg_line, _amiga_arg_len
	.globl	_amiga_stack_bytes, _amiga_child_ended
_amiga_stack_bytes:	.long	STACK_BYTES
_amiga_child_ended:	.long	0
_amiga_sysbase:	.long	0
_amiga_bare:	.long	0
_amiga_dosbase:	.long	0
_amiga_arg_line:	.long	0
_amiga_arg_len:	.long	0
cli_sp:		.long	0
stack_mem:	.long	0
old_lower:	.long	0
old_upper:	.long	0
exit_status:	.long	0
