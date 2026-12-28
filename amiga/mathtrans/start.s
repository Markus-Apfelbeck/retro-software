| mathtrans.library: the library's frame. Exec's conventions as the Amiga ROM Kernel Reference Manual: Libraries,
| 3rd ed. (Addison-Wesley 1992), describes them ("Exec Libraries", "Resident modules"); the offsets of the seventeen
| functions are the public ones, from -30 on in steps of six.
| A caller finds every register but D0 unchanged, and the condition codes as the manual gives them.
| Our own code, MIT licence.
        .set    VERSION, 37
        .set    REVISION, 2
        .text
        moveq   #-1,%d0                 | started as a program: nothing to do
        rts

tag:    .word   0x4afc                  | struct Resident
        .long   tag
        .long   end
        .byte   0x80                    | RTF_AUTOINIT
        .byte   VERSION
        .byte   9                       | NT_LIBRARY
        .byte   0
        .long   name
        .long   ident
        .long   auto
name:   .asciz  "mathtrans.library"
ident:  .ascii  "mathtrans "
        .ascii  "37.2"
        .asciz  " (28.12.2026) MIT licence\r\n"
        .even
auto:   .long   34                      | the size of struct Library
        .long   vectors
        .long   0
        .long   init
vectors:
        .long   open, close, expunge, null
        .long   v1, v2, v3, v4, v5, v6, v7, v8, v9, v10, v11, v12, v13, v14, v15, v16, v17
        .long   -1
seglist: .long  0

| the base in D0, the segment list in A0, exec in A6; the base back in D0
init:   move.l  %a1,-(%sp)
        move.l  %d0,%a1
        move.b  #9,8(%a1)               | ln_Type
        move.l  #name,10(%a1)           | ln_Name
        move.b  #6,14(%a1)              | LIBF_SUMUSED | LIBF_CHANGED
        move.w  #VERSION,20(%a1)
        move.w  #REVISION,22(%a1)
        move.l  #ident,24(%a1)
        move.l  %a0,seglist
        move.l  (%sp)+,%a1
        rts

open:   addq.w  #1,32(%a6)              | lib_OpenCnt
        bclr    #3,14(%a6)              | LIBB_DELEXP
        move.l  %a6,%d0
        rts

close:  moveq   #0,%d0
        subq.w  #1,32(%a6)
        bne.s   1f
        btst    #3,14(%a6)
        bne.w   expunge
1:      rts

| out of memory, or the last one closed a library that is to go: the segment list back when it can go
expunge:
        tst.w   32(%a6)
        beq.s   1f
        bset    #3,14(%a6)
null:   moveq   #0,%d0
        rts
1:      movem.l %d2/%a5-%a6,-(%sp)
        move.l  %a6,%a5
        move.l  seglist,%d2
        move.l  4.w,%a6
        move.l  %a5,%a1
        jsr     -252(%a6)               | Remove()
        moveq   #0,%d0
        move.l  %a5,%a1
        move.w  16(%a5),%d0             | lib_NegSize
        sub.l   %d0,%a1
        add.w   18(%a5),%d0             | lib_PosSize
        jsr     -210(%a6)               | FreeMem()
        move.l  %d2,%d0
        movem.l (%sp)+,%d2/%a5-%a6
        rts

        .macro  fn label, name
\label: movem.l %d1/%a0-%a1,-(%sp)
        pea     \name
        bra.w   call
        .endm
        fn      v1, SPAtan_
        fn      v2, SPSin_
        fn      v3, SPCos_
        fn      v4, SPTan_
        fn      v5, SPSincos_
        fn      v6, SPSinh_
        fn      v7, SPCosh_
        fn      v8, SPTanh_
call:   move.l  (%sp)+,%a1
        subq.l  #4,%sp                  | the condition codes' place
        move.l  %sp,%a0
        move.l  %a0,-(%sp)
        move.l  %d1,-(%sp)
        move.l  %d0,-(%sp)
        jsr     (%a1)
        lea     12(%sp),%sp
        move.l  (%sp)+,%d1
        move.w  %d1,%ccr
        movem.l (%sp)+,%d1/%a0-%a1      | leaves the condition codes
        rts
        fn      v9, SPExp_
        fn      v10, SPLog_
        fn      v11, SPPow_
        fn      v12, SPSqrt_
        fn      v13, SPTieee_
        fn      v14, SPFieee_
        fn      v15, SPAsin_
        fn      v16, SPAcos_
        fn      v17, SPLog10_
