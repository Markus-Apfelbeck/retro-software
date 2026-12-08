* The Datapoint 2200 floating-point package (FPAK, FTRANS, FCON), Intel 8008 port: continued.
* Original work © Datapoint Corporation, 1971–72; included as a reconstruction component
* (not MIT; see NOTICE and the header of 50-FPAK-A.ASM).
       ORG    13435B     171D hex
* FPAK workspace, initial values from the tape.
       DEF    0B,0B
TOL    DEF    2B,0B,377B,377B TOL = 2
NTOL   DEF    375B,0B
       ORG    13453B     172B hex
SHRCL  DEF    106B       CAL; its address field is written at run time
       ORG    *+2
L172E  JMP    L0DF6
SHLCL  DEF    106B       CAL; its address field is written at run time
       ORG    *+2
L1734  JMP    L0E0B
* The FPAK error slots: each a JMP whose address field the setters replace. Default: to XRTN2 (RETURN).
XDIV0  JMP    XRTN2
XOVF   JMP    XRTN2
XUNF   JMP    XRTN2
XRTN2  RET
* Constants of NEGX and RND24, 5 bytes each in the working format (exponent byte, then mantissa).
KONEL  DEF    0B,0B,0B,0B,1B KONEL: 00 | 00 00 00 01
KRUP   DEF    0B,0B,0B,1B KRUP: 00 | 00 00 01, 5th byte shared with KRDN
KRDN   DEF    0B,377B,377B,377B KRDN: 00 | FF FF FF (and 00 from the next byte)
       ORG    13535B     175D hex
* FCON tables: exponent bytes (signed decimal beside them) and 4-byte power-of-ten mantissas.
FCTAB  DEF    6B,255B,74B,24B,314B,356B,372B,120B signed: 6 -83 60 20 -52 -18 -6 80
       DEF    301B,351B,65B,23B,7B,127B,36B,13B signed: -63 -23 53 19 7 87 30 11
       DEF    32B,12B,3B,363B,367B,372B,375B,1B signed: 26 10 3 -13 -9 -6 -3 1
       DEF    4B,7B,12B,16B,3B,3B,3B,3B signed: 4 7 10 14 3 3 3 3
       DEF    3B,2B,2B,2B,1B,1B,1B,0B signed: 3 2 2 2 1 1 1 0
       DEF    0B,0B,377B,377B,377B,377B,376B,376B signed: 0 0 -1 -1 -1 -1 -2 -2
       DEF    376B,375B,375B,375B,374B,374B,374B,0B signed: -2 -3 -3 -3 -4 -4 -4 0
       DEF    0B,0B,0B,0B signed: 0 0 0 0
FCPWR  DEF    0B,152B,351B,34B,122B,157B,5B,265B see the power-of-ten notes in the README
       DEF    235B,172B,22B,0B,0B,172B,231B,202B see the power-of-ten notes in the README
       DEF    71B,166B,17B,45B,77B,153B,137B,312B see the power-of-ten notes in the README
       DEF    153B,150B,333B,213B,214B,101B,211B,67B see the power-of-ten notes in the README
       DEF    114B,121B,353B,205B,37B,146B,146B,146B see the power-of-ten notes in the README
       DEF    146B,100B,0B,0B,0B,120B,0B,0B see the power-of-ten notes in the README
       DEF    0B,144B,0B,0B,0B,175B,0B,0B see the power-of-ten notes in the README
       DEF    0B,116B,40B,0B,0B,0B,0B,2B see the power-of-ten notes in the README
       DEF    237B,0B,0B,0B,103B see the power-of-ten notes in the README
