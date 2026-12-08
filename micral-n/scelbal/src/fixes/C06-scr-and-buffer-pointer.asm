* C06  Two initial values
* Source: SCELBAL UPDATE Issue 04, p. 3 (scan PDF p. 14), a reader's letter printed as "OOPS!":
*         "1) 11 030 is 001 should be 000  2) 26 364 is 000 should be 033".
* Reason: (1) with 001 the SCR command makes the first regular variable location unavailable;
*         (2) with 000 INSERT takes 000 as the program buffer's high address before the first SCR
*         (same page). The book's own SCR sets 033 too.
         ORG 04430B           11 030  the immediate of LMI at 11 027
         DEF 000B             (was 001)
         ORG 13364B           26 364  the program buffer end pointer, page byte
         DEF 033B             (was 000)
         END
