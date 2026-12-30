| Written for the 68000 by m68k/gen/native000.py (gen_asm68k.py); do not edit.
| qsearch_tt_68k(alpha, beta, ply, check): search.c qsearch_c() with the table (qs_tt), the same tree.
| Captures come from the generator with their order keys; a victim that delta pruning would drop
| at this point of the node is not generated, and where every victim on the board is too small and no pawn stands
| before its promotion, nothing is. The key names both pieces, so one table read by it gives their values.
| d4 alpha, d5 beta, d6 ply, d7 best (check at first), a6 the move being tried: each level keeps its own.
| a3 squares, a4 the board: the same for the whole recursion, set by the C entry. a5 is not used.
| The frame: 1024 keys (words), 1536 their count - 1, 1538 how many are left, 1540 the value a victim must
| exceed (delta pruning), 1542 the stand pat, 1546 alpha at first, 1550 the static evaluation, 1554 the best
| move or the move of the table, 1558 the table entry.
	.text
	.align 1
	.globl _qsearch_tt_68k
_qsearch_tt_68k:
	moveml #<a2,a3,a4,d2,d3>,-(a7)
	movl _qs_env,a0
	movl (a0),a4
	lea 192(a4),a3
	movl 24(a7),d0
	movl 28(a7),d1
	movl 32(a7),a0
	movl 36(a7),a1
	tstl _stop
	jne Lqs_over
	jbsr Lqs
Lqs_back:
	moveml (a7)+,#<a2,a3,a4,d2,d3>
	rts
Lqs_over:
	addqb #8,_node_tick
	jcc Lqs_ov1
	addl #32,_nodes+4
	jcc Lqs_ov1
	addql #1,_nodes
Lqs_ov1:
	moveq #0,d0
	jra Lqs_back
Lqs_poll:
	addl #32,_nodes+4
	jcc Lqs_nc
	addql #1,_nodes
Lqs_nc:
	movl _qs_env+48,a0
	jsr (a0)
	tstl _stop
	jeq Lqs_np
	jra Lqs_ret0
Lqs_few:
	tstb 1615(a4)
	jne Lqs_mat
	tstb 1647(a4)
	jne Lqs_mat
	movb 1627(a4),d0
	orb 1659(a4),d0
	orb 1631(a4),d0
	orb 1663(a4),d0
	jne Lqs_mat
	movw 1042(a4),d0
	addw 1046(a4),d0
	subqw #4,d0
	jne Lqs_ret0
	movl a4,-(a7)
	movl _qs_env+56,a0
	jsr (a0)
	addql #4,a7
	tstl d0
	jeq Lqs_mat
	jra Lqs_ret0
| qsearch_child_68k_r: the node after the move d2, which the caller has NOT made; the rest as above, the check exact. It comes
| back with the board as it was; or, if it had to make the move, one word behind the return address, and the caller takes the
| move back. A special move, a check, the ply limit, few men, a right to castle that goes: these are made at once (Lqc_full).
| a6 is the move here until the node goes on as any other.
	.globl _qsearch_child_68k_r
_qsearch_child_68k_r:
Lqc:
	moveml #<a6,d4,d5,d6,d7>,-(a7)
	lea -1562(a7),a7
	movl d0,d4
	movl d1,d5
	movl a0,d6
	movl a1,d7
	movl d2,a6
	addqb #8,_node_tick
	jcs Lqc_poll
Lqc_np:
	tstl d7
	jne Lqc_full
	movl a6,d0
	andl #0x3dc000,d0
	jne Lqc_full
	cmpw #126,d6
	jge Lqc_full
	movw 1042(a4),d0
	addw 1046(a4),d0
	cmpw #5,d0
	jle Lqc_full
	movl a6,d0
	moveq #127,d1
	andw d0,d1
	addw d1,d1
	addw d1,d1
	moveq #0,d2
	movw d0,d2
	lsrw #5,d2
	andw #0x1fc,d2
	moveq #0,d3
	movw 2(a3,d1),d3
	moveq #0,d0
	movw 2(a3,d2),d0
	tstw 1562(a4)
	jne Lqc_rights
Lqc_key:
	rorw #5,d3
	lea _piece_sq,a1
	addw d2,d2
	addw d2,d2
	addw d1,d1
	addw d1,d1
	movl a1,a0
	addl d3,a1
	lea 0(a1,d2),a2
	addl d1,a1
	movl 1572(a4),d1
	tstw d0
	jeq Lqc_quiet
	rorw #5,d0
	addl d0,a0
	addl d2,a0
	movl (a0)+,d3
	eorl d3,d1
	movl (a0),d0
Lqc_quiet:
	movl (a1)+,d3
	eorl d3,d1
	movl (a2)+,d3
	eorl d3,d1
	movl _z_side_lo,d3
	eorl d3,d1
	movl 1576(a4),d3
	eorl d0,d3
	movl (a1)+,d2
	eorl d2,d3
	movl (a2)+,d2
	eorl d2,d3
	movl _z_side_hi,d2
	eorl d2,d3
	cmpw #127,1566(a4)
	jne Lqc_ep
Lqc_known:
	movl d1,(a7)
	movl d3,4(a7)
	movl d4,1546(a7)
	andl _tt_mask,d1
	asll #3,d1
	movl _tt_table,a0
	addl d1,a0
	addl d1,d1
	addl d1,a0
	movl a0,1558(a7)
	cmpl (a0),d3
	jeq Lqc_p0
Lqc_p1:
	lea 12(a0),a0
	cmpl (a0),d3
	jne Lqc_miss
	tstb 4(a0)
	jne Lqc_hit
Lqc_miss:
	clrl 1554(a7)
	movw 2(a7),d1
	movw d1,d0
	andw #0x1ffe,d1
	andw #0x6000,d0
	jne Lqc_mp
	andw #0x0ffe,d1
	addw #0x2000,d1
Lqc_mp:
	lea _net_memo,a0
	addw d1,a0
	addw d1,d1
	addw d1,a0
	cmpl (a0)+,d3
	jne Lqc_net
	movw (a0),d0
	extl d0
Lqc_val:
	movl d0,1550(a7)
Lqc_stand:
	cmpl d5,d0
	jge Lqs_out
	movl d0,1542(a7)
	movl a6,d0
	jbsr _make_move_68k_r
	addql #2,1582(a7)
	movl 1542(a7),d0
	jra Lqs_open
Lqc_net:
	movb 1675(a4),-(a7)
	movw (a7)+,d1
	andw #0x1f00,d1
	cmpw #0x1f00,d1
	jeq Lqc_full
	lea _net_ring,a1
	addw d1,a1
	movl 1576(a4),d2
	cmpl 4(a1),d2
	jne Lqc_full
	movl a6,d0
	btst #17,d0
	jeq Lqc_ask
	cmpw #4,1590(a4)
	jls Lqc_full
	movw 1046(a4),d1
	tstb 899(a4)
	jeq Lqc_w
	movw 1042(a4),d1
Lqc_w:
	cmpw #2,d1
	jls Lqc_full
Lqc_ask:
	movl d3,-(a0)
	movl a7,a2
	jbsr _net_peek_68k_r
	jra Lqc_val
Lqc_ep:
	moveq #7,d0
	andw 1566(a4),d0
	addw d0,d0
	addw d0,d0
	lea _z_ep_lo,a0
	movl 0(a0,d0),d2
	eorl d2,d1
	lea _z_ep_hi,a0
	movl 0(a0,d0),d2
	eorl d2,d3
	jra Lqc_known
Lqc_rights:
	btst #2,d3
	jeq Lqc_r1
	btst #0,d3
	jeq Lqc_r2
Lqc_r1:
	btst #2,d0
	jeq Lqc_key
	btst #0,d0
	jne Lqc_key
Lqc_r2:
	lea _castle_mask,a0
	exg d3,a1
	movw 1562(a4),d3
	andw 2(a0,d1),d3
	andw 2(a0,d2),d3
	cmpw 1562(a4),d3
	exg d3,a1
	jeq Lqc_key
Lqc_full:
	movl a6,d0
	jbsr _make_move_68k_r
	addql #2,1582(a7)
	jra Lqs_sx
Lqc_poll:
	addl #32,_nodes+4
	jcc Lqc_nc
	addql #1,_nodes
Lqc_nc:
	movl _qs_env+48,a0
	jsr (a0)
	tstl _stop
	jeq Lqc_np
	jra Lqs_ret0
Lqc_p0:
	tstb 4(a0)
	jeq Lqc_p1
Lqc_hit:
	movl #0x1fffff,d1
	andl 4(a0),d1
	movl d1,1554(a7)
	movw 8(a0),d0
	extl d0
	cmpw #29000,d0
	jlt Lqc_h1
	subl d6,d0
	jra Lqc_h2
Lqc_h1:
	cmpw #-29000,d0
	jgt Lqc_h2
	addl d6,d0
Lqc_h2:
	movb 4(a0),d2
	andb #3,d2
	movw 10(a0),d1
	extl d1
	movl d1,1550(a7)
	subqb #2,d2
	jgt Lqs_out
	jeq Lqc_hlow
	cmpl d4,d0
	jle Lqs_out
	cmpl d1,d0
	jlt Lqc_stand
	movl d1,d0
	jra Lqc_stand
Lqc_hlow:
	cmpl d5,d0
	jge Lqs_out
	cmpl d1,d0
	jgt Lqc_stand
	movl d1,d0
	jra Lqc_stand
	.globl _qsearch_tt_68k_r
_qsearch_tt_68k_r:
Lqs:
	moveml #<a6,d4,d5,d6,d7>,-(a7)
	lea -1562(a7),a7
	movl d0,d4
	movl d1,d5
	movl a0,d6
	movl a1,d7
	addqb #8,_node_tick
	jcs Lqs_poll
Lqs_np:
Lqs_sx:
	movw 1042(a4),d0
	addw 1046(a4),d0
	subqw #4,d0
	jle Lqs_few
Lqs_mat:
	cmpw #126,d6
	jge Lqs_deep
	tstl d7
	jne Lqs_ck
Lqs_quiet:
	movl d4,1546(a7)
	movl 1572(a4),d0
	andl _tt_mask,d0
	asll #3,d0
	movl _tt_table,a0
	addl d0,a0
	addl d0,d0
	addl d0,a0
	movl a0,1558(a7)
	movl 1576(a4),d0
	cmpl (a0),d0
	jeq Lqs_p0
Lqs_p1:
	lea 12(a0),a0
	cmpl (a0),d0
	jne Lqs_miss
	tstb 4(a0)
	jne Lqs_hit
Lqs_miss:
	clrl 1554(a7)
	jbsr _net_eval_68k_r
	movl d0,1550(a7)
Lqs_stand:
	cmpl d5,d0
	jge Lqs_out
	movl d0,1542(a7)
Lqs_open:
	cmpl _search_stack_low,a7
	jcs Lqs_out
	movl d0,d7
	moveq #0x7e,d2
	movl d4,d1
	subl d0,d1
	jgt Lqs_below
	movl d0,d4
	moveq #0,d1
Lqs_below:
	subl #200,d1
	cmpl #100,d1
	jge Lqs_delta
Lqs_gen:
	movw d1,1540(a7)
	movl d2,d0
	movl a7,a0
	lea 1024(a7),a1
	jbsr _gen_captures_keys_68k_r
	subqw #1,d0
	jmi Lqs_best
	movw d0,1536(a7)
	movw d0,1538(a7)
	movl 1554(a7),d1
	jne Lqs_tt
Lqs_loop:
	lea 1024(a7),a1
	movw 1536(a7),d3
	movw (a1)+,d0
	movl a1,a0
	subqw #1,d3
	jcs Lqs_sn
Lqs_scan:
	cmpw (a1)+,d0
	dbgt d3,Lqs_scan
	jle Lqs_sn
	movw -2(a1),d0
	movl a1,a0
	dbra d3,Lqs_scan
Lqs_sn:
	movw #0x7fff,-(a0)
	movl a0,d1
	subl a7,d1
	addl d1,d1
	lea -2048(a7),a1
	movl 0(a1,d1),a6
	subw #17,d0
	jlt Lqs_legal
	addw d0,d0
	addw d0,d0
	lea Lqs_val,a0
	movl 0(a0,d0.w),d2
	movw d2,d3
	swap d2
	cmpw 1540(a7),d2
	jle Lqs_best
	cmpw d2,d3
	jle Lqs_legal
	movl a6,d0
	moveq #0,d1
	movw d0,d1
	andw #0x3f80,d1
	lsrw #5,d1
	lea 2(a3,d1),a1
	moveq #127,d1
	andw d0,d1
	addw d1,d1
	addw d1,d1
	lea 2(a3,d1),a2
	jbsr _see_go_68k_r
	tstl d0
	jeq Lqs_next
Lqs_legal:
	movl a6,d0
	jbsr _legal_not_in_check_68k_r
	tstl d0
	jeq Lqs_next
	movl a6,d0
	jbsr _gives_check_68k_r
	movl d0,a1
	movl a6,d2
	movl d6,a0
	addqw #1,a0
	movl d5,d0
	negl d0
	movl d4,d1
	negl d1
	jbsr Lqc
	bras Lqs_same_board
	movl d0,-(a7)
	jbsr _unmake_move_68k_r
	movl (a7)+,d0
Lqs_same_board:
	negl d0
	tstl _stop
	jne Lqs_ret0
	cmpl d7,d0
	jle Lqs_next
	movl d0,d7
	cmpl d4,d0
	jle Lqs_next
	movl d0,d4
	movl a6,1554(a7)
	cmpl d5,d0
	jge Lqs_best
	subl 1542(a7),d0
	subl #200,d0
	cmpl #1000,d0
	jle Lqs_need
	movw #1000,d0
Lqs_need:
	movw d0,1540(a7)
Lqs_next:
	subqw #1,1538(a7)
	jpl Lqs_loop
Lqs_best:
	movl 1558(a7),a0
	moveq #2,d1
	cmpl d5,d7
	jge Lqs_sb
	moveq #3,d1
	cmpl 1546(a7),d7
	jgt Lqs_sb
	moveq #1,d1
Lqs_sb:
	movl 1554(a7),d2
	movl 1576(a4),d0
	cmpl (a0),d0
	jne Lqs_s1
	tstb 4(a0)
	jne Lqs_same
Lqs_s1:
	lea 12(a0),a1
	cmpl (a1),d0
	jne Lqs_s2
	tstb 4(a1)
	jeq Lqs_s2
	movl a1,a0
Lqs_same:
	cmpb #4,4(a0)
	jcs Lqs_keep
	movb 5(a0),d3
	andb #0xe0,d3
	cmpb _tt_age+3,d3
	jeq Lqs_stored
Lqs_keep:
	tstl d2
	jne Lqs_put
	movl 4(a0),d2
	andl #0x1fffff,d2
	jra Lqs_put
Lqs_s2:
	tstb 4(a0)
	jeq Lqs_put
	movb 5(a0),d3
	andb #0xe0,d3
	cmpb _tt_age+3,d3
	jne Lqs_put
	movl a1,a0
Lqs_put:
	movl d0,(a0)+
	lslw #8,d1
	orb _tt_age+3,d1
	swap d1
	clrw d1
	orl d1,d2
	movl d2,(a0)+
	movl d7,d0
	cmpw #29000,d0
	jlt Lqs_m1
	addl d6,d0
	jra Lqs_m2
Lqs_m1:
	cmpw #-29000,d0
	jgt Lqs_m2
	subl d6,d0
Lqs_m2:
	movw d0,(a0)+
	movw 1552(a7),(a0)+
Lqs_stored:
	movl d7,d0
Lqs_out:
	lea 1562(a7),a7
	moveml (a7)+,#<a6,d4,d5,d6,d7>
	rts
Lqs_ret0:
	moveq #0,d0
	jra Lqs_out
Lqs_deep:
	jbsr _net_eval_68k_r
	jra Lqs_out
Lqs_ck:
	jpl Lqs_ev
	movl a4,-(a7)
	movl _qs_env+60,a0
	jsr (a0)
	addql #4,a7
	tstl d0
	jeq Lqs_quiet
Lqs_ev:
	cmpl _search_stack_low,a7
	jcs Lqs_deep
	pea 1460(a7)
	movl a4,-(a7)
	jbsr _check_info_68k
	addql #8,a7
	movl a7,a0
	movl a0,-(a7)
	pea 1464(a7)
	movl a4,-(a7)
	jbsr _gen_evasions_68k
	lea 12(a7),a7
	tstl d0
	jmi Lqs_egen
Lqs_ehave:
	jeq Lqs_emate
	subqw #1,d0
	movw d0,1536(a7)
	movw d0,1538(a7)
	movw d0,d3
	movl a7,a0
	lea 1024(a7),a1
Lqs_ek:
	movl (a0)+,d0
	btst #17,d0
	jne Lqs_ecap
	movw #127,(a1)+
Lqs_ekn:
	dbra d3,Lqs_ek
	movl #-32000,d7
Lqs_eloop:
	lea 1024(a7),a1
	movw 1536(a7),d3
	movw (a1)+,d0
	movl a1,a0
	subqw #1,d3
	jcs Lqs_esn
Lqs_escan:
	cmpw (a1)+,d0
	dbgt d3,Lqs_escan
	jle Lqs_esn
	movw -2(a1),d0
	movl a1,a0
	dbra d3,Lqs_escan
Lqs_esn:
	movw #0x7fff,-(a0)
	movl a0,d1
	subl a7,d1
	addl d1,d1
	lea -2048(a7),a1
	movl 0(a1,d1),a6
	movl a6,d0
	jbsr _gives_check_68k_r
	movl d0,-(a7)
	movl a6,d0
	jbsr _make_move_68k_r
	movl (a7)+,a1
	movl d6,a0
	addqw #1,a0
	movl d5,d0
	negl d0
	movl d4,d1
	negl d1
	jbsr Lqs
	negl d0
	movl d0,-(a7)
	jbsr _unmake_move_68k_r
	movl (a7)+,d0
	tstl _stop
	jne Lqs_ret0
	cmpl d7,d0
	jle Lqs_enext
	movl d0,d7
	cmpl d4,d0
	jle Lqs_enext
	movl d0,d4
	cmpl d5,d0
	jge Lqs_out
Lqs_enext:
	subqw #1,1538(a7)
	jpl Lqs_eloop
	movl d7,d0
	jra Lqs_out
Lqs_emate:
	movl #-30000,d0
	addl d6,d0
	jra Lqs_out
Lqs_egen:
	movl a7,a0
	movl a0,-(a7)
	pea 1464(a7)
	movl a4,-(a7)
	jbsr _gen_legal_ci
	lea 12(a7),a7
	tstl d0
	jra Lqs_ehave
Lqs_ecap:
	moveq #1,d2
	btst #18,d0
	jne Lqs_eep
	movw d0,d1
	andw #0x3f80,d1
	lsrw #5,d1
	movw 2(a3,d1.w),d2
	andw #7,d2
Lqs_eep:
	lslw #4,d2
	moveq #127,d1
	andw d0,d1
	addw d1,d1
	addw d1,d1
	movw 2(a3,d1.w),d1
	andw #7,d1
	subw d2,d1
	addw #96,d1
	movw d1,(a1)+
	jra Lqs_ekn
Lqs_p0:
	tstb 4(a0)
	jeq Lqs_p1
Lqs_hit:
	movl #0x1fffff,d1
	andl 4(a0),d1
	movl d1,1554(a7)
	movw 8(a0),d0
	extl d0
	cmpw #29000,d0
	jlt Lqs_h1
	subl d6,d0
	jra Lqs_h2
Lqs_h1:
	cmpw #-29000,d0
	jgt Lqs_h2
	addl d6,d0
Lqs_h2:
	movb 4(a0),d2
	andb #3,d2
	movw 10(a0),d1
	extl d1
	movl d1,1550(a7)
	subqb #2,d2
	jgt Lqs_out
	jeq Lqs_hlow
	cmpl d4,d0
	jle Lqs_out
	cmpl d1,d0
	jlt Lqs_stand
	movl d1,d0
	jra Lqs_stand
Lqs_hlow:
	cmpl d5,d0
	jge Lqs_out
	cmpl d1,d0
	jgt Lqs_stand
	movl d1,d0
	jra Lqs_stand
Lqs_delta:
Lqs_dl:
	cmpl #1000,d1
	jle Lqs_dc
	movw #1000,d1
Lqs_dc:
	tstl 1554(a7)
	jne Lqs_gen
	moveq #0x7c,d2
	cmpw #320,d1
	jlt Lqs_gen
	moveq #0x78,d2
	cmpw #330,d1
	jlt Lqs_gen
	moveq #0x70,d2
	lea 1643(a4),a0
	tstb 899(a4)
	jeq Lqs_dw
	lea -32(a0),a0
Lqs_dw:
	movb 20(a0),d0
	cmpw #500,d1
	jge Lqs_dq
	orb 16(a0),d0
	jne Lqs_gen
	jra Lqs_d7
Lqs_dq:
	moveq #0x60,d2
	cmpw #900,d1
	jge Lqs_d7
	tstb d0
	jne Lqs_gen
Lqs_d7:
	tstb 899(a4)
	jne Lqs_d7b
	moveq #1,d0
	cmpb 387(a3),d0
	jeq Lqs_gen
	cmpb 391(a3),d0
	jeq Lqs_gen
	cmpb 395(a3),d0
	jeq Lqs_gen
	cmpb 399(a3),d0
	jeq Lqs_gen
	cmpb 403(a3),d0
	jeq Lqs_gen
	cmpb 407(a3),d0
	jeq Lqs_gen
	cmpb 411(a3),d0
	jeq Lqs_gen
	cmpb 415(a3),d0
	jeq Lqs_gen
	jra Lqs_best
Lqs_d7b:
	moveq #9,d0
	cmpb 67(a3),d0
	jeq Lqs_gen
	cmpb 71(a3),d0
	jeq Lqs_gen
	cmpb 75(a3),d0
	jeq Lqs_gen
	cmpb 79(a3),d0
	jeq Lqs_gen
	cmpb 83(a3),d0
	jeq Lqs_gen
	cmpb 87(a3),d0
	jeq Lqs_gen
	cmpb 91(a3),d0
	jeq Lqs_gen
	cmpb 95(a3),d0
	jeq Lqs_gen
	jra Lqs_best
Lqs_tt:
	clrl 1554(a7)
	movl a7,a0
	lea 1024(a7),a1
Lqs_ttl:
	cmpl (a0)+,d1
	jeq Lqs_ttf
	addql #2,a1
	dbra d0,Lqs_ttl
	jra Lqs_loop
Lqs_ttf:
	movw #-1,(a1)
	jra Lqs_loop
	.globl _qs_value
_qs_value:
Lqs_val:
	.word 900,100
	.word 900,320
	.word 900,330
	.word 900,500
	.word 900,900
	.word 900,20000
	.word 900,0
	.word 900,0
	.word 900,0
	.word 900,0
	.word 900,0
	.word 900,0
	.word 900,0
	.word 900,0
	.word 900,0
	.word 900,0
	.word 500,100
	.word 500,320
	.word 500,330
	.word 500,500
	.word 500,900
	.word 500,20000
	.word 500,0
	.word 500,0
	.word 500,0
	.word 500,0
	.word 500,0
	.word 500,0
	.word 500,0
	.word 500,0
	.word 500,0
	.word 500,0
	.word 330,100
	.word 330,320
	.word 330,330
	.word 330,500
	.word 330,900
	.word 330,20000
	.word 330,0
	.word 330,0
	.word 330,0
	.word 330,0
	.word 330,0
	.word 330,0
	.word 330,0
	.word 330,0
	.word 330,0
	.word 330,0
	.word 320,100
	.word 320,320
	.word 320,330
	.word 320,500
	.word 320,900
	.word 320,20000
	.word 320,0
	.word 320,0
	.word 320,0
	.word 320,0
	.word 320,0
	.word 320,0
	.word 320,0
	.word 320,0
	.word 320,0
	.word 320,0
	.word 100,100
	.word 100,320
	.word 100,330
	.word 100,500
	.word 100,900
	.word 100,20000
	.word 100,0
	.word 100,0
	.word 100,0
	.word 100,0
	.word 100,0
	.word 100,0
	.word 100,0
	.word 100,0
	.word 100,0
