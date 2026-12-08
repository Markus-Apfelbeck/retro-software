* labels of the SCELBAL main program (S ch. 12) used here
INPUTN   EQU 07540B           17 140
PRINT4   EQU 06075B           14 075
* SS 45
         ORG 01624B           03 224
EVAL     JMP EVALPC
EVALQ    LAA
         ORG 02021B           04 021
         JMP SFAPCH
SCAN61   LLI 176B
         ORG 02066B           04 066
         JFZ SCANCP
         ORG 02140B           04 140
         RET
         ORG 02203B           04 203
         RET
         ORG 02210B           04 210
         RFZ
         LAA
         LAA
         ORG 02246B           04 246
         RET
         ORG 02255B           04 255
         RET
         ORG 02264B           04 264
         RET
         ORG 02273B           04 273
         RET
         ORG 04055B           10 055
         JMP STORP
STORP1   LAA
         ORG 04466B           11 066
         JMP SCRPCH
         ORG 05221B           12 221
         CPI SSBUFL
         ORG 05421B           13 021
         CAL INSTRP
         ORG 06033B           14 033
         CPI 250B
         JTZ PPRIN7
         JMP PPRINT
         ORG 06061B           14 061
         JMP PRINT4
* SS 46
         ORG 06114B           14 114
PRINT5   CTZ POUTSF
         ORG 06206B           14 206
         LAA
         LAA
         LAA
         ORG 06215B           14 215
         LAA
         LAA
         ORG 06220B           14 220
         LLI 203B
         ORG 06230B           14 230
         JTZ PPRINT
         LAA
         LAA
         LAA
         LLI 203B
         ORG 07365B           16 365
         CAL PINPUT
         ORG 07514B           17 114
         JTZ INPUTS
         LLI 375B
         LAM
         NDA
         JFZ INPUTS
         LMI 000B
         JMP INPUTN
         ORG 26634B           55 234
         JMP ARRAYP
         LAA
         END
