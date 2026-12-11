# HP41CV.app for OPENSTEP 4.2 (NeXT's cc: gcc 2.7.2 with Objective-C), and hp41test, the test
# vectors on the core. "make" builds both; "make install" copies the app to /LocalApps (root).
CFLAGS = -O -Wall
CORE = core/nut.c core/hp41.c core/selftest41.c
APP = HP41CV.app
# the application icon in the executable's __ICON segment, as NeXT's app.make links it: the
# Workspace's File Viewer and the Dock read it there (HP41CV.tiff: tools/gen-icon.py)
ICONFLAGS = -sectcreate __ICON __header HP41CV.iconheader -segprot __ICON r r -sectcreate __ICON app HP41CV.tiff

all: $(APP)/HP41CV hp41test

$(APP)/HP41CV: HP41CV.tiff HP41CV.iconheader HP41CV_main.m HP41Controller.m HP41Face.m HP41Paper.m HP41Controller.h HP41Face.h HP41Paper.h $(CORE) core/hp41.h core/nut.h core/tables41.h core/selftest41.h
	[ -d $(APP) ] || mkdir $(APP)
	[ -d $(APP)/Resources ] || mkdir $(APP)/Resources
	cp tests/vectors41.txt $(APP)/Resources/
	cp HP41CV.tiff $(APP)/
	cc $(CFLAGS) $(ICONFLAGS) -o $(APP)/HP41CV HP41CV_main.m HP41Controller.m HP41Face.m HP41Paper.m $(CORE) -framework AppKit -framework Foundation -framework SoundKit

hp41test: $(CORE) core/hp41test.c
	cc $(CFLAGS) -o hp41test $(CORE) core/hp41test.c

install: $(APP)/HP41CV
	rm -rf /LocalApps/$(APP)
	cp -r $(APP) /LocalApps/

clean:
	rm -rf $(APP) hp41test *.o
