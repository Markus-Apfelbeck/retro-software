# CalcSim Chess NeXT.app for OPENSTEP 4.2 (m68k), built on the guest with NeXT's cc.
#
# The app links the engine core's board and move generator (for legality, notation and the end
# of the game); the search runs in the engine binary, a separate process the app talks UCI to.
# Art (TIFFs and geometry.h) comes from tools/render_sprites.py on the host, in ./art.

# The engine is Willi, the 68k chess engine of this repository. ../getwilli.sh puts the version that this program was
# built with into ../willi.
ENGINE = ../willi/c
WILLI = ../willi
CFLAGS = -O2 -m68040 -Wall -I$(ENGINE) -I$(WILLI) -Iart
# The app's name has spaces, which make cannot hold in a target: the two programs are built in
# ./build, and `all` puts the bundle together from them.
NAME = CalcSim Chess NeXT
APP = $(NAME).app
B = build
# the application icon (tools/gen-icon.py) in the executable's __ICON segment, as NeXT's app.make
# links it and HP41CV.app does: the File Viewer and the Dock show it
ICONFLAGS = -sectcreate __ICON __header Chess040.iconheader -segprot __ICON r r -sectcreate __ICON app Chess040.tiff

all: $(B)/app $(B)/chess040
	rm -rf "$(APP)"
	mkdir "$(APP)" "$(APP)/Resources"
	cp $(B)/app "$(APP)/$(NAME)"
	cp $(B)/chess040 "$(APP)/chess040"
	cp art/*.tiff "$(APP)/Resources/"
	cp -r Positions "$(APP)/Positions"

# eval.c looks into the table of king and pawn against king, so kpk_data.c belongs to the rules too.
$(B)/app: Chess040.m notation.c notation.h $(ENGINE)/board.c $(ENGINE)/movegen.c $(ENGINE)/eval.c $(ENGINE)/eval_tuned.c $(ENGINE)/kpk_data.c art/geometry.h Chess040.tiff Chess040.iconheader
	-mkdir $(B) 2>/dev/null   # OPENSTEP 4.2's mkdir has no -p
	cc $(CFLAGS) $(ICONFLAGS) -o $@ Chess040.m notation.c $(ENGINE)/board.c $(ENGINE)/movegen.c $(ENGINE)/eval.c $(ENGINE)/eval_tuned.c $(ENGINE)/kpk_data.c -framework AppKit -framework Foundation

# The engine as it plays: Willi III.3, the full profile with its 8 MB table, and all 18 of willi's 68020-040 routines.
# Built here, not by willi/Makefile: OPENSTEP 4.2's make (GNU make of 1996) has neither that Makefile's $(if)
# nor its order-only prerequisites, and its mkdir no -p. The commands are willi's NeXT line (willi/README.md):
# -static objects (13.7 % more nodes a second on the emulated NeXTstation, the same nodes), -DASM68K, -m68040.
# The three lists are willi/Makefile's CORE, PROG and ROUTINES; ../check.sh compares them.
WILLI_CORE = board movegen perft see eval eval_tuned kpk_data tt search
WILLI_PROG = uci main
WILLI_ROUTINES = gencap enprise seeatt seege makemove genfull evaluate attacked givescheck pawnfill qsearch \
           checkinfo legalnic legalfilt sortstable pickcap pickquiet mobscan
WILLI_CFLAGS = -O3 -fomit-frame-pointer -m68040 -Wall -static -DASM68K -I$(WILLI)/c -I$(WILLI)
$(B)/chess040:
	-mkdir $(B) $(B)/willi $(B)/willi/m68k 2>/dev/null
	for f in $(WILLI_CORE); do cc $(WILLI_CFLAGS) -c $(WILLI)/c/$$f.c -o $(B)/willi/$$f.o || exit 1; done
	for f in $(WILLI_PROG); do cc $(WILLI_CFLAGS) -c $(WILLI)/uci/$$f.c -o $(B)/willi/$$f.o || exit 1; done
	for f in $(WILLI_ROUTINES); do cc -c $(WILLI)/m68k/68020-040/$$f.s -o $(B)/willi/m68k/$$f.o || exit 1; done
	cc -O3 -fomit-frame-pointer -m68040 -o $@ $(B)/willi/*.o $(B)/willi/m68k/*.o

clean:
	rm -rf $(B) "$(APP)"
