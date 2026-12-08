all: bite messiah.lod
bite: bite.c events.h
	cc -O -Wall -o bite bite.c -framework SoundKit
messiah.lod: messiah.asm layout.inc
	asm56000 -a -b -l messiah.asm
