* C04  DVEXIT: the first three instructions
* Source: SCELBAL, NOTES page 2 (scan PDF p. 6), the 8008 object code as printed there.
* Reason: "a residue problem which can cause incorrect results to occur when a number with a negative
*         exponent is divided into the value zero" (same page).
         ORG 11070B           22 070
DVEXIT   LLI 143B             (was 144)
         LEI 123B             (was 124)
         LBI 004B             (was 003)
         END
