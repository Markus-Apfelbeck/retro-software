; ovn.asm - code in RAM bank 0 (FNOV), after ovl.asm's kind: the 128K's network engine. No value tables: the lower halves of VT's pages (piece codes 1-3, 5-7, 9-11, 13-15; the keys have
; the upper ones) and ppk.asm's place are free in RAM bank 0, and the tables' sources and ZB2's lower halves in the file, so code that never runs
; while another bank is at C000h goes there. VTINIT copies it (init1.asm OVNT); ZB2's lower halves are the network's sums afterwards.
        MACRO   OVN at, run
        ORG     at
        DISP    run
        ENDM

        OVN     ZB2 + 0D00h, PKRT
OVN1S:
        IF FNET = 2
        MODULE  NX
        IF FROW
        NXWHERF
        ELSE
        NXWHERE
        ENDIF
        ENDMODULE
        ELSE
        DB      0
        ENDIF
OVN1E:
        ENT
        ASSERT  OVN1E <= RB + 0F80h     ; (the history's rows)
        OVN     ZB2 + 0E80h, VT + 100h
OVN2S:
        IF FNET = 2
        MODULE  NX
        NXMEN
        IF NZONES = 2
        NXLISTR                         ; (xnetzz.asm, the parts below too)
        ENDIF
        ENDMODULE
        ELSE
        DB      0
        ENDIF
OVN2E:
        ENT
        OVN     ZB2 + 100h, VT + 200h
OVN3S:
        IF FNET = 2
        IF FBKR
        NBAREB                          ; (netev.asm)
        ELSE
        DB      0
        ENDIF
        ELSE
        DB      0
        ENDIF
OVN3E:
        ENT
        OVN     ZB2 + 200h, VT + 300h
OVN4S:
        MUEVB                           ; (makemove.asm)
OVN4E:
        ENT
        OVN     ZB2 + 300h, VT + 500h
OVN5S:
        MUMATB
        IF FNET = 2
        MODULE  NX
        IF NZONES = 2
        NXKINGM
        ELSE
        NXMOVE
        ENDIF
        ENDMODULE
        ENDIF
OVN5E:
        ENT
        OVN     ZB2 + 900h, VT + 600h
OVN6S:
        MUBONB
OVN6E:
        ENT
        OVN     ZB2 + 0A00h, VT + 700h
OVN7S:
        PICKR
OVN7E:
        ENT
        IF FNET = 2
        OVN     ZB2 + 0B00h, VT + 900h
OVN8S:
        NEVQ                            ; (netev.asm)
        IF NZONES = 2
        NEVAL
        ENDIF
OVN8E:
        ENT
        OVN     ZB2 + 800h, VT + 0A00h
OVN9S:
        NEVD
OVN9E:
        ENT
        OVN     ZB2 + 880h, VT + 0B00h
OVN10S:
        NEVN
        IF NZONES = 1
        NEVAL
        ENDIF
        IF NZONES = 2
        MODULE  NX
        NXMODES
        ENDMODULE
        ENDIF
OVN10E:
        ENT
        IF NCACH
        OVN     OVL0FREE, VT + 0D00h
OVN11S:
        NCKEY
OVN11E:
        ENT
        ASSERT  $ <= ZB2 + 1000h
        OVN     OVLCPE, VT + 0E00h
OVN12S:
        NCKEYT
OVN12E:
        ENT
        ASSERT  $ <= ZB2 + 580h && OVN11E - OVN11S <= 128
        IF NZONES = 2
        IF FLATE                        ; (the rule's code is there; the part comes by way of bank 7, ncache.asm)
        ORG     ZB2
        ELSE
        ORG     CODEEND                 ; (the file has room there alone)
        DISP    VT + 0F00h
OVN13S:
        MODULE  NX
        NXLIST
        ENDMODULE
OVN13E:
        ENT
        ENDIF
OVNT:   OVNTAB                          ; (init1.asm; all this is read before ZINIT writes the castling's keys here)
        DISPLAY "NZONES: ",/D,OVN13E - OVN13S," of 128 bytes, the file's free bytes end at ",/H,$
        ASSERT  OVN13E - OVN13S <= 128 && $ <= ZCE4 + 4 * 33
        ENDIF
        DISPLAY "NCACH: ",/D,OVN11E - OVN11S,", ",/D,OVN12E - OVN12S," bytes in bank 0"
        ENDIF
        DISPLAY "FNOV: ",/D,OVN8E - OVN8S,", ",/D,OVN9E - OVN9S,", ",/D,OVN10E - OVN10S," of 128 bytes"
        ASSERT  OVN8E - OVN8S <= 128 && OVN9E - OVN9S <= 128 && OVN10E - OVN10S <= 128
        ENDIF
        DISPLAY "FNOV: ",/D,OVN1E - OVN1S," of 352, ",/D,OVN3E - OVN3S,", ",/D,OVN4E - OVN4S,", ",/D,OVN5E - OVN5S,", ",/D,OVN6E - OVN6S,", ",/D,OVN7E - OVN7S," of 128 bytes"
        ASSERT  OVN1E - OVN1S <= 384 && OVN2E - OVN2S <= 128 && OVN3E - OVN3S <= 128 && OVN4E - OVN4S <= 128
        ASSERT  OVN5E - OVN5S <= 128 && OVN6E - OVN6S <= 128 && OVN7E - OVN7S <= 128
