/*
 * version.h -- the release and the engine's name, in this one place. The program prints them, and front/title.py
 * writes them on the title picture: after a change run amiga/intro_data.py.
 *
 * A neural network with 96 sums for each side judges the positions (c/net.c). front/text.h says so on the page of keys.
 */
#ifndef WILLI_AMIGA_VERSION_H
#define WILLI_AMIGA_VERSION_H
#define RELEASE "next test"
#define ENGINE "Willi V NNUE 96"
/* Both stand in the program once, in room of a fixed size (a500.c): another name changes these bytes and moves nothing. */
#define RELEASE_ROOM 12
#define ENGINE_ROOM 20
extern const char release_name[RELEASE_ROOM], engine_name[ENGINE_ROOM];
#endif
