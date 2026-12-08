* S01  HJLFIX: the Strings Supplement's string comparison
* Source: SCELBAL UPDATE Issue 05, p. 3 (scan PDF p. 17), "STRINGS PATCH": JFZ HJLFIX replaces
*         JFZ SSTRCL at page 50 location 327; HJLFIX "may be placed on Page 54 at Location 301".
* Reason: "an anomaly in the string comparison routines that can effect string comparison
*         operations" (same page). The addresses move with the supplement (SSORG).
         ORG SSORG+3327B      50 327 as printed
         JFZ HJLFIX           (was JFZ SSTRCL)
         ORG SSORG+5301B      54 301 as printed
HJLFIX   CAL SWITCH
         JMP SSTRCL
         END
