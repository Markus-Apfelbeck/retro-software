; tty.inc: the Teletype on the 88-SIO, shared by the four Altair Teletype programs.
; New software of 2026 by the calculator and computer museum project; MIT licence.
;
; The 88-SIO at MITS's console address (Rev 1 status, 88-SIO manual pp. 5, 9-12): IN 00h bit 0 = 0
; when a character has come in, bit 7 = 0 when the transmitter can take one (both active low);
; IN 01h / OUT 01h the data.
; The ASR-33 (TOV = Teletype Section 574-100-101TC, TTH = 574-121-100TC):
; - the carriage return needs two character times ("a two character buffer is required ...
;   otherwise, printing during carriage return will occur", TOV PDF p. 21 3.19): a new line is
;   CR LF NUL, a return to strike the same line again CR NUL NUL;
; - a non-parity keyboard's eighth bit is always marking (TTH PDF p. 1 1.04): keys are ANDed with 7Fh;
; - NUL (blank tape) carries nothing: GETK skips it (a tape's trailer can still be running through
;   the reader when the program starts).

TTYS    EQU 00h                 ; 88-SIO status
TTYD    EQU 01h                 ; 88-SIO data
SENSE   EQU 0FFh                ; the front panel's sense switches A15-A8
CR      EQU 0Dh
LF      EQU 0Ah
BEL     EQU 07h

; OUTC: sends A to the Teletype; all registers kept.
outc:   PUSH PSW
outc1:  IN TTYS
        ANI 80h
        JNZ outc1
        POP PSW
        OUT TTYD
        RET

; CRLF: a new line, CR LF NUL.
crlf:   MVI A,CR
        CALL outc
        MVI A,LF
        CALL outc
        XRA A
        JMP outc

; CRET: back to the start of the same line to strike it again, CR NUL NUL.
cret:   MVI A,CR
        CALL outc
        XRA A
        CALL outc
        JMP outc

; PRINT: the zero-terminated text at HL; HL ends after the zero.
print:  MOV A,M
        INX H
        ORA A
        RZ
        CALL outc
        JMP print

; GETK: waits for a key; A = its 7-bit code, never NUL (blank tape).
getk:   IN TTYS
        RRC
        JC getk
        IN TTYD
        ANI 7Fh
        JZ getk
        RET

; GETCR: waits for RETURN; other keys are ignored.
getcr:  CALL getk
        CPI CR
        JNZ getcr
        RET

; FLUSH: drops what came in (the tape's trailer, keys pressed while printing).
flush:  IN TTYS
        RRC
        RC
        IN TTYD
        JMP flush

; CHECK: the tape's check: the 8-bit sum of the image from 0100h to its check byte must be zero.
; Prints TAPE ERROR and halts otherwise.
check:  LXI H,start
        LXI D,theend-start+1
        MVI B,0
check1: MOV A,M
        ADD B
        MOV B,A
        INX H
        DCX D
        MOV A,D
        ORA E
        JNZ check1
        MOV A,B
        ORA A
        RZ
        CALL crlf
        LXI H,tapeerr
        CALL print
        CALL crlf
        HLT
tapeerr: DB "TAPE ERROR - LOAD AGAIN",0
