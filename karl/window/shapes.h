/*
 * shapes.h -- the pieces of the flat board as smooth pictures of any size; without Windows.
 *
 * Our own code, MIT licence.
 */
#ifndef SHAPES_H
#define SHAPES_H

/* Draws a piece (kind and colour as in board.h) into size x size dots of four bytes, the first row on top: blue, green and red, each
 * already multiplied by how much of the dot is covered, and that cover, 0 to 255. work: size x size floats. */
void shape_picture(unsigned char *dots, float *work, int size, int kind, int black);

/* Lays such a dot over one of the ground. */
#define SHAPE_OVER(ground, dot, cover) ((unsigned char)((dot) + ((ground) * (255 - (cover)) + 127) / 255))

#endif
