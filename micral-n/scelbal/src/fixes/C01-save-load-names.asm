* C01  The names SAVE and LOAD in the command table
* Source: SCELBAL, NOTES page 1 (scan PDF p. 5): "the contents of address locations 01 272 through
*         01 303 as presented on page 4 in chapters 12 and 13 should be changed to contain the following
*         data."
* Reason: the listing shows these bytes as part of the arithmetic stack; without them the executive
*         does not recognise the SAVE and LOAD commands (same page).
         ORG 00672B           01 272
         DEF 004B             (cc) for SAVE
         DEF 323B,301B,326B,305B   S A V E
         DEF 004B             (cc) for LOAD
         DEF 314B,317B,301B,304B   L O A D
         END
