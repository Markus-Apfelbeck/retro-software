* C03  PATCH NR. 2 - Revised: the square root's convergence test
* Source: SCELBAL, NOTES page 2 (scan PDF p. 6), "PATCH NR. 2 - Revised", object code as printed there;
*         SCELBAL UPDATE Issue 01, p. 3, explains the revision (the first location of PATCH2 was in use).
* Reason: with PATCH NR. 1 the square root routine needs this patch too (same page).
         ORG 15163B           32 163
         JMP PATCH2           (was JTS SQRCNV)
SQR1     EQU 15166B           32 166  the label the patch adds to LLI 034
         ORG 15364B           32 364
PATCH2   JTS SQRCNV
         DCL
         LAM
         NDA
         JTZ SQRCNV
         JMP SQR1
         END
