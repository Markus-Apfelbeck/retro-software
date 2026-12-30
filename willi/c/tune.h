/*
 * tune.h -- the search's constants, one line each: TUNE(name, value). search.c includes it to define them, as constants
 * or, in a -DWILLI_TUNE build, as variables that UCI options of the same names set (uci.c includes it for the names).
 * TUNE2(name, value, net): net is the value with the option NetMargins, fitted with the network's evaluation (Net) in the
 * place of the hand-set one.
 * Centipawns and plies where nothing else is said. Our own code, MIT licence.
 */
TUNE2(T_RFP, 80, 46)        /* reverse futility: margin a ply (DeepRFP) */
TUNE(T_RFPD, 6)         /* ... its reach */
TUNE(T_RFW, 0)          /* ... with so much more than the margin the men in danger are not asked for (0: always) */
TUNE2(T_FUT1, 150, 26)      /* futility: margin one ply from the horizon */
TUNE2(T_FUT2, 350, 240)      /* ... two plies */
TUNE(T_FUT3, 0)         /* ... three plies (0: none) */
TUNE2(T_LMP1, 3, 8)        /* late-move pruning: moves searched one ply from the horizon */
TUNE2(T_LMP2, 5, 6)        /* ... two plies */
TUNE2(T_LMP3, 8, 10)        /* ... three plies */
TUNE2(T_LMP4, 0, 10)         /* ... four plies (0: none) */
TUNE2(T_LMPG, 8, 2)        /* GradedThreats: the count's factor under a static threat, in quarters */
TUNE(T_BADC, 0)         /* losing captures left out up to so many plies from the horizon (0: none) */
TUNE(T_DELTA, 200)      /* quiescence: delta margin (the 68000 routine has it as well) */
TUNE2(T_ASP, 50, 5)        /* aspiration half-window */
TUNE2(T_RAZ, 250, 145)       /* razoring: margin a ply */
TUNE2(T_RAZD, 2, 3)         /* ... its reach */
TUNE(T_IIR, 0)          /* no table move at this depth or more: one ply less (0: none) */
TUNE(T_NULLR, 3)        /* null move: the least reduction (StrongerReductions) */
TUNE(T_NULLM, 0)        /* ... with the evaluation at least this above beta */
TUNE2(T_NULLE, 200, 200) /* ... one ply more for each of these above beta, two at most */
TUNE(T_CORR, 0)         /* 1: the evaluation corrected by what searches of this pawn structure have found */
TUNE(T_CORRW, 16)       /* ... the weight of a result a ply of depth, in 256ths (at most 64 of them in all) */
TUNE(T_ROOT, 0)         /* 1: the root's moves by the size of their trees in the iteration before */
TUNE2(T_RFL, 0, 1)      /* 1: a first root move that fails low is the bound for the others */
TUNE2(T_RFPE, 1, 0)     /* reverse futility's test for a piece en prise: 1 always, 0 never, 2 from two plies before the horizon on, 3 from three */
TUNE2(T_PRN, 0, 1)      /* 1: a stopped iteration plays the root move that its null-window search at full depth had already found above alpha */
TUNE(T_RFH, 0)          /* the root fails high: the iteration counts as finished, 1: with the old move, 2: with any */
TUNE(T_NULLD, 2)        /* ... from this depth on */
TUNE2(T_NVU, 0, 5)      /* the null move's cut-off is verified only with at most this non-pawn material of the side to move, in pawns (0: always) */
TUNE(T_NVD, 8)          /* ... or from this depth on (only with T_NVU) */
TUNE(T_GVD, 8)          /* GatedVerify: verified from this depth on, */
TUNE(T_GVU, 5)          /* ... or with at most this non-pawn material in pawns */
TUNE2(T_TMR, 0, 1)        /* 1: no reduction of a quiet move whose man now attacks a dearer or an undefended one */
TUNE(T_LMRD, 3)         /* late-move reductions: from this depth on, */
TUNE2(T_LMRM, 4, 3)         /* ... from this legal move on, */
TUNE(T_LMRQ, 1)         /* ... to no less than this depth */
TUNE2(T_LMRA, 75, 101)       /* ... the table's constant, hundredths (a WILLI_CLOCKS build; else the tables of tools/gen_lmr.py) */
TUNE2(T_LMRB, 200, 138)      /* ... the table's divisor, hundredths (the same) */
TUNE2(T_HLMR, 0, 2200)         /* ... a history beyond +-this moves the reduction by one ply (0: none) */
TUNE(T_SHOW, 0)         /* a WILLI_CLOCKS build: the work done is printed after every search */
TUNE(T_CLK, 0)          /* the same: clocks that one unit of the node limit stands for (0: a node) */
/* TimeBank, in hundredths of the level: an iteration that ends at or after s is the last; s is */
TUNE2(T_TBN, 75, 79)    /* as a rule, */
TUNE2(T_TBL, 58, 61)    /* when the last T_TBE iterations kept the move, */
TUNE(T_TBE, 3)
TUNE(T_TBC, 200)         /* when the last iteration changed the move, */
TUNE(T_TBD, 250)        /* when its score fell by T_TBS or more; */
TUNE(T_TBS, 30)
TUNE(T_TBK, 15)         /* s grows by so many hundredths for each level in the bank; */
TUNE(T_TBH, 200)        /* inside an iteration the search stops here, */
TUNE(T_TBF, 300)        /* or here after a fail low at the root; */
TUNE2(T_TBX, 109, 113)  /* no move takes more than this, whatever is saved; */
TUNE(T_TBM, 10)         /* the bank holds at most so many levels */
/* The clock by the state of the game, in hundredths of the level: */
TUNE(T_GC, 0)           /* 1: on, as with WILLI_GAME_CLOCK */
TUNE(T_GCD, 25)         /* a move in a decided game, */
TUNE(T_GCU, 112)        /* and in every other; */
TUNE(T_GCN, 2)          /* decided: so many searches of the side after each other */
TUNE(T_GCL, 500)        /* found it so much behind */
TUNE(T_GCW, 700)        /* or so much ahead */
