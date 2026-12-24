/* sound.h -- the A500 program's sounds and its tune, on Paula's own DMA (sound.c). Our own code, MIT licence. */
#ifndef WILLI_SOUND_H
#define WILLI_SOUND_H

int sound_open(void);                   /* takes the four channels and the samples' memory; 0: none to be had, all stays silent */
void sound_close(void);
void sound_play(int sound);             /* SOUND_... of view.h: begins it and returns; the tune ends */
void tune_play(void);                   /* begins the tune, unless it is playing */
void tune_stop(void);                   /* and takes its interrupt away: none is left when the engine thinks */

#endif
