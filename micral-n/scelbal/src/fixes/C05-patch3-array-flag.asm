* C05  PATCH3: reset the ARRAY/VARIABLES flag after an error message
* Source: SCELBAL UPDATE Issue 03, p. 3 (scan PDF p. 11), the 8008 object code as printed there
*         (11 311 reads 056 027, LHI 027, on the scan).
* Reason: the flag at page 27 location 201 is not reset when an error ends a run, so the next run
*         reports a false error (same page, with a printed example).
         ORG 04707B           11 307  unused bytes in the printed listing
PATCH3   LLI 201B
         LHI 027B             **
         LMI 000B
         JMP EXEC
         ORG 05354B           12 354
         JMP PATCH3           (was JMP EXEC)
         END
