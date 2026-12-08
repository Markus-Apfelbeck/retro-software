; Written by altair/altair-programs/picture/picture.py from panel.png (60 x 15, margin 6, gamma 1.0, contrast 1.0, dither False). Do not edit.
; INKS: 16 inks, the characters of strikes 1-3 (space: none), with the measured darkness.
INKS:
        DB 020h,020h,020h   ; [   ] 0.000
        DB 027h,020h,020h   ; ['  ] 0.023
        DB 03Ah,020h,020h   ; [:  ] 0.045
        DB 02Ah,020h,020h   ; [*  ] 0.083
        DB 03Ah,02Bh,020h   ; [:+ ] 0.118
        DB 02Bh,02Ah,020h   ; [+* ] 0.155
        DB 058h,020h,020h   ; [X  ] 0.173
        DB 04Fh,020h,020h   ; [O  ] 0.211
        DB 04Dh,020h,020h   ; [M  ] 0.238
        DB 02Eh,057h,020h   ; [.W ] 0.264
        DB 02Ah,057h,020h   ; [*W ] 0.293
        DB 058h,023h,020h   ; [X# ] 0.325
        DB 023h,038h,020h   ; [#8 ] 0.356
        DB 04Dh,023h,020h   ; [M# ] 0.388
        DB 048h,023h,057h   ; [H#W] 0.411
        DB 04Dh,023h,038h   ; [M#8] 0.441
; the picture: per line n, then n bytes ink<<4 | run-1; 0 ends
picture:
        DB 005h,005h,03Fh,03Fh,03Fh,03Bh
        DB 007h,005h,030h,00Fh,00Fh,00Fh,009h,030h
        DB 007h,005h,030h,00Fh,00Fh,00Fh,009h,030h
        DB 028h,005h,030h,006h,050h,000h,050h,000h,0F0h,000h,050h,000h,0F0h,000h,050h,000h
        DB 050h,000h,050h,000h,0F0h,001h,050h,005h,050h,000h,050h,001h,0F0h,000h,050h,000h
        DB 050h,001h,050h,000h,050h,001h,0F0h,006h,030h
        DB 007h,005h,030h,00Fh,00Fh,00Fh,009h,030h
        DB 028h,005h,030h,006h,050h,000h,050h,002h,050h,001h,050h,000h,050h,000h,050h,002h
        DB 050h,000h,050h,000h,050h,001h,0F0h,000h,050h,000h,050h,001h,050h,000h,050h,000h
        DB 050h,001h,050h,001h,050h,000h,050h,006h,030h
        DB 008h,005h,030h,00Fh,00Eh,0E0h,00Fh,009h,030h
        DB 024h,005h,030h,00Ch,080h,001h,080h,000h,080h,000h,080h,002h,080h,000h,080h,000h
        DB 080h,001h,080h,000h,080h,000h,080h,001h,080h,000h,080h,000h,080h,001h,080h,001h
        DB 080h,000h,080h,006h,030h
        DB 022h,005h,030h,00Ch,0E0h,001h,0E0h,000h,0E0h,000h,0E0h,002h,0E0h,000h,0E0h,000h
        DB 0E0h,003h,0E0h,000h,0E0h,001h,0E0h,000h,0E0h,000h,0E0h,001h,0E0h,001h,0E0h,000h
        DB 0E0h,006h,030h
        DB 007h,005h,030h,00Fh,00Fh,00Fh,009h,030h
        DB 016h,005h,030h,002h,080h,008h,080h,002h,080h,002h,080h,003h,080h,002h,080h,002h
        DB 080h,002h,080h,003h,080h,00Dh,030h
        DB 016h,005h,030h,002h,0E0h,008h,0E0h,002h,0E0h,002h,0E0h,003h,0E0h,002h,0E0h,002h
        DB 0E0h,002h,0E0h,003h,0E0h,00Dh,030h
        DB 007h,005h,030h,07Fh,07Fh,07Fh,079h,030h
        DB 007h,005h,030h,00Fh,00Fh,00Fh,009h,030h
        DB 005h,005h,03Fh,03Fh,03Fh,03Bh
        DB 0
