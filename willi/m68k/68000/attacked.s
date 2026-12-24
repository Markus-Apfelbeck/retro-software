| Written for the 68000 by m68k/gen/native000.py (gen_asm68k.py); do not edit.
| attacked_68k(b, s, by): board.c attacked_c(), the same answer for every board, square and side.
| Knights and sliders are looked for only where the side has one, and its king by the square it is on.
| Register entry _attacked_68k_r: a1 the board, d0 the square, d1 the side; the answer in d0 (and
| the flags after it); d0, d1, a0, a1 changed, as by the C entry. a0 the low word of the cell of the square.
	.text
	.align 1
	.globl _attacked_68k
	.globl _attacked_68k_r
_attacked_68k:
	movl 4(a7),a1
	movl 8(a7),d0
	movl 12(a7),d1
_attacked_68k_r:
	addw d0,d0
	addw d0,d0
	lea 0(a1,d0),a0
	lea 194(a0),a0
	tstb d1
	jne Lat_b
Lat_w:
	moveq #1,d0
	cmpb -59(a0),d0
	jeq Lat_w_y1
	cmpb -67(a0),d0
	jeq Lat_w_y1
	tstb 1619(a1)
	jeq Lat_w_nn
	addqw #1,d0
	cmpb 133(a0),d0
	jeq Lat_w_y1
	cmpb 125(a0),d0
	jeq Lat_w_y1
	cmpb 73(a0),d0
	jeq Lat_w_y1
	cmpb 57(a0),d0
	jeq Lat_w_y1
	cmpb -55(a0),d0
	jeq Lat_w_y1
	cmpb -71(a0),d0
	jeq Lat_w_y1
	cmpb -123(a0),d0
	jeq Lat_w_y1
	cmpb -131(a0),d0
	jeq Lat_w_y1
	jra Lat_w_nn
Lat_w_y1:
	moveq #1,d0
	rts
Lat_w_nn:
	movb 1623(a1),d0
	orb 1631(a1),d0
	jeq Lat_w_dx
	movw 60(a0),d0
	jne Lat_w_d0
	movw 120(a0),d0
	jne Lat_w_d0
	movw 180(a0),d0
	jne Lat_w_d0
	movw 240(a0),d0
	jne Lat_w_d0
	movw 300(a0),d0
	jne Lat_w_d0
	movw 360(a0),d0
	jne Lat_w_d0
	movw 420(a0),d0
	jne Lat_w_d0
	jra Lat_w_d0n
Lat_w_d0:
	subqw #3,d0
	jeq Lat_w_yd
	subqw #2,d0
	jeq Lat_w_yd
Lat_w_d0n:
	movw -60(a0),d0
	jne Lat_w_d1
	movw -120(a0),d0
	jne Lat_w_d1
	movw -180(a0),d0
	jne Lat_w_d1
	movw -240(a0),d0
	jne Lat_w_d1
	movw -300(a0),d0
	jne Lat_w_d1
	movw -360(a0),d0
	jne Lat_w_d1
	movw -420(a0),d0
	jne Lat_w_d1
	jra Lat_w_d1n
Lat_w_d1:
	subqw #3,d0
	jeq Lat_w_yd
	subqw #2,d0
	jeq Lat_w_yd
Lat_w_d1n:
	movw 68(a0),d0
	jne Lat_w_d2
	movw 136(a0),d0
	jne Lat_w_d2
	movw 204(a0),d0
	jne Lat_w_d2
	movw 272(a0),d0
	jne Lat_w_d2
	movw 340(a0),d0
	jne Lat_w_d2
	movw 408(a0),d0
	jne Lat_w_d2
	movw 476(a0),d0
	jne Lat_w_d2
	jra Lat_w_d2n
Lat_w_d2:
	subqw #3,d0
	jeq Lat_w_yd
	subqw #2,d0
	jeq Lat_w_yd
Lat_w_d2n:
	movw -68(a0),d0
	jne Lat_w_d3
	movw -136(a0),d0
	jne Lat_w_d3
	movw -204(a0),d0
	jne Lat_w_d3
	movw -272(a0),d0
	jne Lat_w_d3
	movw -340(a0),d0
	jne Lat_w_d3
	movw -408(a0),d0
	jne Lat_w_d3
	movw -476(a0),d0
	jne Lat_w_d3
	jra Lat_w_d3n
Lat_w_d3:
	subqw #3,d0
	jeq Lat_w_yd
	subqw #2,d0
	jeq Lat_w_yd
Lat_w_d3n:
	jra Lat_w_dx
Lat_w_yd:
	moveq #1,d0
	rts
Lat_w_dx:
	movb 1627(a1),d0
	orb 1631(a1),d0
	jeq Lat_w_ox
	movw 4(a0),d0
	jne Lat_w_o0
	movw 8(a0),d0
	jne Lat_w_o0
	movw 12(a0),d0
	jne Lat_w_o0
	movw 16(a0),d0
	jne Lat_w_o0
	movw 20(a0),d0
	jne Lat_w_o0
	movw 24(a0),d0
	jne Lat_w_o0
	movw 28(a0),d0
	jne Lat_w_o0
	jra Lat_w_o0n
Lat_w_o0:
	subqw #4,d0
	jeq Lat_w_yo
	subqw #1,d0
	jeq Lat_w_yo
Lat_w_o0n:
	movw -4(a0),d0
	jne Lat_w_o1
	movw -8(a0),d0
	jne Lat_w_o1
	movw -12(a0),d0
	jne Lat_w_o1
	movw -16(a0),d0
	jne Lat_w_o1
	movw -20(a0),d0
	jne Lat_w_o1
	movw -24(a0),d0
	jne Lat_w_o1
	movw -28(a0),d0
	jne Lat_w_o1
	jra Lat_w_o1n
Lat_w_o1:
	subqw #4,d0
	jeq Lat_w_yo
	subqw #1,d0
	jeq Lat_w_yo
Lat_w_o1n:
	movw 64(a0),d0
	jne Lat_w_o2
	movw 128(a0),d0
	jne Lat_w_o2
	movw 192(a0),d0
	jne Lat_w_o2
	movw 256(a0),d0
	jne Lat_w_o2
	movw 320(a0),d0
	jne Lat_w_o2
	movw 384(a0),d0
	jne Lat_w_o2
	movw 448(a0),d0
	jne Lat_w_o2
	jra Lat_w_o2n
Lat_w_o2:
	subqw #4,d0
	jeq Lat_w_yo
	subqw #1,d0
	jeq Lat_w_yo
Lat_w_o2n:
	movw -64(a0),d0
	jne Lat_w_o3
	movw -128(a0),d0
	jne Lat_w_o3
	movw -192(a0),d0
	jne Lat_w_o3
	movw -256(a0),d0
	jne Lat_w_o3
	movw -320(a0),d0
	jne Lat_w_o3
	movw -384(a0),d0
	jne Lat_w_o3
	movw -448(a0),d0
	jne Lat_w_o3
	jra Lat_w_o3n
Lat_w_o3:
	subqw #4,d0
	jeq Lat_w_yo
	subqw #1,d0
	jeq Lat_w_yo
Lat_w_o3n:
	jra Lat_w_ox
Lat_w_yo:
	moveq #1,d0
	rts
Lat_w_ox:
	movl 904(a1),d0
	addw d0,d0
	addw d0,d0
	lea 0(a1,d0),a1
	lea 194(a1),a1
	movl a1,d0
	subl a0,d0
	jpl Lat_w_kp
	negl d0
Lat_w_kp:
	cmpw #68,d0
	jhi Lat_w_no
	jeq Lat_w_ky
	subqw #4,d0
	jeq Lat_w_ky
	subw #56,d0
	jeq Lat_w_ky
	subqw #4,d0
	jne Lat_w_no
Lat_w_ky:
	tstw (a1)
	jeq Lat_w_no
	moveq #1,d0
	rts
Lat_w_no:
	moveq #0,d0
	rts
Lat_b:
	moveq #9,d0
	cmpb 61(a0),d0
	jeq Lat_b_y1
	cmpb 69(a0),d0
	jeq Lat_b_y1
	tstb 1651(a1)
	jeq Lat_b_nn
	addqw #1,d0
	cmpb 133(a0),d0
	jeq Lat_b_y1
	cmpb 125(a0),d0
	jeq Lat_b_y1
	cmpb 73(a0),d0
	jeq Lat_b_y1
	cmpb 57(a0),d0
	jeq Lat_b_y1
	cmpb -55(a0),d0
	jeq Lat_b_y1
	cmpb -71(a0),d0
	jeq Lat_b_y1
	cmpb -123(a0),d0
	jeq Lat_b_y1
	cmpb -131(a0),d0
	jeq Lat_b_y1
	jra Lat_b_nn
Lat_b_y1:
	moveq #1,d0
	rts
Lat_b_nn:
	movb 1655(a1),d0
	orb 1663(a1),d0
	jeq Lat_b_dx
	movw 60(a0),d0
	jne Lat_b_d0
	movw 120(a0),d0
	jne Lat_b_d0
	movw 180(a0),d0
	jne Lat_b_d0
	movw 240(a0),d0
	jne Lat_b_d0
	movw 300(a0),d0
	jne Lat_b_d0
	movw 360(a0),d0
	jne Lat_b_d0
	movw 420(a0),d0
	jne Lat_b_d0
	jra Lat_b_d0n
Lat_b_d0:
	subw #11,d0
	jeq Lat_b_yd
	subqw #2,d0
	jeq Lat_b_yd
Lat_b_d0n:
	movw -60(a0),d0
	jne Lat_b_d1
	movw -120(a0),d0
	jne Lat_b_d1
	movw -180(a0),d0
	jne Lat_b_d1
	movw -240(a0),d0
	jne Lat_b_d1
	movw -300(a0),d0
	jne Lat_b_d1
	movw -360(a0),d0
	jne Lat_b_d1
	movw -420(a0),d0
	jne Lat_b_d1
	jra Lat_b_d1n
Lat_b_d1:
	subw #11,d0
	jeq Lat_b_yd
	subqw #2,d0
	jeq Lat_b_yd
Lat_b_d1n:
	movw 68(a0),d0
	jne Lat_b_d2
	movw 136(a0),d0
	jne Lat_b_d2
	movw 204(a0),d0
	jne Lat_b_d2
	movw 272(a0),d0
	jne Lat_b_d2
	movw 340(a0),d0
	jne Lat_b_d2
	movw 408(a0),d0
	jne Lat_b_d2
	movw 476(a0),d0
	jne Lat_b_d2
	jra Lat_b_d2n
Lat_b_d2:
	subw #11,d0
	jeq Lat_b_yd
	subqw #2,d0
	jeq Lat_b_yd
Lat_b_d2n:
	movw -68(a0),d0
	jne Lat_b_d3
	movw -136(a0),d0
	jne Lat_b_d3
	movw -204(a0),d0
	jne Lat_b_d3
	movw -272(a0),d0
	jne Lat_b_d3
	movw -340(a0),d0
	jne Lat_b_d3
	movw -408(a0),d0
	jne Lat_b_d3
	movw -476(a0),d0
	jne Lat_b_d3
	jra Lat_b_d3n
Lat_b_d3:
	subw #11,d0
	jeq Lat_b_yd
	subqw #2,d0
	jeq Lat_b_yd
Lat_b_d3n:
	jra Lat_b_dx
Lat_b_yd:
	moveq #1,d0
	rts
Lat_b_dx:
	movb 1659(a1),d0
	orb 1663(a1),d0
	jeq Lat_b_ox
	movw 4(a0),d0
	jne Lat_b_o0
	movw 8(a0),d0
	jne Lat_b_o0
	movw 12(a0),d0
	jne Lat_b_o0
	movw 16(a0),d0
	jne Lat_b_o0
	movw 20(a0),d0
	jne Lat_b_o0
	movw 24(a0),d0
	jne Lat_b_o0
	movw 28(a0),d0
	jne Lat_b_o0
	jra Lat_b_o0n
Lat_b_o0:
	subw #12,d0
	jeq Lat_b_yo
	subqw #1,d0
	jeq Lat_b_yo
Lat_b_o0n:
	movw -4(a0),d0
	jne Lat_b_o1
	movw -8(a0),d0
	jne Lat_b_o1
	movw -12(a0),d0
	jne Lat_b_o1
	movw -16(a0),d0
	jne Lat_b_o1
	movw -20(a0),d0
	jne Lat_b_o1
	movw -24(a0),d0
	jne Lat_b_o1
	movw -28(a0),d0
	jne Lat_b_o1
	jra Lat_b_o1n
Lat_b_o1:
	subw #12,d0
	jeq Lat_b_yo
	subqw #1,d0
	jeq Lat_b_yo
Lat_b_o1n:
	movw 64(a0),d0
	jne Lat_b_o2
	movw 128(a0),d0
	jne Lat_b_o2
	movw 192(a0),d0
	jne Lat_b_o2
	movw 256(a0),d0
	jne Lat_b_o2
	movw 320(a0),d0
	jne Lat_b_o2
	movw 384(a0),d0
	jne Lat_b_o2
	movw 448(a0),d0
	jne Lat_b_o2
	jra Lat_b_o2n
Lat_b_o2:
	subw #12,d0
	jeq Lat_b_yo
	subqw #1,d0
	jeq Lat_b_yo
Lat_b_o2n:
	movw -64(a0),d0
	jne Lat_b_o3
	movw -128(a0),d0
	jne Lat_b_o3
	movw -192(a0),d0
	jne Lat_b_o3
	movw -256(a0),d0
	jne Lat_b_o3
	movw -320(a0),d0
	jne Lat_b_o3
	movw -384(a0),d0
	jne Lat_b_o3
	movw -448(a0),d0
	jne Lat_b_o3
	jra Lat_b_o3n
Lat_b_o3:
	subw #12,d0
	jeq Lat_b_yo
	subqw #1,d0
	jeq Lat_b_yo
Lat_b_o3n:
	jra Lat_b_ox
Lat_b_yo:
	moveq #1,d0
	rts
Lat_b_ox:
	movl 908(a1),d0
	addw d0,d0
	addw d0,d0
	lea 0(a1,d0),a1
	lea 194(a1),a1
	movl a1,d0
	subl a0,d0
	jpl Lat_b_kp
	negl d0
Lat_b_kp:
	cmpw #68,d0
	jhi Lat_b_no
	jeq Lat_b_ky
	subqw #4,d0
	jeq Lat_b_ky
	subw #56,d0
	jeq Lat_b_ky
	subqw #4,d0
	jne Lat_b_no
Lat_b_ky:
	tstw (a1)
	jeq Lat_b_no
	moveq #1,d0
	rts
Lat_b_no:
	moveq #0,d0
	rts
