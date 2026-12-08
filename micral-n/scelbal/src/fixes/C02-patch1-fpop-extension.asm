* C02  PATCH NR. 1: clear the FPOP extension byte in the floating point addition
* Source: SCELBAL, NOTES page 1 (scan PDF p. 5), "PATCH NR. 1", object code as printed there.
* Reason: "residue left in the FPOP (Floating Point OPerand) extension byte" may introduce errors
*         "in the order of 10 to the minus seventh power" (same page).
         ORG 10341B           20 341
SHACOP   CAL PATCH1           (was LLI 123, LMI 000)
         LAA
         ORG 14000B           30 000  unused bytes in the printed listing
PATCH1   LLI 123B
         LMI 000B
         LLI 133B
         LMI 000B
         RET
         END
