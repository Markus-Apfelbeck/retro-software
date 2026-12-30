/*
 * play: tests wave playback as an ordinary Windows program does it
 *
 * play test                      several formats, pause, reset, start again
 * play beside PROGRAM ARGUMENTS  the program's wall-clock time alone and while a tone plays
 *
 * Copyright (C) 2026 the CalcSim authors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#include <windows.h>
#include <mmsystem.h>
#include <math.h>
#include <stdio.h>
#include <string.h>

#define PARTS 8                         /* so many buffers of 50 ms are under way */
static LONGLONG hertz;
static volatile LONG stop;

static double now(void)
{
    LARGE_INTEGER t;
    QueryPerformanceCounter(&t);
    return (double)t.QuadPart / hertz;
}

typedef struct {
    HWAVEOUT out;
    WAVEFORMATEX w;
    WAVEHDR head[PARTS];
    char data[PARTS][48000 / 20 * 4];
    HANDLE done;
    double phase, tone;
    int late, next;
} VOICE;

static int open_voice(VOICE *v, int rate, int channels, int bits, double tone)
{
    MMRESULT r;
    memset(v, 0, sizeof *v);
    v->tone = tone;
    v->w.wFormatTag = WAVE_FORMAT_PCM;
    v->w.nChannels = channels;
    v->w.nSamplesPerSec = rate;
    v->w.wBitsPerSample = bits;
    v->w.nBlockAlign = channels * bits / 8;
    v->w.nAvgBytesPerSec = rate * v->w.nBlockAlign;
    v->done = CreateEvent(NULL, FALSE, FALSE, NULL);
    r = waveOutOpen(&v->out, 0, &v->w, (DWORD_PTR)v->done, 0, CALLBACK_EVENT);
    if (r)
        printf("%d Hz, %d channels, %d bits: open refused, error %u\n", rate, channels, bits, r);
    return !r;
}

static void fill(VOICE *v, int k)
{
    int frames = v->w.nSamplesPerSec / 20, i, c;
    for (i = 0; i < frames; i++) {
        double y = 0.25 * sin(v->phase);
        v->phase += 2 * 3.14159265358979 * v->tone / v->w.nSamplesPerSec;
        for (c = 0; c < v->w.nChannels; c++)
            if (v->w.wBitsPerSample == 16)
                ((short *)v->data[k])[i * v->w.nChannels + c] = (short)(32767 * y);
            else
                v->data[k][i * v->w.nChannels + c] = (char)(128 + 127 * y);
    }
    v->head[k].lpData = v->data[k];
    v->head[k].dwBufferLength = frames * v->w.nBlockAlign;
}

/* Sends PARTS buffers and then as many as are wanted, each as soon as one comes back. */
static int feed(VOICE *v, int parts)
{
    int k, sent = 0;
    MMRESULT r;
    for (; sent < parts && !stop; sent++) {
        k = v->next++ % PARTS;
        while ((v->head[k].dwFlags & WHDR_PREPARED) && !(v->head[k].dwFlags & WHDR_DONE))
            if (WaitForSingleObject(v->done, 3000)) {
                printf("no buffer came back for 3 s after %d\n", sent);
                return 0;
            }
        if (v->head[k].dwFlags & WHDR_PREPARED)
            waveOutUnprepareHeader(v->out, &v->head[k], sizeof(WAVEHDR));
        fill(v, k);
        v->head[k].dwFlags = 0;
        waveOutPrepareHeader(v->out, &v->head[k], sizeof(WAVEHDR));
        if ((r = waveOutWrite(v->out, &v->head[k], sizeof(WAVEHDR)))) {
            printf("write refused, error %u\n", r);
            return 0;
        }
    }
    return 1;
}

static void drain(VOICE *v)
{
    int k;
    double t = now();
    for (k = 0; k < PARTS; k++)
        while ((v->head[k].dwFlags & WHDR_PREPARED) && !(v->head[k].dwFlags & WHDR_DONE) && now() - t < 3)
            WaitForSingleObject(v->done, 100);
}

static void close_voice(VOICE *v)
{
    int k;
    waveOutReset(v->out);
    for (k = 0; k < PARTS; k++)
        if (v->head[k].dwFlags & WHDR_PREPARED)
            waveOutUnprepareHeader(v->out, &v->head[k], sizeof(WAVEHDR));
    printf("close: %u\n", waveOutClose(v->out));
    CloseHandle(v->done);
}

static VOICE voice;

static void whole(int rate, int channels, int bits, double tone, int parts)
{
    double t = now();
    if (!open_voice(&voice, rate, channels, bits, tone))
        return;
    feed(&voice, parts);
    drain(&voice);
    printf("%d Hz, %d channels, %d bits: %.2f s of a %.0f Hz tone in %.3f s; ", rate, channels, bits, parts / 20.0, tone, now() - t);
    close_voice(&voice);
    fflush(stdout);
}

static int rate, channels;
static DWORD WINAPI player(void *unused)
{
    (void)unused;
    if (open_voice(&voice, rate, channels, 16, 440)) {
        while (!stop && feed(&voice, 1))
            ;
        close_voice(&voice);
    }
    return 0;
}

static void beside(char *program, int r, int c)
{
    STARTUPINFOA s;
    PROCESS_INFORMATION p;
    HANDLE thread = NULL;
    double t;
    memset(&s, 0, sizeof s);
    s.cb = sizeof s;
    stop = 0, rate = r, channels = c;
    if (r) {
        thread = CreateThread(NULL, 0, player, NULL, 0, NULL);
        SetThreadPriority(thread, THREAD_PRIORITY_TIME_CRITICAL);
        Sleep(500);
    }
    t = now();
    if (!CreateProcessA(NULL, program, NULL, NULL, TRUE, 0, NULL, NULL, &s, &p)) {
        printf("cannot start %s: %lu\n", program, GetLastError());
        ExitProcess(1);
    }
    WaitForSingleObject(p.hProcess, INFINITE);
    printf("sound %d Hz, %d channels: the program took %.3f s\n", r, c, now() - t);
    fflush(stdout);
    stop = 1;
    if (thread)
        WaitForSingleObject(thread, 5000);
    stop = 0;
}

int main(int n, char **words)
{
    char line[512] = "";
    LARGE_INTEGER f;
    WAVEOUTCAPSA caps;
    int i;

    QueryPerformanceFrequency(&f);
    hertz = f.QuadPart;
    printf("wave devices: %u\n", waveOutGetNumDevs());
    if (!waveOutGetDevCapsA(0, &caps, sizeof caps))
        printf("the first: %s, formats %08lx, %u channels\n", caps.szPname, caps.dwFormats, caps.wChannels);
    if (n > 2 && !strcmp(words[1], "beside")) {
        for (i = 2; i < n; i++)
            strcat(strcat(line, i > 2 ? " " : ""), words[i]);
        for (i = 0; i < 3; i++) {
            beside(line, 0, 0);
            beside(line, 44100, 2);
        }
        return 0;
    }
    whole(44100, 2, 16, 440, 40);
    whole(22050, 1, 16, 880, 40);
    whole(11025, 1, 8, 660, 20);
    if (open_voice(&voice, 44100, 2, 16, 550)) {
        feed(&voice, 20);
        printf("pause: %u", waveOutPause(voice.out));
        Sleep(500);
        printf(", on: %u\n", waveOutRestart(voice.out));
        feed(&voice, 20);
        printf("reset: %u\n", waveOutReset(voice.out));
        Sleep(300);
        feed(&voice, 20);
        drain(&voice);
        close_voice(&voice);
    }
    whole(12345, 2, 16, 440, 20);
    whole(44100, 2, 16, 440, 20);
    printf("end\n");
    return 0;
}
