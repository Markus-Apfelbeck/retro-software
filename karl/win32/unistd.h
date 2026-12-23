/*
 * unistd.h -- the C library's, and profil() (win32/system.c), which the command "profbench" calls: Windows NT has
 * none, so that command writes an empty profile. Our own code, MIT licence.
 */
#ifndef KARL_WIN32_UNISTD_H
#define KARL_WIN32_UNISTD_H
#include_next <unistd.h>
int profil(void *buffer, unsigned long size, unsigned long offset, unsigned int scale);
#endif
