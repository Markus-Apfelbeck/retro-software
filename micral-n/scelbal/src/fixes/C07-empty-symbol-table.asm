* C07  The first variable when the variables symbol table is empty
* Source: SCELBAL UPDATE Issue 06, p. 3 (scan PDF p. 20), two patches submitted by a reader and printed
*         with the object code; the printed location (page 75) is "or suitable loc", and page 75 is
*         used in this build, so both patches are at 31 322, unused bytes of the printed listing.
* Reason: with a FOR-NEXT variable first, the program "skips the first storage cell" of the variables
*         symbol table (same page).
         ORG 02465B           05 065
         JMP EMPTY1            (was CAL SWITCH)
         ORG 04132B           10 132
         JMP EMPTY2            (was CAL SWITCH)
         ORG 14722B           31 322
EMPTY1    CAL SWITCH
         LAM
         CPI 000B
         JFZ 02470B           05 070  (return)
         CAL SWITCH
         JMP 02534B           05 134  ("LOOKU2A")
EMPTY2    CAL SWITCH
         LAM
         CPI 000B
         JFZ 04135B           10 135  (return)
         CAL SWITCH
         JMP 04201B           10 201  ("STOSY3A")
         END
