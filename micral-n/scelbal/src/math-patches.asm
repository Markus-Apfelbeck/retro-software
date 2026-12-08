* labels of the SCELBAL main program (S ch. 12) used here
* MS 16
         ORG 00470B           01 070
         DEF 354B          /PI
         DEF 207B
         DEF 144B
         DEF 002B
         DEF 362B          /3*PI/2
         DEF 145B
         DEF 113B
         DEF 003B
         ORG 00514B           01 114
         DEF 015B          /Log Base Exp 2
         DEF 271B
         DEF 130B
         DEF 000B
         ORG 00570B           01 170
         DEF 041B          /Log Base Exp 2
         DEF 125B
         DEF 134B
         DEF 001B
         ORG 00604B           01 204
         DEF 172B          /SQR(2)/2
         DEF 202B
         DEF 132B
         DEF 000B
         ORG 03474B           07 074
         JMP NEWFNS
         ORG 03526B           07 126
         LLI 374B
         LHI MSPAGE+3      **
         ORG 03554B           07 154
         CPI 020B
         END
