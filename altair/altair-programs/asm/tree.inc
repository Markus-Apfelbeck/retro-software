; Written by altair/altair-programs/picture/picture.py from tree.png (36 x 16, margin 18, gamma 1.0, contrast 1.0, dither False). Do not edit.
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
        DB 005h,00Fh,00Dh,010h,004h,0F0h
        DB 009h,00Fh,004h,010h,00Ch,0A0h,0F0h,0A0h,003h,010h
        DB 006h,00Fh,00Fh,002h,030h,040h,020h
        DB 00Bh,00Fh,003h,010h,004h,010h,006h,060h,050h,040h,030h,020h
        DB 00Ah,00Fh,00Fh,000h,060h,000h,050h,040h,030h,0F0h,030h
        DB 009h,00Fh,00Eh,030h,060h,051h,060h,040h,020h,033h
        DB 009h,00Fh,005h,010h,009h,030h,051h,0F0h,031h,020h
        DB 00Ah,00Fh,00Dh,060h,000h,052h,030h,041h,031h,0F0h,021h
        DB 00Ch,00Fh,00Ah,030h,061h,053h,040h,060h,040h,020h,040h,034h,021h
        DB 009h,00Fh,00Ch,030h,002h,060h,051h,040h,031h,020h
        DB 00Bh,00Fh,002h,010h,00Ah,030h,060h,051h,042h,031h,0F0h,020h
        DB 008h,00Fh,00Bh,062h,051h,000h,044h,033h,021h
        DB 00Eh,00Fh,007h,010h,000h,060h,000h,060h,054h,040h,030h,042h,034h,0F0h,021h
        DB 009h,00Fh,006h,063h,055h,043h,0F0h,041h,036h,022h
        DB 004h,00Fh,00Fh,002h,0A2h
        DB 00Fh,00Fh,003h,022h,030h,023h,030h,023h,030h,023h,030h,023h,030h,023h,030h,022h
        DB 0
