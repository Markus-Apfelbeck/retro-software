/* bite.c - Messiah on the NeXT: the musical bites (Messiah on the NeXT): boots messiah.lod (eight FM voices, stage mix, reverb),
 * streams it DSP -> DAC at 44.1 kHz and sends the score's messages (address, value) on time through
 * the host interface.  Usage: bite bite.lod */
#import <sound/sound.h>
#import <sound/sounddriver.h>
#import <stdio.h>
#import <stdlib.h>
#import <libc.h>
#import <sys/time.h>
#import "events.h"

static void check(int err, const char *what)
{
    if (err) { fprintf(stderr, "%s: %s (%d)\n", what, SNDSoundError(err), err); exit(1); }
}

static double now(void)
{
    struct timeval tv;
    gettimeofday(&tv, NULL);
    return tv.tv_sec * 1000.0 + tv.tv_usec / 1000.0;
}

int main(int argc, char **argv)
{
    port_t dev = PORT_NULL, owner = PORT_NULL, cmd = PORT_NULL, reply = PORT_NULL;
    int protocol, err, i, n = sizeof(score) / sizeof(score[0]), late = 0, writes = 0;
    SNDSoundStruct *core;
    double t0, t, worst = 0;

    if (argc < 2) { fprintf(stderr, "usage: bite file.lod\n"); return 2; }
    check(SNDAcquire(SND_ACCESS_OUT | SND_ACCESS_DSP, 0, 0, 0, NULL_NEGOTIATION_FUN, 0, &dev, &owner), "acquire");
    snddriver_set_ramp(dev, 0);
    check(snddriver_get_dsp_cmd_port(dev, owner, &cmd), "cmd port");
    protocol = SNDDRIVER_DSP_PROTO_RAW;
    check(snddriver_stream_setup(dev, owner, SNDDRIVER_STREAM_DSP_TO_SNDOUT_44, 512, 2,
                                 48 * 1024, 64 * 1024, &protocol, &reply), "stream");
    check(snddriver_dsp_protocol(dev, owner, protocol), "protocol");
    check(SNDReadDSPfile(argv[1], &core, NULL), "read DSP file");
    check(SNDBootDSP(dev, owner, core), "boot");
    usleep(2500000);            /* the stream's start-up (Phase 0: gaps in the first 2 s) */
    t0 = now();
    /* every 25 ms, all messages whose sending time has come, in one write (the driver takes a
     * limited number of writes a second: one write a message failed with -203 in a dense passage) */
    i = 0;
    while (i < n) {
        static int buf[3 * 512];
        int k = 0;
        t = now() - t0;
        while (i < n && score[i][0] <= t && k < 512) {
            if (t - score[i][0] > worst) worst = t - score[i][0];
            if (t - score[i][0] > 300) late++;
            buf[3 * k] = score[i][1]; buf[3 * k + 1] = score[i][2]; buf[3 * k + 2] = score[i][3];
            k++; i++;
        }
        if (k) {
            err = snddriver_dsp_write(cmd, buf, 3 * k, sizeof(int), SNDDRIVER_LOW_PRIORITY);
            if (err) { fprintf(stderr, "write at message %d: %d\n", i, err); break; }
            writes++;
        }
        usleep(25000);
    }
    while (now() - t0 < SCORE_MS) usleep(100000);
    printf("bite: %d messages in %d writes, %d sent later than 300 ms (they would play late), worst %.1f ms\n", n, writes, late, worst);
    snddriver_dsp_reset(cmd, SNDDRIVER_HIGH_PRIORITY);
    SNDRelease(SND_ACCESS_OUT | SND_ACCESS_DSP, dev, owner);
    return 0;
}
