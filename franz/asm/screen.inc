; screen.inc: written by tools/mkscreen.py; do not edit.
; in the screen's map (pictures.asm): the font, characters $20 to $7E, eight rows of five dots from bit 7; the help page
FONT    EQU $A000
HELP    EQU $A928
HELPN   EQU 19
; the pieces by code: 22 rows of 6 bytes
PIECES  FDB 0,$A2F8,$A400,$A508,0,$A610,$A718,$A820,0,$A37C,$A484,$A58C,0,$A694,$A79C,$A8A4
; two pixels of a piece on a square to one byte of the screen: 16 bytes for each colour of the square
PAIRS   EQU *
        FCB $22,$25,$26,$22,$52,$55,$56,$52,$62,$65,$66,$62,$22,$25,$26,$22
        FCB $11,$15,$16,$11,$51,$55,$56,$51,$61,$65,$66,$61,$11,$15,$16,$11
        FCB $44,$45,$46,$44,$54,$55,$56,$54,$64,$65,$66,$64,$44,$45,$46,$44
        FCB $33,$35,$36,$33,$53,$55,$56,$53,$63,$65,$66,$63,$33,$35,$36,$33
START   EQU *
        FCB $04,$10,$11,$12,$13,$14,$15,$16,$17,$00,$01,$02,$03,$05,$06,$07
        FCB $74,$70,$71,$72,$73,$75,$76,$77,$60,$61,$62,$63,$64,$65,$66,$67
        FCB $03,$01,$01,$01,$01,$01,$01,$01,$01,$06,$02,$05,$07,$05,$02,$06
        FCB $0B,$0E,$0A,$0D,$0F,$0D,$0A,$0E,$09,$09,$09,$09,$09,$09,$09,$09
        FCB $00,$0F,$80,$00
