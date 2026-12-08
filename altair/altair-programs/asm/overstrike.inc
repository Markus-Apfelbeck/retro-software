; overstrike.inc: prints a picture of inks on the Teletype by striking each line up to three times.
; New software of 2026 by the calculator and computer museum project; MIT licence.
; Technique after Hugh Pyle (https://hughpyle.com/ASR33/ and his ASR33 "asciiart" write-up): a cell
; is two or more characters struck on the same spot; a line is printed, the carriage returns
; without a line feed, and the next strike of the line is printed over it.
;
; Data (written by altair/altair-programs/picture.py):
;   INKS:    16 inks of 3 bytes, the character of strike 1, 2 and 3 (a space: no strike);
;   picture: per line a byte n, then n bytes ink<<4 | (run-1); n = 0 ends the picture.
; A pass prints strike k of every cell up to the last cell that has one, so a line costs the sum of
; its passes' lengths plus the returns; a pass with nothing to strike is left out.
; Needs: outc, cret, crlf (tty.inc); LBUF, a page-aligned buffer of 256 bytes; INKS.

LBUF    EQU 3E00h               ; the line's inks (page aligned: its low byte is the width)
inkp    EQU 3D00h               ; the ink table
datap   EQU 3D02h               ; the next line's data
width   EQU 3D04h
pass    EQU 3D05h               ; 0, 1, 2
moved   EQU 3D06h               ; the carriage is off the left margin

; PIC: prints the picture at HL with the ink table at DE.
pic:    XCHG
        SHLD inkp
        XCHG
pic0:   MOV A,M
        INX H
        ORA A
        RZ
        MOV C,A                 ; the line's bytes
        LXI D,LBUF
pic1:   MOV A,M
        INX H
        PUSH PSW
        ANI 0Fh
        INR A
        MOV B,A                 ; the run
        POP PSW
        RRC
        RRC
        RRC
        RRC
        ANI 0Fh                 ; the ink
pic2:   STAX D
        INX D
        DCR B
        JNZ pic2
        DCR C
        JNZ pic1
        MOV A,E
        STA width
        SHLD datap
        XRA A
        STA pass
        STA moved
; one pass: find the last cell with a strike, then print up to it
pass1:  LXI H,LBUF
        LDA width
        MOV C,A
        MVI B,0                 ; the last cell + 1
        MVI E,0                 ; the cell
pass2:  MOV A,M
        CALL strike
        CPI ' '
        JZ pass3
        MOV B,E
        INR B
pass3:  INX H
        INR E
        DCR C
        JNZ pass2
        MOV A,B
        ORA A
        JZ pass5
        LDA moved
        ORA A
        CNZ cret
        MVI A,1
        STA moved
        LXI H,LBUF
pass4:  MOV A,M
        CALL strike
        CALL outc
        INX H
        DCR B
        JNZ pass4
pass5:  LDA pass
        INR A
        STA pass
        CPI 3
        JC pass1
        CALL crlf
        LHLD datap
        JMP pic0

; STRIKE: A = an ink; returns A = its character in the current pass. Keeps BC, DE, HL.
strike: PUSH H
        PUSH D
        MOV L,A
        ADD A
        ADD L                   ; 3 * ink
        MOV L,A
        LDA pass
        ADD L
        MOV E,A
        MVI D,0
        LHLD inkp
        DAD D
        MOV A,M
        POP D
        POP H
        RET
