all: Messiah messiah.lod
Messiah: Messiah.o movements.o
	cc -O -Wall -o Messiah Messiah.o movements.o -framework AppKit -framework Foundation -framework SoundKit
Messiah.o: Messiah.m stage.h movements.h rings.h
	cc -O -Wall -c Messiah.m
movements.o: movements.c movements.h
	cc -c movements.c
messiah.lod: messiah.asm layout.inc
	asm56000 -a -b -l messiah.asm
