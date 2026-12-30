| Written for the 68000 by m68k/gen/native000.py (gen_asm68k.py); do not edit.
| search_68k(alpha, beta, depth, ply, verify, check): search.c search() below the root, the same tree. m68k/gen/search000.py
| says what a node with the window alpha, alpha + 1 leaves out; Lsp is the entry of the others, with beta in a0.
| a3 squares, a4 the board, a5 the list the moves come from, a6 the entry of this ply in pd[], whose move is the one being
| tried; d4 alpha, d5 the evaluation, then the best value, d6 depth, d7 ply. Lse, the entry of the recursion: d0 alpha,
| d1 depth (1 or more), d2 check, d3 256 if a pass is allowed + verify; a6 and d7 those of the parent; the value in d0.
	.text
	.align 1
	.globl _search_68k
_search_68k:
	moveml #<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>,-(a7)
	movl _qs_env,a0
	movl (a0),a4
	lea 192(a4),a3
	movl 60(a7),d7
	subql #1,d7
	movl d7,d0
	lsll #4,d0
	lea _pd,a6
	addl d0,a6
	movl #256,d3
	orw 66(a7),d3
	movl 48(a7),d0
	movl 52(a7),a0
	movl 56(a7),d1
	movl 68(a7),d2
	movl a0,d4
	subl d0,d4
	subql #1,d4
	jne Lse_c1
	jbsr Lse_ask
	jra Lse_c2
Lse_c1:
	jbsr Lsp
Lse_c2:
	moveml (a7)+,#<a2,a3,a4,a5,a6,d2,d3,d4,d5,d6,d7>
	rts
| where a search may follow one that was stopped: the node counts, no more
Lse_askq:
	tstl _stop
	jeq _qsearch_tt_68k_r
	jra Lse_as0
Lse_ask:
	tstl _stop
	jeq Lse
Lse_as0:
	addqb #8,_node_tick
	jcc Lse_as1
	addl #32,_nodes+4
	jcc Lse_as1
	addql #1,_nodes
Lse_as1:
	moveq #0,d0
	rts
| node_tick counts the nodes by eights: its carry is the 32nd, where the long words take them and the clock is asked (search.c)
Lse_poll:
	addl #32,_nodes+4
	jcc Lse_nc
	addql #1,_nodes
Lse_nc:
	movl _qs_env+48,a0
	jsr (a0)
	tstl _stop
	jeq Lse_np
	jra Lse_ret0
Lse_still:
	cmpw #100,d0
	jcc Lse_ret0
	movw 1674(a4),d1
	cmpw d1,d0
	jls Lse_st1
	movw d1,d0
Lse_st1:
	subqw #4,d0
	jcs Lse_nr
	lsrw #1,d0
	movl a4,a0
	addl 1608(a4),a0
	lea -216(a0),a0
	movl 1572(a4),d1
	movl 1576(a4),d2
Lse_st2:
	cmpl (a0),d1
	jeq Lse_st4
Lse_st3:
	lea -120(a0),a0
	dbra d0,Lse_st2
	jra Lse_nr
Lse_st4:
	cmpl 4(a0),d2
	jne Lse_st3
	jra Lse_ret0
Lse_few:
	tstb 1615(a4)
	jne Lse_mat
	tstb 1647(a4)
	jne Lse_mat
	movb 1627(a4),d0
	orb 1659(a4),d0
	orb 1631(a4),d0
	orb 1663(a4),d0
	jne Lse_mat
	movw 1042(a4),d0
	addw 1046(a4),d0
	subqw #4,d0
	jne Lse_ret0
	movl a4,-(a7)
	jbsr _insufficient_material
	addql #4,a7
	tstl d0
	jeq Lse_mat
	jra Lse_ret0
Lse_mate:
	movl #-30000,d0
	addl d7,d0
	cmpl d0,d4
	jlt Lse_ret
	movl #29999,d0
	subl d7,d0
	cmpl d0,d4
	jlt Lse_nm
	movl d4,d0
	jra Lse_ret
Lse_leaf:
	jbsr _net_eval_68k_r
	jra Lse_ret
Lse_ck:
	movl _root_depth,d0
	addl d0,d0
	addql #8,d0
	cmpl d0,d7
	jge Lse_probe
	addql #1,d6
	movw #1,6(a7)
	jra Lse_probe
Lse:
	moveml #<a5,a6,d4,d5,d6,d7>,-(a7)
	lea -4340(a7),a7
	lea 16(a6),a6
	addql #1,d7
	movl d0,d4
	movl d1,d6
	movw d2,28(a7)
	movw d3,2(a7)
	orw #256,d3
	movw d3,4(a7)
	clrl 6(a7)
	clrw 30(a7)
	addqb #8,_node_tick
	jcs Lse_poll
Lse_np:
	cmpl _search_stack_floor,a7
	jcs Lse_leaf
	movw 1570(a4),d0
	cmpw #4,d0
	jcc Lse_still
Lse_nr:
	movw 1042(a4),d0
	addw 1046(a4),d0
	subqw #4,d0
	jle Lse_few
Lse_mat:
	movw d4,d0
	addw #29000,d0
	cmpw #58000,d0
	jhi Lse_mate
Lse_nm:
	cmpw #124,d7
	jge Lse_leaf
	lea 3316(a7),a0
	movl a0,72(a7)
	clrl 160(a7)
	clrl 164(a7)
	tstw 28(a7)
	jne Lse_ck
Lse_probe:
	movl 1572(a4),d0
	andl _tt_mask,d0
	lsll #3,d0
	movl _tt_table,a0
	addl d0,a0
	addl d0,d0
	addl d0,a0
	movl a0,64(a7)
	movl 1576(a4),d0
	cmpl (a0),d0
	jeq Lse_p0
Lse_p1:
	lea 12(a0),a0
	cmpl (a0),d0
	jne Lse_miss
	tstb 4(a0)
	jne Lse_hit
Lse_miss:
	clrl 44(a7)
	tstw 28(a7)
	jne Lse_nostat
	jbsr _net_eval_68k_r
	movl d0,d5
	movw d0,12(a7)
	jra Lse_eval
Lse_p0:
	tstb 4(a0)
	jeq Lse_p1
Lse_hit:
	movl #0x1fffff,d0
	andl 4(a0),d0
	movl d0,44(a7)
	movw 8(a0),d0
	cmpw #29000,d0
	jlt Lse_h1
	subw d7,d0
	jra Lse_h2
Lse_h1:
	cmpw #-29000,d0
	jgt Lse_h2
	addw d7,d0
Lse_h2:
	moveq #0,d2
	movb 4(a0),d2
	moveq #3,d1
	andb d2,d1
	lsrw #2,d2
	cmpw d6,d2
	jlt Lse_shal
	cmpb #2,d1
	jgt Lse_tcut
	jeq Lse_tlow
	cmpw d4,d0
	jgt Lse_shal
Lse_tcut:
	movl 44(a7),8(a6)
	extl d0
	jra Lse_ret
Lse_tlow:
	cmpw d4,d0
	jgt Lse_tcut
Lse_shal:
	tstw 28(a7)
	jne Lse_nostat
	movw 10(a0),d5
	extl d5
	movw d5,12(a7)
	subqb #2,d1
	jgt Lse_eval
	jeq Lse_elow
	cmpw d5,d0
	jge Lse_eval
	cmpw #-29000,d0
	jle Lse_eval
	movw d0,d5
	extl d5
	jra Lse_eval
Lse_elow:
	cmpw d5,d0
	jle Lse_eval
	cmpw #29000,d0
	jge Lse_eval
	movw d0,d5
	extl d5
Lse_eval:
	movw d5,10(a7)
	cmpw d4,d5
	jle Lse_low
	cmpw #6,d6
	jgt Lse_null
	movw d6,d1
	addw d1,d1
	lea Lse_rfp,a0
	movw d5,d0
	subw 0(a0,d1.w),d0
	cmpw d4,d0
	jle Lse_null
	cmpw #-29000,d4
	jlt Lse_null
	cmpw #28999,d4
	jge Lse_null
Lse_rfe:
	movl d5,d0
	jra Lse_ret
Lse_null:
	cmpw #2,d6
	jlt Lse_picker
	tstb 2(a7)
	jeq Lse_picker
	lea 1618(a4),a0
	tstb 899(a4)
	jeq Lse_nw
	lea 32(a0),a0
Lse_nw:
	movw (a0),d0
	orw 4(a0),d0
	orw 8(a0),d0
	orw 12(a0),d0
	jeq Lse_picker
	movl d6,d1
	lsrl #2,d1
	negl d1
	addl d6,d1
	subql #4,d1
	movw d5,d0
	subw d4,d0
	cmpw #200,d0
	jle Lse_n1
	subql #1,d1
	cmpw #400,d0
	jle Lse_n1
	subql #1,d1
Lse_n1:
	movl a4,a0
	addl 1608(a4),a0
	clrl (a0)+
	clrl (a0)+
	addql #4,a0
	lea 1560(a4),a1
	movl (a1)+,(a0)+
	movl (a1)+,d2
	movl d2,(a0)+
	movl (a1),(a0)+
	clrl (a1)+
	movl (a1)+,d0
	movl d0,(a0)+
	movl (a1),d3
	movl d3,(a0)
	cmpw #127,d2
	jne Lse_nep
Lse_n2:
	movl _z_side_hi,d2
	eorl d2,d3
	movl d3,(a1)
	movl _z_side_lo,d3
	eorl d3,d0
	movl d0,-(a1)
	bchg #0,899(a4)
	addql #1,1672(a4)
	addl #60,1608(a4)
	clrl 12(a6)
	clrl 24(a6)
	movl d4,d0
	notl d0
	tstl d1
	jle Lse_nq
	moveq #0,d2
	moveq #0,d3
	movb 3(a7),d3
	jbsr Lse
Lse_n3:
	bchg #0,899(a4)
	subql #1,1672(a4)
	subl #60,1608(a4)
	movl a4,a0
	addl 1608(a4),a0
	lea 16(a0),a0
	lea 1564(a4),a1
	movl (a0)+,(a1)+
	movl (a0)+,(a1)+
	movl (a0)+,(a1)+
	movl (a0)+,(a1)+
	tstl _stop
	jne Lse_ret0
	negl d0
	cmpw d4,d0
	jle Lse_nfail
	tstb 3(a7)
	jne Lse_verify
	cmpw #29000,d0
	jlt Lse_ret
	movl d4,d0
	addql #1,d0
	jra Lse_ret
Lse_verify:
	cmpw #8,d6
	jge Lse_ver
	lea 1618(a4),a0
	tstb 899(a4)
	jeq Lse_nv1
	lea 32(a0),a0
Lse_nv1:
	tstw 12(a0)
	jne Lse_nvc
	movw (a0),d1
	addw 4(a0),d1
	addw 8(a0),d1
	subqw #2,d1
	jlt Lse_ver
Lse_nvc:
	cmpw #29000,d0
	jlt Lse_ret
	movl d4,d0
	addql #1,d0
	jra Lse_ret
Lse_ver:
	subql #1,d6
	movw #256,4(a7)
	movw #1,8(a7)
	jra Lse_picker
Lse_nfail:
	movl 24(a6),160(a7)
	cmpw #-29000,d0
	jgt Lse_picker
	tstw 6(a7)
	jne Lse_picker
	movl _root_depth,d0
	addl d0,d0
	addql #8,d0
	cmpl d0,d7
	jge Lse_picker
	addql #1,d6
	movw #1,6(a7)
	jra Lse_picker
Lse_nq:
	movl d4,d1
	negl d1
	movl d7,a0
	addql #1,a0
	subl a1,a1
	jbsr _qsearch_tt_68k_r
	jra Lse_n3
Lse_nep:
	movl #127,1564(a4)
	andw #7,d2
	addw d2,d2
	addw d2,d2
	lea _z_ep_lo,a0
	movl 0(a0,d2.w),a0
	exg d3,a0
	eorl d3,d0
	movl a0,d3
	lea _z_ep_hi,a0
	movl 0(a0,d2.w),d2
	eorl d2,d3
	jra Lse_n2
Lse_low:
	cmpw #3,d6
	jgt Lse_picker
	movw d6,d1
	addw d1,d1
	lea Lse_raz,a0
	movw d5,d0
	addw 0(a0,d1.w),d0
	cmpw d4,d0
	jgt Lse_picker
	cmpw #-29000,d4
	jle Lse_picker
	movl d4,d0
	movl d4,d1
	addql #1,d1
	movl d7,a0
	subl a1,a1
	jbsr _qsearch_tt_68k_r
	tstl _stop
	jne Lse_ret0
	cmpw d4,d0
	jle Lse_ret
	jra Lse_picker
Lse_nostat:
	clrw 12(a7)
Lse_picker:
	movw 30(a7),0(a7)
	movl #-32000,d5
	movl 44(a7),d0
	movl d0,48(a7)
	moveq #-5,d1
	addw 1042(a4),d1
	addw 1046(a4),d1
	tstw 1590(a4)
	jne Lse_pi1
	moveq #0,d1
Lse_pi1:
	movw d1,40(a7)
	movl -4(a6),d1
	jeq Lse_nocm
	andw #0x3f80,d1
	lsrw #5,d1
	movw 2(a3,d1.w),d2
	lsrw #2,d1
	andw #15,d2
	lslw #7,d2
	addw d1,d2
	addw d2,d2
	addw d2,d2
	lea _countermove,a0
	movl 0(a0,d2.w),d1
Lse_nocm:
	movl d1,60(a7)
	tstw 28(a7)
	jne Lse_evade
	tstl d0
	jeq Lse_caps
	movl 48(a7),-(a7)
	movl #_no_check,-(a7)
	movl a4,-(a7)
	jbsr _pseudo_legal_68k
	lea 12(a7),a7
	tstl d0
	jeq Lse_nott
	movl 48(a7),d0
	jbsr _legal_not_in_check_68k_r
	tstl d0
	jeq Lse_nott
	movl #Lse_caps,76(a7)
	movl 48(a7),d0
	movl d0,d1
	andl #0x3c000,d1
	jne Lse_ttc
	movl 72(a7),a0
	movl d0,(a0)+
	movl a0,72(a7)
Lse_ttc:
	jra Lse_move
Lse_nott:
	clrl 48(a7)
Lse_caps:
	lea 244(a7),a0
	lea 1268(a7),a1
	moveq #0x7e,d0
	jbsr _gen_captures_keys_68k_r
	clrl 80(a7)
	clrl 84(a7)
	movw d0,18(a7)
	subqw #1,d0
	movw d0,38(a7)
	movl #Lse_cap,76(a7)
Lse_cap:
	subqw #1,18(a7)
	jcs Lse_k1
	lea 1268(a7),a0
	movw 38(a7),d1
	movw (a0)+,d0
	movl a0,a1
	subqw #1,d1
	jcs Lse_ca3
Lse_ca1:
	cmpw (a0)+,d0
	dbgt d1,Lse_ca1
	jle Lse_ca3
	movw -2(a0),d0
	movl a0,a1
	dbra d1,Lse_ca1
Lse_ca3:
	movw #0x7fff,-(a1)
	movl a1,d1
	subl a7,d1
	addl d1,d1
	lea -2292(a7),a0
	movl 0(a0,d1),a5
	cmpl 48(a7),a5
	jeq Lse_cap
	subw #17,d0
	jlt Lse_cprom
	addw d0,d0
	addw d0,d0
	lea _qs_value,a0
	movl 0(a0,d0.w),d2
	movw d2,d3
	swap d2
	cmpw d2,d3
	jle Lse_cl
	movl a5,d0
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
Lse_cs1:
	tstl d0
	jne Lse_cl
	lea 2292(a7),a0
	movl 80(a7),d0
	movl a5,0(a0,d0)
	addql #4,80(a7)
	jra Lse_cap
Lse_cl:
	movl a5,d0
	jbsr _legal_not_in_check_68k_r
	tstl d0
	jeq Lse_cap
	movl a5,d0
	jra Lse_move
Lse_cprom:
	addqw #8,d0
	addqw #1,d0
	jeq Lse_cl
	movw 38(a7),d1
	moveq #8,d2
	lea 1268(a7),a0
Lse_cp1:
	cmpw (a0)+,d2
	dbeq d1,Lse_cp1
	jne Lse_cp2
	addqw #8,d0
	movw d0,(a1)
	movl a0,a1
	moveq #8,d0
	jra Lse_ca3
Lse_cp2:
	movl a5,d0
	moveq #0,d1
	jbsr _see_ge_68k_r
	jra Lse_cs1
Lse_k1:
	movl (a6),d0
	jeq Lse_k1n
	movl d0,d1
	andl #0x3c000,d1
	jne Lse_k1n
	cmpl 48(a7),d0
	jeq Lse_k1n
	movl d0,52(a7)
	movl 52(a7),-(a7)
	movl #_no_check,-(a7)
	movl a4,-(a7)
	jbsr _pseudo_legal_68k
	lea 12(a7),a7
	tstl d0
	jeq Lse_k1n
	movl 52(a7),d0
	jbsr _legal_not_in_check_68k_r
	tstl d0
	jeq Lse_k1n
	movl #Lse_k2,76(a7)
	movl 52(a7),d0
	movl 72(a7),a0
	movl d0,(a0)+
	movl a0,72(a7)
	jra Lse_move
Lse_k1n:
	clrl 52(a7)
Lse_k2:
	movl 4(a6),d0
	jeq Lse_k2n
	movl d0,d1
	andl #0x3c000,d1
	jne Lse_k2n
	cmpl 48(a7),d0
	jeq Lse_k2n
	cmpl 52(a7),d0
	jeq Lse_k2n
	movl d0,56(a7)
	movl 56(a7),-(a7)
	movl #_no_check,-(a7)
	movl a4,-(a7)
	jbsr _pseudo_legal_68k
	lea 12(a7),a7
	tstl d0
	jeq Lse_k2n
	movl 56(a7),d0
	jbsr _legal_not_in_check_68k_r
	tstl d0
	jeq Lse_k2n
	movl #Lse_k3,76(a7)
	movl 56(a7),d0
	movl 72(a7),a0
	movl d0,(a0)+
	movl a0,72(a7)
	jra Lse_move
Lse_k2n:
	clrl 56(a7)
Lse_k3:
	movl 60(a7),d0
	jeq Lse_k3n
	movl d0,d1
	andl #0x3c000,d1
	jne Lse_k3n
	cmpl 48(a7),d0
	jeq Lse_k3n
	cmpl 52(a7),d0
	jeq Lse_k3n
	cmpl 56(a7),d0
	jeq Lse_k3n
	movl d0,60(a7)
	movl 60(a7),-(a7)
	movl #_no_check,-(a7)
	movl a4,-(a7)
	jbsr _pseudo_legal_68k
	lea 12(a7),a7
	tstl d0
	jeq Lse_k3n
	movl 60(a7),d0
	jbsr _legal_not_in_check_68k_r
	tstl d0
	jeq Lse_k3n
	movl #Lse_quiets,76(a7)
	movl 60(a7),d0
	movl 72(a7),a0
	movl d0,(a0)+
	movl a0,72(a7)
	jra Lse_move
Lse_k3n:
	clrl 60(a7)
Lse_quiets:
	pea 168(a7)
	movl a4,-(a7)
	jbsr _check_info_68k
	addql #8,a7
	cmpw #2,d6
	jgt Lse_all
	tstw 30(a7)
	jne Lse_all
	movw 10(a7),d0
	cmpw #1,d6
	jne Lse_q2
	addw #26,d0
	jra Lse_q3
Lse_q2:
	addw #240,d0
Lse_q3:
	cmpw d4,d0
	jgt Lse_all
	cmpw #-29000,d4
	jle Lse_all
	tstw 0(a7)
	jeq Lse_one
	pea 92(a7)
	pea 248(a7)
	pea 176(a7)
	movl a4,-(a7)
	jbsr _gen_undropped
	lea 16(a7),a7
	movl d0,d2
	movl #_history,-(a7)
	pea 88(a7)
	pea 3320(a7)
	pea 60(a7)
	movl d2,-(a7)
	pea 1288(a7)
	pea 268(a7)
	movl a4,-(a7)
	jbsr _pick_quiets_68k
	lea 32(a7),a7
	movw d0,18(a7)
	subqw #1,d0
	movw d0,38(a7)
	lea 244(a7),a5
Lse_rest:
	movl #Lse_kept,76(a7)
Lse_kept:
	subqw #1,18(a7)
	jcs Lse_bad
	jbsr Lse_pick
	movl 72(a7),a0
	movl d0,(a0)+
	movl a0,72(a7)
	jra Lse_move
Lse_one:
	movl #_history,-(a7)
	pea 52(a7)
	pea 252(a7)
	pea 180(a7)
	movl a4,-(a7)
	jbsr _gen_quiets_68k
	lea 20(a7),a7
	tstl d0
	jmi Lse_g1r
	movw d0,18(a7)
	subqw #1,d0
	movw d0,38(a7)
	lea 244(a7),a5
Lse_g1:
	movl #Lse_drop,76(a7)
	subqw #1,18(a7)
	jcs Lse_bad
	jbsr Lse_pick
	movl 72(a7),a0
	movl d0,(a0)+
	movl a0,72(a7)
	jra Lse_move
Lse_drop:
	tstl 164(a7)
	jne Lse_thd
	pea 96(a7)
	movl 896(a4),-(a7)
	movl a4,-(a7)
	jbsr _pieces_en_prise_68k
	lea 12(a7),a7
	movl d0,92(a7)
	addql #1,164(a7)
Lse_thd:
	moveq #0,d2
	lea 1024(a5),a2
	movw 38(a7),d2
	addqw #1,d2
	movl #0,-(a7)
	pea 96(a7)
	movl d2,-(a7)
	movl a2,-(a7)
	movl a5,-(a7)
	movl a4,-(a7)
	jbsr _prune_quiets_68k
	lea 24(a7),a7
	movw d0,18(a7)
	subqw #1,d0
	movw d0,38(a7)
	jra Lse_rest
Lse_all:
	movl #_history,-(a7)
	pea 52(a7)
	pea 252(a7)
	pea 180(a7)
	movl a4,-(a7)
	jbsr _gen_quiets_68k
	lea 20(a7),a7
	tstl d0
	jmi Lse_g2r
	movw d0,18(a7)
	subqw #1,d0
	movw d0,38(a7)
	lea 244(a7),a5
Lse_g2:
	clrw 26(a7)
	movw #32767,d0
	movw d0,14(a7)
	movw d0,16(a7)
	movw #3,20(a7)
	cmpw #3,d6
	jlt Lse_a1
	jne Lse_a0
	movw #10,20(a7)
Lse_a0:
	movw #2,16(a7)
	moveq #63,d0
	cmpw d0,d6
	jge Lse_a2
	movw d6,d0
Lse_a2:
	lslw #6,d0
	movl _search_lmr,a0
	addw d0,a0
	movl a0,88(a7)
	cmpw #4,d6
	jgt Lse_a3
	jra Lse_a4
Lse_a1:
	movw #10,20(a7)
Lse_a4:
	movw d6,d0
	addw d0,d0
	lea Lse_lmp,a0
	movw 0(a0,d0.w),14(a7)
Lse_a3:
	movw #63,36(a7)
	movw 30(a7),d0
	jeq Lse_a5
	movw #32767,14(a7)
	addw d0,36(a7)
	subqw #1,16(a7)
	addql #1,88(a7)
Lse_a5:
	movl #Lse_quiet,76(a7)
Lse_quiet:
	subqw #1,18(a7)
	jcs Lse_bad
	subqw #1,20(a7)
	jmi Lse_sort
	jbsr Lse_pick
Lse_qm:
	movl d0,12(a6)
	jbsr _gives_check_68k_r
	movw d0,24(a7)
	jne Lse_qx
	movw 0(a7),d0
	cmpw 14(a7),d0
	jge Lse_late1
Lse_qr:
	movw 0(a7),d0
	cmpw 16(a7),d0
	jge Lse_reduce
Lse_qx:
	movl 12(a6),d0
	movl 72(a7),a0
	movl d0,(a0)+
	movl a0,72(a7)
	jra Lse_known
Lse_sort:
	cmpw #-1,20(a7)
	jne Lse_srt
	lea 1024(a5),a0
	movl a0,a1
	movl #0x7fffffff,d3
	movl d3,-4(a0)
	movw 38(a7),d1
	addw d1,d1
	addw d1,d1
	movw d1,38(a7)
Lse_so1:
	movl (a0)+,d0
	swap d0
	addqw #1,d0
	jmi Lse_so2
	movw d1,d0
	cmpl d0,d3
	jlt Lse_so3
	movl d0,(a1)+
	movl d0,d3
Lse_so2:
	subqw #4,d1
	jcc Lse_so1
	jra Lse_so6
Lse_so3:
	movl a1,a2
	movl d3,(a1)+
	subql #4,a2
	jra Lse_so5
Lse_so4:
	movl d2,4(a2)
Lse_so5:
	movl -(a2),d2
	cmpl d2,d0
	jgt Lse_so4
	movl d0,4(a2)
	jra Lse_so2
Lse_so6:
	movl a5,a0
	addw 38(a7),a0
	lea 1024(a5),a5
	movl a5,a1
	movw 18(a7),d1
Lse_so7:
	movw 2(a1),d0
	negw d0
	movl 0(a0,d0.w),(a1)+
	dbra d1,Lse_so7
Lse_srt:
	movl (a5)+,d0
	jra Lse_qm
Lse_late1:
	cmpw #-29000,d5
	jle Lse_qr
	tstl 164(a7)
	jne Lse_thl
	pea 96(a7)
	movl 896(a4),-(a7)
	movl a4,-(a7)
	jbsr _pieces_en_prise_68k
	lea 12(a7),a7
	movl d0,92(a7)
	addql #1,164(a7)
Lse_thl:
	tstl 160(a7)
	jne Lse_qr
	tstw 26(a7)
	jne Lse_l1
	addqw #1,26(a7)
	moveq #0,d2
	movl a5,a2
	movw 18(a7),d2
	tstw 20(a7)
	jmi Lse_prs
	lea 1024(a5),a2
	movw 38(a7),d2
	addqw #1,d2
Lse_prs:
	movl #1,-(a7)
	pea 96(a7)
	movl d2,-(a7)
	movl a2,-(a7)
	movl a5,-(a7)
	movl a4,-(a7)
	jbsr _prune_quiets_68k
	lea 24(a7),a7
	movw d0,18(a7)
	subqw #1,d0
	movw d0,38(a7)
Lse_l1:
	movl 12(a6),d0
	moveq #127,d1
	andw d0,d1
	moveq #0,d2
	movw d0,d2
	andw #0x3f80,d2
	lsrw #7,d2
	lea 92(a7),a1
	movl (a1)+,d0
	jeq Lse_aln
	subqw #1,d0
Lse_alt:
	cmpl (a1)+,d1
	dbeq d0,Lse_alt
	jeq Lse_qx
Lse_aln:
	movl 160(a7),d0
	jeq Lse_alx
	moveq #127,d3
	andw d0,d3
	lsrl #7,d0
	andl #127,d0
	cmpw d0,d1
	jeq Lse_qx
	cmpw d3,d2
	jeq Lse_qx
	lea _dir_between+119,a1
	subl d3,a1
	movb 0(a1,d0),d3
	jeq Lse_alx
	cmpb 0(a1,d2),d3
	jne Lse_alx
	lea _dir_between+119,a1
	addl d0,a1
	subl d2,a1
	cmpb (a1),d3
	jeq Lse_qx
Lse_alx:
	movw d1,d3
	addw d3,d3
	addw d3,d3
	movw 2(a3,d3.w),d3
	moveq #7,d0
	andw d3,d0
	subqw #1,d0
	jne Lse_plx
	tstb 899(a4)
	jne Lse_plb
	cmpw #0x50,d2
	jcc Lse_qr
	jra Lse_plx
Lse_plb:
	cmpw #0x30,d2
	jcs Lse_qr
Lse_plx:
	jra Lse_quiet
Lse_reduce:
	tstl 164(a7)
	jne Lse_thr
	pea 96(a7)
	movl 896(a4),-(a7)
	movl a4,-(a7)
	jbsr _pieces_en_prise_68k
	lea 12(a7),a7
	movl d0,92(a7)
	addql #1,164(a7)
Lse_thr:
	movl 12(a6),d0
	moveq #127,d1
	andw d0,d1
	moveq #0,d2
	movw d0,d2
	andw #0x3f80,d2
	lsrw #7,d2
	lea 92(a7),a1
	movl (a1)+,d0
	jeq Lse_arn
	subqw #1,d0
Lse_art:
	cmpl (a1)+,d1
	dbeq d0,Lse_art
	jeq Lse_qx
Lse_arn:
	movl 160(a7),d0
	jeq Lse_arx
	moveq #127,d3
	andw d0,d3
	lsrl #7,d0
	andl #127,d0
	cmpw d0,d1
	jeq Lse_qx
	cmpw d3,d2
	jeq Lse_qx
	lea _dir_between+119,a1
	subl d3,a1
	movb 0(a1,d0),d3
	jeq Lse_arx
	cmpb 0(a1,d2),d3
	jne Lse_arx
	lea _dir_between+119,a1
	addl d0,a1
	subl d2,a1
	cmpb (a1),d3
	jeq Lse_qx
Lse_arx:
	movw d1,d3
	addw d3,d3
	addw d3,d3
	movw 2(a3,d3.w),d3
	moveq #7,d0
	andw d3,d0
	subqw #1,d0
	jne Lse_prx
	tstb 899(a4)
	jne Lse_prb
	cmpw #0x50,d2
	jcc Lse_qx
	jra Lse_prx
Lse_prb:
	cmpw #0x30,d2
	jcs Lse_qx
Lse_prx:
	lslw #7,d3
	addw d2,d3
	addw d3,d3
	addw d3,d3
	lea _history,a0
	movl 0(a0,d3.w),d0
	movw 0(a7),d2
	addqw #1,d2
	cmpw 36(a7),d2
	jle Lse_r1
	movw 36(a7),d2
Lse_r1:
	moveq #0,d1
	movl 88(a7),a0
	movb 0(a0,d2.w),d1
	addw 30(a7),d1
	cmpl #2200,d0
	jle Lse_r2
	subqw #1,d1
	jra Lse_r3
Lse_r2:
	cmpl #-2200,d0
	jge Lse_r3
	addqw #1,d1
Lse_r3:
	tstl 160(a7)
	jeq Lse_r4
	subqw #1,d1
Lse_r4:
	tstw d1
	jge Lse_r5
	moveq #0,d1
Lse_r5:
	movw d6,d2
	subqw #2,d2
	cmpw d2,d1
	jle Lse_r6
	movw d2,d1
Lse_r6:
	movw d1,22(a7)
	movl 12(a6),d0
	movl 72(a7),a0
	movl d0,(a0)+
	movl a0,72(a7)
	tstw 40(a7)
	jle Lse_rd1
	movl d0,d1
	andl #0x3dc000,d1
	jne Lse_rd1
	tstw 22(a7)
	jeq Lse_rd2
	moveq #127,d1
	andw d0,d1
	addw d1,d1
	addw d1,d1
	lea 2(a3,d1.w),a2
	moveq #0,d1
	movw d0,d1
	andw #0x3f80,d1
	lsrw #5,d1
	movl d1,d0
	movw (a2),d2
	movw d2,2(a3,d0.w)
	clrw (a2)
	moveml #<d0,d2,a2>,-(a7)
	bchg #0,899(a4)
	jbsr _threatens_68k_r
	movw d0,d1
	bchg #0,899(a4)
	moveml (a7)+,#<d0,d2,a2>
	clrw 2(a3,d0.w)
	movw d2,(a2)
	tstw d1
	jeq Lse_rd3
	clrw 22(a7)
Lse_rd3:
	movl 12(a6),d0
Lse_rd2:
	movw d6,d1
	subqw #1,d1
	subw 22(a7),d1
	cmpw #6,d1
	jgt Lse_rd4
	jbsr Lse_before
	bras Lse_rd0
	negl d0
	cmpw d4,d0
	jgt Lse_rdx
Lse_rdy:
	addqw #1,0(a7)
	jra Lse_undone
Lse_rdx:
	tstw 22(a7)
	jeq Lse_rdy
	subqb #8,_node_tick
Lse_rd0:
	movl 12(a6),d0
Lse_rd4:
	jbsr _make_move_68k_r
	addqw #1,0(a7)
	jra Lse_tm1
Lse_rd1:
	jbsr _make_move_68k_r
	addqw #1,0(a7)
	tstw 22(a7)
	jeq Lse_tm1
	moveq #0,d0
	movw 14(a6),d0
	andw #0x3f80,d0
	lsrw #5,d0
	jbsr _threatens_68k_r
	jeq Lse_tm1
	clrw 22(a7)
Lse_tm1:
	movl d6,d1
	subql #1,d1
	subw 22(a7),d1
	movl d4,d0
	notl d0
	moveq #0,d2
	movw 4(a7),d3
	jbsr Lse
	negl d0
	cmpw d4,d0
	jle Lse_undo
	tstw 22(a7)
	jeq Lse_undo
	movl d6,d1
	subql #1,d1
	movl d4,d0
	notl d0
	moveq #0,d2
	movw 4(a7),d3
	jbsr Lse_ask
	negl d0
	jra Lse_undo
Lse_move:
	movl d0,12(a6)
	jbsr _gives_check_68k_r
	movw d0,24(a7)
	movl 12(a6),d0
Lse_known:
	cmpw #1,d6
	jeq Lse_horizon
	tstw 40(a7)
	jle Lse_kn1
	tstw 0(a7)
	jmi Lse_kn1
	tstw 24(a7)
	jne Lse_kn1
	movw d6,d1
	subqw #1,d1
	cmpw #6,d1
	jgt Lse_kn1
	jbsr Lse_before
	bras Lse_kn0
	addqw #1,0(a7)
	negl d0
	jra Lse_undone
Lse_kn0:
	movl 12(a6),d0
Lse_kn1:
	jbsr _make_move_68k_r
	addqw #1,0(a7)
	jeq Lse_first
	movl d4,d0
	notl d0
	moveq #0,d2
	movw 24(a7),d2
	movl d6,d1
	subql #1,d1
	movw 4(a7),d3
	jbsr Lse
Lse_back:
	negl d0
Lse_undo:
	movl d0,-(a7)
	jbsr _unmake_move_68k_r
	movl (a7)+,d0
Lse_undone:
	tstl _stop
	jne Lse_halt
	cmpw d5,d0
	jle Lse_next
	cmpw d4,d0
	jgt Lse_over
Lse_best:
	movl d0,d5
	movl 12(a6),68(a7)
Lse_next:
	movl 76(a7),a0
	jmp (a0)
Lse_horizon:
	addqw #1,0(a7)
	jeq Lse_hfirst
	movl d0,d2
	moveq #0,d0
	movw 24(a7),d0
	movl d0,a1
	movl d4,d0
	notl d0
	movl d4,d1
	negl d1
	movl d7,a0
	addql #1,a0
	jbsr _qsearch_child_68k_r
	bras Lse_hsame
	jra Lse_back
Lse_hsame:
	negl d0
	jra Lse_undone
Lse_hfirst:
	jbsr _make_move_68k_r
	jra Lse_first
Lse_first:
	lea _pvlen,a0
	movl d7,d0
	addql #1,d0
	movl d0,d1
	addw d1,d1
	addw d1,d1
	movl d0,0(a0,d1)
	movw 32(a7),d0
	extl d0
	movl d0,d3
	subl d4,d3
	negl d0
	moveq #0,d2
	movw 24(a7),d2
	movl d6,d1
	subql #1,d1
	jeq Lse_wfq
	subql #1,d3
	jeq Lse_wfn
	movl d4,d3
	negl d3
	movl d3,a0
	movw 4(a7),d3
	jbsr Lsp
	jra Lse_wfb
Lse_wfn:
	movw 4(a7),d3
	jbsr Lse
	jra Lse_wfb
Lse_wfq:
	movl d2,a1
	movl d4,d1
	negl d1
	movl d7,a0
	addql #1,a0
	jbsr Lse_askq
Lse_wfb:
	negl d0
	jra Lse_undo
Lse_halt:
	tstw 30(a7)
	jeq Lse_ret0
	tstw 0(a7)
	jeq Lse_ret0
	cmpw d4,d0
	jle Lse_ret0
	cmpw 32(a7),d0
	jge Lse_ret0
	jra Lse_wide
Lse_over:
	tstw 30(a7)
	jeq Lse_cut
	tstw 0(a7)
	jeq Lse_raise
	cmpw 32(a7),d0
	jge Lse_short
Lse_wide:
	movl 12(a6),d0
	jbsr _make_move_68k_r
	lea _pvlen,a0
	movl d7,d0
	addql #1,d0
	movl d0,d1
	addw d1,d1
	addw d1,d1
	movl d0,0(a0,d1)
	movw 32(a7),d0
	extl d0
	movl d0,d3
	subl d4,d3
	negl d0
	moveq #0,d2
	movw 24(a7),d2
	movl d6,d1
	subql #1,d1
	jeq Lse_wwq
	subql #1,d3
	jeq Lse_wwn
	movl d4,d3
	negl d3
	movl d3,a0
	movw 4(a7),d3
	jbsr Lsp
	jra Lse_wwb
Lse_wwn:
	movw 4(a7),d3
	jbsr Lse
	jra Lse_wwb
Lse_wwq:
	movl d2,a1
	movl d4,d1
	negl d1
	movl d7,a0
	addql #1,a0
	jbsr Lse_askq
Lse_wwb:
	negl d0
	movl d0,-(a7)
	jbsr _unmake_move_68k_r
	movl (a7)+,d0
	tstl _stop
	jne Lse_ret0
	cmpw d5,d0
	jle Lse_next
	cmpw d4,d0
	jle Lse_best
	jra Lse_raise
Lse_short:
	lea _pvlen,a0
	movl d7,d1
	addql #1,d1
	movl d1,d2
	addw d2,d2
	addw d2,d2
	movl d1,0(a0,d2)
Lse_raise:
	movl d0,d4
	movl d0,d5
	movl 12(a6),68(a7)
	movl 68(a7),-(a7)
	movl d7,-(a7)
	jbsr _search_line
	addql #8,a7
	cmpw 32(a7),d4
	jlt Lse_next
	jra Lse_cut1
Lsp:
	moveml #<a5,a6,d4,d5,d6,d7>,-(a7)
	lea -4340(a7),a7
	lea 16(a6),a6
	addql #1,d7
	movl d0,d4
	movl d1,d6
	movw a0,32(a7)
	movw d2,28(a7)
	movw d3,2(a7)
	orw #256,d3
	movw d3,4(a7)
	clrl 6(a7)
	movw #-1,30(a7)
	lea _pvlen,a0
	movl d7,d0
	addw d0,d0
	addw d0,d0
	movl d7,0(a0,d0)
	addqb #8,_node_tick
	jcc Lsp_np
	addl #32,_nodes+4
	jcc Lsp_nc
	addql #1,_nodes
Lsp_nc:
	movl _qs_env+48,a0
	jsr (a0)
Lsp_np:
	tstl _stop
	jne Lse_ret0
	cmpl _search_stack_floor,a7
	jcs Lse_leaf
	clrl 8(a6)
	movl a4,-(a7)
	jbsr _search_drawn
	addql #4,a7
	tstl d0
	jne Lse_ret0
	movl #-30000,d0
	addl d7,d0
	cmpl d0,d4
	jge Lsp_m1
	movl d0,d4
Lsp_m1:
	movw #29999,d0
	subw d7,d0
	cmpw 32(a7),d0
	jge Lsp_m2
	movw d0,32(a7)
Lsp_m2:
	movl d4,d0
	cmpw 32(a7),d4
	jge Lse_ret
	cmpw #124,d7
	jge Lse_leaf
	movw d4,34(a7)
	lea 3316(a7),a0
	movl a0,72(a7)
	clrl 160(a7)
	clrl 164(a7)
	tstw 28(a7)
	jeq Lsp_nx
	movl _root_depth,d0
	addl d0,d0
	addql #8,d0
	cmpl d0,d7
	jge Lsp_nx
	addql #1,d6
Lsp_nx:
	movl 1572(a4),d0
	andl _tt_mask,d0
	lsll #3,d0
	movl _tt_table,a0
	addl d0,a0
	addl d0,d0
	addl d0,a0
	movl a0,64(a7)
	clrl 44(a7)
	clrw 12(a7)
	movl 1576(a4),d0
	cmpl (a0),d0
	jne Lsp_p1
	tstb 4(a0)
	jne Lsp_hit
Lsp_p1:
	lea 12(a0),a0
	cmpl (a0),d0
	jne Lsp_miss
	tstb 4(a0)
	jeq Lsp_miss
Lsp_hit:
	movl #0x1fffff,d0
	andl 4(a0),d0
	movl d0,44(a7)
	tstw 28(a7)
	jne Lsp_iid
	movw 10(a0),12(a7)
	jra Lsp_iid
Lsp_miss:
	tstw 28(a7)
	jne Lsp_iid
	jbsr _net_eval_68k_r
	movw d0,12(a7)
Lsp_iid:
	tstl 44(a7)
	jne Lse_picker
	cmpw #5,d6
	jlt Lse_picker
	lea _pvlen,a0
	movl d7,d0
	addw d0,d0
	addw d0,d0
	movl d7,0(a0,d0)
	moveq #0,d2
	movw 28(a7),d2
	moveq #0,d3
	movb 3(a7),d3
	movl d4,d0
	movl d6,d1
	subql #2,d1
	movw 32(a7),a0
	subql #1,d7
	lea -16(a6),a6
	movl a0,d5
	subl d4,d5
	subql #1,d5
	jeq Lsp_i1
	jbsr Lsp
	jra Lsp_i2
Lsp_i1:
	jbsr Lse
Lsp_i2:
	addql #1,d7
	lea 16(a6),a6
	tstl _stop
	jne Lse_ret0
	movl 8(a6),44(a7)
	jra Lse_picker
Lse_evade:
	pea 168(a7)
	movl a4,-(a7)
	jbsr _check_info_68k
	addql #8,a7
	pea 244(a7)
	pea 172(a7)
	movl a4,-(a7)
	jbsr _gen_evasions_68k
	lea 12(a7),a7
	tstl d0
	jpl Lse_e0
	pea 244(a7)
	pea 172(a7)
	movl a4,-(a7)
	jbsr _gen_legal_ci
	lea 12(a7),a7
Lse_e0:
	movw d0,18(a7)
	subqw #1,d0
	movw d0,38(a7)
	lea 244(a7),a5
	movw 38(a7),36(a7)
	jmi Lse_e9
Lse_e1:
	movl (a5)+,d0
	cmpl 48(a7),d0
	jeq Lse_ett
	movl d0,d1
	andl #0x3c000,d1
	jne Lse_esp
	cmpl (a6),d0
	jeq Lse_ek1
	cmpl 4(a6),d0
	jeq Lse_ek2
	cmpl 60(a7),d0
	jeq Lse_ecm
	moveq #127,d1
	andw d0,d1
	addw d1,d1
	addw d1,d1
	movw 2(a3,d1.w),d1
	lslw #8,d1
	addw d1,d1
	lsrw #5,d0
	andw #0x1fc,d0
	addw d0,d1
	lea _history,a0
	movl 0(a0,d1.w),d1
Lse_eput:
	movl d1,1020(a5)
Lse_enx:
	subqw #1,36(a7)
	jcc Lse_e1
	lea 244(a7),a5
Lse_e9:
	movl #Lse_ev,76(a7)
Lse_ev:
	subqw #1,18(a7)
	jcs Lse_end
	jbsr Lse_pick
	movl d0,d1
	andl #0x3c000,d1
	jne Lse_evc
	movl 72(a7),a0
	movl d0,(a0)+
	movl a0,72(a7)
Lse_evc:
	jra Lse_move
Lse_ett:
	movl #2000000000,d1
	jra Lse_eput
Lse_ek1:
	movl #900000000,d1
	jra Lse_eput
Lse_ek2:
	movl #899999999,d1
	jra Lse_eput
Lse_ecm:
	movl #899999998,d1
	jra Lse_eput
Lse_equ:
	movl #1500000000,d1
	jra Lse_eput
Lse_eun:
	movl #-1100000000,d1
	jra Lse_eput
Lse_esp:
	movl d0,d2
	andl #0x1c000,d2
	jeq Lse_eca
	cmpl #0x14000,d2
	jne Lse_eun
	btst #17,d0
	jeq Lse_equ
Lse_eca:
	moveq #1,d3
	btst #18,d0
	jne Lse_eep
	movw d0,d1
	andw #0x3f80,d1
	lsrw #5,d1
	movw 2(a3,d1.w),d3
	andw #7,d3
Lse_eep:
	moveq #127,d1
	andw d0,d1
	addw d1,d1
	addw d1,d1
	movw 2(a3,d1.w),d1
	andw #7,d1
	movw d3,-(a7)
	cmpw d1,d3
	sge 1(a7)
	lslw #4,d3
	subw d1,d3
	extl d3
	tstl d2
	jeq Lse_enp
	addl #1000,d3
	sf 1(a7)
Lse_enp:
	addl #1000000000,d3
	movl d3,1020(a5)
	tstb 1(a7)
	addql #2,a7
	jne Lse_enx
	moveq #0,d1
	jbsr _see_ge_68k_r
	tstl d0
	jne Lse_enx
	subl #2000000000,1020(a5)
	jra Lse_enx
Lse_bad:
	movw 82(a7),18(a7)
	lea 2292(a7),a5
	movl #Lse_bn,76(a7)
Lse_bn:
	subqw #4,18(a7)
	jcs Lse_under
	movl (a5)+,d0
	movl d0,12(a6)
	jbsr _legal_not_in_check_68k_r
	tstl d0
	jeq Lse_bn
	movl 12(a6),d0
	jra Lse_move
Lse_under:
	movw 86(a7),18(a7)
	lea 3316(a7),a5
	movl #Lse_un,76(a7)
Lse_un:
	subqw #1,18(a7)
	jcs Lse_end
	movl -(a5),d0
	jra Lse_move
Lse_end:
	cmpw #-32000,d5
	jeq Lse_nomove
	tstw 8(a7)
	jne Lse_zug
	movl 68(a7),8(a6)
	moveq #1,d1
	tstw 30(a7)
	jeq Lse_store
	cmpw 34(a7),d5
	jle Lse_store
	moveq #3,d1
	jra Lse_store
Lse_zug:
	addql #1,d6
	clrw 8(a7)
	movw #257,4(a7)
	jra Lse_picker
Lse_nomove:
	tstw 28(a7)
	jeq Lse_ret0
	movl #-30000,d0
	addl d7,d0
	jra Lse_ret
Lse_cut:
	movl d0,d5
	movl 12(a6),68(a7)
Lse_cut1:
	movl 68(a7),d0
	movl d0,8(a6)
	movl d0,d1
	andl #0x3c000,d1
	jne Lse_cs
	cmpl (a6),d0
	jeq Lse_u1
	movl (a6),4(a6)
	movl d0,(a6)
Lse_u1:
	movl -4(a6),d1
	jeq Lse_u2
	andw #0x3f80,d1
	lsrw #5,d1
	movw 2(a3,d1.w),d2
	lsrw #2,d1
	andw #15,d2
	lslw #7,d2
	addw d1,d2
	addw d2,d2
	addw d2,d2
	lea _countermove,a0
	movl d0,0(a0,d2.w)
Lse_u2:
	moveq #11,d4
	cmpw d4,d6
	jge Lse_u3
	movw d6,d4
Lse_u3:
	addw d4,d4
	lea Lse_bonus,a0
	movw 0(a0,d4.w),d4
	lea _history,a5
	moveq #127,d1
	andw d0,d1
	addw d1,d1
	addw d1,d1
	movw 2(a3,d1.w),d1
	lslw #8,d1
	addw d1,d1
	lsrw #5,d0
	andw #0x1fc,d0
	addw d0,d1
	lea 0(a5,d1.w),a0
	movw 2(a0),d1
	jeq Lse_u4
	movw d1,d2
	muls d4,d2
	jpl Lse_u4p
	addl #16383,d2
Lse_u4p:
	lsll #2,d2
	swap d2
	subw d2,d1
Lse_u4:
	addw d4,d1
	extl d1
	movl d1,(a0)
	lea 3316(a7),a1
	movl 72(a7),a2
	jra Lse_u7
Lse_u5:
	movl (a1)+,d0
	cmpl 68(a7),d0
	jeq Lse_u7
	moveq #127,d1
	andw d0,d1
	addw d1,d1
	addw d1,d1
	movw 2(a3,d1.w),d1
	lslw #8,d1
	addw d1,d1
	lsrw #5,d0
	andw #0x1fc,d0
	addw d0,d1
	lea 0(a5,d1.w),a0
	movw 2(a0),d1
	jeq Lse_u6
	movw d1,d2
	muls d4,d2
	jpl Lse_u6p
	addl #16383,d2
Lse_u6p:
	lsll #2,d2
	swap d2
	subw d2,d1
Lse_u6:
	subw d4,d1
	extl d1
	movl d1,(a0)
Lse_u7:
	cmpl a2,a1
	jcs Lse_u5
Lse_cs:
	moveq #2,d1
Lse_store:
	movl 64(a7),a0
	movl 1576(a4),d0
	lea 12(a0),a1
	movb _tt_age+3,d2
	moveq #0,d3
	cmpw #63,d6
	jle Lse_s0
	moveq #63,d6
Lse_s0:
	movb 4(a0),d3
	lsrw #2,d3
	movb 5(a0),d4
	andb #0xe0,d4
	cmpl (a0),d0
	jne Lse_s1
	tstb 4(a0)
	jeq Lse_s1
	cmpw d3,d6
	jge Lse_put
	cmpb d4,d2
	jne Lse_put
	cmpb #3,d1
	jeq Lse_put
	movl a1,a0
	jra Lse_put
Lse_s1:
	cmpl (a1),d0
	jne Lse_s2
	tstb 4(a1)
	jeq Lse_s2
	movl a1,a0
	jra Lse_put
Lse_s2:
	cmpb d4,d2
	jne Lse_s3
	cmpw d3,d6
	jge Lse_s3
	movl a1,a0
	jra Lse_put
Lse_s3:
	movl (a0)+,(a1)+
	movl (a0)+,(a1)+
	movl (a0)+,(a1)+
	lea -12(a0),a0
Lse_put:
	movl d0,(a0)+
	lslw #2,d6
	orb d1,d6
	lslw #8,d6
	orb d2,d6
	swap d6
	clrw d6
	orl 68(a7),d6
	movl d6,(a0)+
	movw d5,d0
	cmpw #29000,d0
	jlt Lse_m1
	addw d7,d0
	jra Lse_m2
Lse_m1:
	cmpw #-29000,d0
	jgt Lse_m2
	subw d7,d0
Lse_m2:
	movw d0,(a0)+
	movw 12(a7),(a0)+
	movl d5,d0
Lse_ret:
	lea 4340(a7),a7
	moveml (a7)+,#<a5,a6,d4,d5,d6,d7>
	rts
Lse_ret0:
	moveq #0,d0
	jra Lse_ret
Lse_g1r:
	pea 244(a7)
	pea 172(a7)
	movl a4,-(a7)
	jbsr _gen_legal_ci
	lea 12(a7),a7
	movl d0,d2
	movl #_history,-(a7)
	pea 88(a7)
	pea 3320(a7)
	pea 60(a7)
	movl d2,-(a7)
	pea 1288(a7)
	pea 268(a7)
	movl a4,-(a7)
	jbsr _pick_quiets_68k
	lea 32(a7),a7
	movw d0,18(a7)
	subqw #1,d0
	movw d0,38(a7)
	lea 244(a7),a5
	jra Lse_g1
Lse_g2r:
	pea 244(a7)
	pea 172(a7)
	movl a4,-(a7)
	jbsr _gen_legal_ci
	lea 12(a7),a7
	movl d0,d2
	movl #_history,-(a7)
	pea 88(a7)
	pea 3320(a7)
	pea 60(a7)
	movl d2,-(a7)
	pea 1288(a7)
	pea 268(a7)
	movl a4,-(a7)
	jbsr _pick_quiets_68k
	lea 32(a7),a7
	movw d0,18(a7)
	subqw #1,d0
	movw d0,38(a7)
	lea 244(a7),a5
	jra Lse_g2
Lse_pick:
	movw 42(a7),d0
	lea 1024(a5),a0
	subqw #1,d0
	jlt Lse_pk0
	movl (a0)+,d2
	movl a0,a1
Lse_pk1:
	cmpl (a0)+,d2
	dblt d0,Lse_pk1
	jge Lse_pk2
	movl a0,a1
	movl -4(a0),d2
	dbra d0,Lse_pk1
Lse_pk2:
	lea -1028(a1),a0
	cmpl a5,a0
	jeq Lse_pk0
	moveb #0x80,-4(a1)
	movl (a0),d0
	clrl (a0)
	rts
Lse_pk0:
	subqw #1,42(a7)
	movl (a5)+,d0
	rts
| Lse_before: the node after the plain move d0, which gives no check and has NOT been made: d1 its depth, 1 to 6. It comes back
| one word further with the value in d0, the node counted, or else with nothing done but the
| memo and the next place of the ring filled. Changes d0-d3 and a0-a2.
Lse_before:
	movw d1,-(a7)
	subql #8,a7
	movl d0,d1
	andl #0x3dc000,d1
	jne Lsb_no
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
	jne Lsb_rights
Lsb_key:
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
	jeq Lsb_quiet
	rorw #5,d0
	addl d0,a0
	addl d2,a0
	movl (a0)+,d3
	eorl d3,d1
	movl (a0),d0
Lsb_quiet:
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
	jne Lsb_ep
Lsb_known:
	movl d1,(a7)
	movl d3,4(a7)
	andl _tt_mask,d1
	lsll #3,d1
	movl _tt_table,a0
	addl d1,a0
	addl d1,d1
	addl d1,a0
	cmpl (a0),d3
	jeq Lsb_p0
Lsb_p1:
	lea 12(a0),a0
	cmpl (a0),d3
	jne Lsb_miss
	tstb 4(a0)
	jne Lsb_hit
Lsb_miss:
	movw 2(a7),d1
	movw d1,d0
	andw #0x1ffe,d1
	andw #0x6000,d0
	jne Lsb_mp
	andw #0x0ffe,d1
	addw #0x2000,d1
Lsb_mp:
	lea _net_memo,a0
	addw d1,a0
	addw d1,d1
	addw d1,a0
	cmpl (a0)+,d3
	jne Lsb_net
	movw (a0),d0
Lsb_val:
	movw 8(a7),d1
	addw d1,d1
	lea Lse_rfp,a0
	movw d0,d2
	subw 0(a0,d1.w),d2
	movw d4,d1
	notw d1
	cmpw d1,d2
	jle Lsb_no
Lsb_yes:
	movw d0,d3
	extl d3
	cmpb #0xf7,_node_tick
	jhi Lsb_no
	cmpw #122,d7
	jge Lsb_no
	lea -4372(a7),a0
	cmpl _search_stack_floor,a0
	jcs Lsb_no
	movw d4,d1
	addw #28998,d1
	cmpw #57996,d1
	jhi Lsb_no
	cmpw #98,1570(a4)
	jcc Lsb_no
	movl 12(a6),d0
	btst #17,d0
	jne Lsb_new
	movw 1570(a4),d0
	cmpw #3,d0
	jcs Lsb_new
	movw 1674(a4),d1
	cmpw d1,d0
	jls Lsb_y1
	movw d1,d0
Lsb_y1:
	subqw #3,d0
	jcs Lsb_new
	lsrw #1,d0
	movl a4,a0
	addl 1608(a4),a0
	lea -156(a0),a0
	movl (a7),d1
	movl 4(a7),d2
Lsb_y2:
	cmpl (a0),d1
	jeq Lsb_y4
Lsb_y3:
	lea -120(a0),a0
	dbra d0,Lsb_y2
	jra Lsb_new
Lsb_y4:
	cmpl 4(a0),d2
	jne Lsb_y3
Lsb_no:
	lea 10(a7),a7
	rts
Lsb_new:
	movl d3,d0
	addqb #8,_node_tick
	lea 10(a7),a7
	addql #2,(a7)
	rts
Lsb_p0:
	tstb 4(a0)
	jeq Lsb_p1
Lsb_hit:
	movw 8(a0),d0
	movw d0,d1
	addw #28999,d1
	cmpw #57998,d1
	jhi Lsb_no
	moveq #0,d2
	movb 4(a0),d2
	moveq #3,d1
	andb d2,d1
	lsrw #2,d2
	movw d4,d3
	notw d3
	cmpw 8(a7),d2
	jlt Lsb_shal
	cmpb #2,d1
	jgt Lsb_cut
	jeq Lsb_low
	cmpw d3,d0
	jgt Lsb_shal
Lsb_cut:
	movl 4(a0),d1
	andl #0x1fffff,d1
	movl d1,24(a6)
	jra Lsb_yes
Lsb_low:
	cmpw d3,d0
	jgt Lsb_cut
Lsb_shal:
	movw 10(a0),d2
	subqb #2,d1
	jgt Lsb_stat
	jeq Lsb_elow
	cmpw d2,d0
	jlt Lsb_val
Lsb_stat:
	movw d2,d0
	jra Lsb_val
Lsb_elow:
	cmpw d2,d0
	jgt Lsb_val
	movw d2,d0
	jra Lsb_val
Lsb_net:
	movb 1675(a4),-(a7)
	movw (a7)+,d1
	andw #0x1f00,d1
	cmpw #0x1f00,d1
	jeq Lsb_no
	lea _net_ring,a1
	addw d1,a1
	movl 1576(a4),d2
	cmpl 4(a1),d2
	jne Lsb_no
	movl 12(a6),d0
	btst #17,d0
	jeq Lsb_ask
	cmpw #4,1590(a4)
	jls Lsb_no
	movw 1046(a4),d1
	tstb 899(a4)
	jeq Lsb_w
	movw 1042(a4),d1
Lsb_w:
	cmpw #2,d1
	jls Lsb_no
Lsb_ask:
	movl d3,-(a0)
	movl a7,a2
	jbsr _net_peek_68k_r
	jra Lsb_val
Lsb_ep:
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
	jra Lsb_known
Lsb_rights:
	btst #2,d3
	jeq Lsb_r1
	btst #0,d3
	jeq Lsb_r2
Lsb_r1:
	btst #2,d0
	jeq Lsb_key
	btst #0,d0
	jne Lsb_key
Lsb_r2:
	lea _castle_mask,a0
	exg d3,a1
	movw 1562(a4),d3
	andw 2(a0,d1),d3
	andw 2(a0,d2),d3
	cmpw 1562(a4),d3
	exg d3,a1
	jeq Lsb_key
	jra Lsb_no
Lse_rfp:
	.word 0,46,92,138,184,230,276
Lse_raz:
	.word 0,145,290,435
Lse_bonus:
	.word 0,32,128,288,512,800,1152,1568,2048,2592,3200,3872
Lse_lmp:
	.word 0,8,6,10,10
| threatens_68k_r: see.c threatens() after a quiet move: d0 four times the square of the man that moved, the other side to move;
| 1 or 0 back in d0, with the flags. A knight, bishop, rook or queen of the other side that is dearer than the man settles it at
| once; the others wait on the stack, and only if there is no dearer one it is asked whether they are defended (attacked_68k_r), one
| by one. A line ends at its first man. a0 the cell of the man, a1 the one looked at, a2 the stack; d1 what stands there, d2 a bit for each
| code of the knights to queens of the other side, d3 for those that are dearer.
	.align 1
	.globl _threatens_68k_r
_threatens_68k_r:
	movl a7,a2
	lea 2(a3,d0),a0
	movw (a0),d0
	moveq #0x3c,d2
	btst #3,d0
	jne Lth_b
	movl #0x3c00,d2
Lth_b:
	andw #7,d0
	subqw #1,d0
	jeq Lth_pawn
	movw #0x3030,d3
	andw d2,d3
	subqw #1,d0
	jeq Lth_knight
	subqw #1,d0
	jeq Lth_bishop
	andw #0x2020,d3
	subqw #1,d0
	jeq Lth_rook
	moveq #0,d3
	subqw #1,d0
	jeq Lth_queen
Lth_king:
	lea Lth_ksteps,a1
	moveq #7,d3
Lth_k1:
	movw (a1)+,d0
	movw 0(a0,d0.w),d1
	btst d1,d2
	jeq Lth_k2
	pea 0(a0,d0.w)
Lth_k2:
	dbra d3,Lth_k1
	jra Lth_ask
Lth_knight:
Lth_n0:
	movw 132(a0),d1
	btst d1,d2
	jne Lth_n0h
Lth_n1:
	movw 124(a0),d1
	btst d1,d2
	jne Lth_n1h
Lth_n2:
	movw 72(a0),d1
	btst d1,d2
	jne Lth_n2h
Lth_n3:
	movw 56(a0),d1
	btst d1,d2
	jne Lth_n3h
Lth_n4:
	movw -56(a0),d1
	btst d1,d2
	jne Lth_n4h
Lth_n5:
	movw -72(a0),d1
	btst d1,d2
	jne Lth_n5h
Lth_n6:
	movw -124(a0),d1
	btst d1,d2
	jne Lth_n6h
Lth_n7:
	movw -132(a0),d1
	btst d1,d2
	jne Lth_n7h
Lth_n8:
	jra Lth_ask
Lth_n0h:
	btst d1,d2
	jeq Lth_n1
	pea 132(a0)
	btst d1,d3
	jeq Lth_n1
	jra Lth_yes
Lth_n1h:
	btst d1,d2
	jeq Lth_n2
	pea 124(a0)
	btst d1,d3
	jeq Lth_n2
	jra Lth_yes
Lth_n2h:
	btst d1,d2
	jeq Lth_n3
	pea 72(a0)
	btst d1,d3
	jeq Lth_n3
	jra Lth_yes
Lth_n3h:
	btst d1,d2
	jeq Lth_n4
	pea 56(a0)
	btst d1,d3
	jeq Lth_n4
	jra Lth_yes
Lth_n4h:
	btst d1,d2
	jeq Lth_n5
	pea -56(a0)
	btst d1,d3
	jeq Lth_n5
	jra Lth_yes
Lth_n5h:
	btst d1,d2
	jeq Lth_n6
	pea -72(a0)
	btst d1,d3
	jeq Lth_n6
	jra Lth_yes
Lth_n6h:
	btst d1,d2
	jeq Lth_n7
	pea -124(a0)
	btst d1,d3
	jeq Lth_n7
	jra Lth_yes
Lth_n7h:
	btst d1,d2
	jeq Lth_n8
	pea -132(a0)
	btst d1,d3
	jeq Lth_n8
	jra Lth_yes
Lth_pawn:
	tstb d2
	jne Lth_pb
	movw 60(a0),d1
	btst d1,d2
	jne Lth_yes
	movw 68(a0),d1
	btst d1,d2
	jne Lth_yes
	moveq #0,d0
	rts
Lth_pb:
	movw -60(a0),d1
	btst d1,d2
	jne Lth_yes
	movw -68(a0),d1
	btst d1,d2
	jne Lth_yes
	moveq #0,d0
	rts
Lth_queen:
	moveq #1,d0
Lth_bishop:
Lth_d0:
	lea 60(a0),a1
	movw (a1),d1
	jne Lth_d0m
Lth_d0l:
	lea 60(a1),a1
	movw (a1),d1
	jeq Lth_d0l
Lth_d0m:
	btst d1,d2
	jeq Lth_d1
	movl a1,-(a7)
	btst d1,d3
	jeq Lth_d1
	jra Lth_yes
Lth_d1:
	lea -60(a0),a1
	movw (a1),d1
	jne Lth_d1m
Lth_d1l:
	lea -60(a1),a1
	movw (a1),d1
	jeq Lth_d1l
Lth_d1m:
	btst d1,d2
	jeq Lth_d2
	movl a1,-(a7)
	btst d1,d3
	jeq Lth_d2
	jra Lth_yes
Lth_d2:
	lea 68(a0),a1
	movw (a1),d1
	jne Lth_d2m
Lth_d2l:
	lea 68(a1),a1
	movw (a1),d1
	jeq Lth_d2l
Lth_d2m:
	btst d1,d2
	jeq Lth_d3
	movl a1,-(a7)
	btst d1,d3
	jeq Lth_d3
	jra Lth_yes
Lth_d3:
	lea -68(a0),a1
	movw (a1),d1
	jne Lth_d3m
Lth_d3l:
	lea -68(a1),a1
	movw (a1),d1
	jeq Lth_d3l
Lth_d3m:
	btst d1,d2
	jeq Lth_d4
	movl a1,-(a7)
	btst d1,d3
	jeq Lth_d4
	jra Lth_yes
Lth_d4:
	jra Lth_diag
Lth_diag:
	tstw d0
	jeq Lth_ask
Lth_rook:
Lth_r0:
	lea 4(a0),a1
	movw (a1),d1
	jne Lth_r0m
Lth_r0l:
	lea 4(a1),a1
	movw (a1),d1
	jeq Lth_r0l
Lth_r0m:
	btst d1,d2
	jeq Lth_r1
	movl a1,-(a7)
	btst d1,d3
	jeq Lth_r1
	jra Lth_yes
Lth_r1:
	lea -4(a0),a1
	movw (a1),d1
	jne Lth_r1m
Lth_r1l:
	lea -4(a1),a1
	movw (a1),d1
	jeq Lth_r1l
Lth_r1m:
	btst d1,d2
	jeq Lth_r2
	movl a1,-(a7)
	btst d1,d3
	jeq Lth_r2
	jra Lth_yes
Lth_r2:
	lea 64(a0),a1
	movw (a1),d1
	jne Lth_r2m
Lth_r2l:
	lea 64(a1),a1
	movw (a1),d1
	jeq Lth_r2l
Lth_r2m:
	btst d1,d2
	jeq Lth_r3
	movl a1,-(a7)
	btst d1,d3
	jeq Lth_r3
	jra Lth_yes
Lth_r3:
	lea -64(a0),a1
	movw (a1),d1
	jne Lth_r3m
Lth_r3l:
	lea -64(a1),a1
	movw (a1),d1
	jeq Lth_r3l
Lth_r3m:
	btst d1,d2
	jeq Lth_r4
	movl a1,-(a7)
	btst d1,d3
	jeq Lth_r4
	jra Lth_yes
Lth_r4:
	jra Lth_ask
Lth_yes:
	movl a2,a7
	moveq #1,d0
	rts
Lth_ask:
	cmpl a2,a7
	jeq Lth_no
Lth_next:
	movl (a7)+,d0
	subl a3,d0
	lsrl #2,d0
	movl 896(a4),d1
	movl a4,a1
	jbsr _attacked_68k_r
	tstl d0
	jeq Lth_yes
	cmpl a2,a7
	jne Lth_next
Lth_no:
	moveq #0,d0
	rts
Lth_ksteps:
	.word 4,-4,64,-64,60,-60,68,-68
