/*
 * csc4232.sys: wave playback on the Crystal CS4232 of an ISA plug and play board, for ReactOS
 *
 * Copyright (C) 2026 the CalcSim authors
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * A miniport for the WaveCyclic port of portcls: one playback stream, 8 and 16 bits, mono and stereo, at the rates the chip has.
 * The chip repeats a DMA buffer by itself and interrupts every 10 ms; the port then fills the part that was just played.
 * Register names (R0..R3, I0..I15) are those of the CS4232 data sheet, DS145PP5. Volume and recording are not in it.
 *
 * For tests: made with -DREPORT it writes C:\csc4232.txt at each closed stream. -DSLOW_US=n lets every tenth interrupt take n microseconds.
 */
#define INITGUID
#define TCHAR WCHAR                     /* mingw's ksmedia.h uses it without a header for it */
typedef struct KSRTAUDIO_HWLATENCY KSRTAUDIO_HWLATENCY;
typedef struct KSRTAUDIO_HWREGISTER KSRTAUDIO_HWREGISTER;
#include <ntddk.h>
#include <stdarg.h>
#include <portcls.h>

static PDEVICE_OBJECT adapter_device;    /* one card only */

#define TAG 0x32334343                  /* 'CC32' */
#define BUFFER 16384
#define INTERVALS 8                     /* at most so many interrupts a turn of the buffer: 80 ms */
#define MCE 0x40                        /* R0: mode change enable */

typedef struct STREAM STREAM;
typedef struct {
    IMiniportWaveCyclic face;
    LONG references;
    PUCHAR port;
    PPORTWAVECYCLIC owner;
    PINTERRUPTSYNC interrupt;
    PDMACHANNELSLAVE dma;
    PSERVICEGROUP group;
    STREAM *stream;
    LONG interrupts, foreign;
    LONG left;                          /* interrupts until the chip is halted; 0: it plays on */
    BOOLEAN plays;
} CARD;

struct STREAM {
    IMiniportWaveCyclicStream face;
    LONG references;
    CARD *card;
    UCHAR format;                       /* I8 */
    ULONG rate, block, interval;        /* bytes a frame; frames an interrupt */
    ULONG intervals;                    /* interrupts a turn of the buffer */
    ULONG heard;                        /* where the chip was when the port last asked */
    BOOLEAN started, silence8;
    LONG runs;
};

/* ---------------------------------------------------------------- the chip */

static void put(CARD *c, UCHAR index, UCHAR value)
{
    WRITE_PORT_UCHAR(c->port, index);
    WRITE_PORT_UCHAR(c->port + 1, value);
}

static UCHAR get(CARD *c, UCHAR index)
{
    WRITE_PORT_UCHAR(c->port, index);
    return READ_PORT_UCHAR(c->port + 1);
}

static void rest(LONG milliseconds)
{
    LARGE_INTEGER t;

    t.QuadPart = -10000LL * milliseconds;
    KeDelayExecutionThread(KernelMode, FALSE, &t);
}

/* I8, bits 3 to 0: the divider and the crystal */
static const struct { ULONG rate; UCHAR code; } rates[] = {
    { 8000, 0x0 }, { 11025, 0x3 }, { 16000, 0x2 }, { 18900, 0x5 }, { 22050, 0x7 }, { 32000, 0x6 }, { 33075, 0xd },
    { 37800, 0x9 }, { 44100, 0xb }, { 48000, 0xc }
};

/* Only while nothing plays and the chip's interrupt pin is off: afterwards the registers belong to the interrupt's lock. */
static NTSTATUS set_format(CARD *c, UCHAR format, ULONG interval)
{
    int i;

    put(c, MCE | 8, format);
    READ_PORT_UCHAR(c->port + 1);
    put(c, MCE | 9, 0x08);              /* I9: calibrate, two DMA channels */
    WRITE_PORT_UCHAR(c->port, 9);       /* the mode change ends, calibration begins */
    rest(10);
    for (i = 0; i < 50 && ((READ_PORT_UCHAR(c->port) & 0x80) || (get(c, 11) & 0x20)); i++)
        rest(10);
    if (i == 50)
        return STATUS_IO_TIMEOUT;
    put(c, 15, (UCHAR)(interval - 1));
    put(c, 14, (UCHAR)((interval - 1) >> 8));
    return STATUS_SUCCESS;
}

static NTSTATUS NTAPI play(PINTERRUPTSYNC sync, PVOID context)
{
    CARD *c = context;

    UNREFERENCED_PARAMETER(sync);
    WRITE_PORT_UCHAR(c->port + 2, 0);
    put(c, 6, 0);                       /* I6, I7: both converters on, no attenuation */
    put(c, 7, 0);
    put(c, 10, 2);                      /* I10: interrupt pin on */
    put(c, 9, get(c, 9) | 1);           /* I9: playback on */
    c->left = 0;
    c->plays = TRUE;
    return STATUS_SUCCESS;
}

static NTSTATUS NTAPI halt(PINTERRUPTSYNC sync, PVOID context)
{
    CARD *c = context;

    UNREFERENCED_PARAMETER(sync);
    put(c, 9, get(c, 9) & ~1);
    put(c, 6, 0x80);
    put(c, 7, 0x80);
    put(c, 10, 0);
    WRITE_PORT_UCHAR(c->port + 2, 0);
    c->plays = FALSE;
    return STATUS_SUCCESS;
}

static NTSTATUS NTAPI play_out(PINTERRUPTSYNC sync, PVOID context)
{
    CARD *c = context;

    UNREFERENCED_PARAMETER(sync);
    c->left = c->stream->intervals + 1;
    return STATUS_SUCCESS;
}

static NTSTATUS NTAPI on_interrupt(PINTERRUPTSYNC sync, PVOID context)
{
    CARD *c = context;

    if (!(READ_PORT_UCHAR(c->port + 2) & 1)) {
        c->foreign++;
        return STATUS_UNSUCCESSFUL;
    }
    WRITE_PORT_UCHAR(c->port + 2, 0);
    c->interrupts++;
#ifdef SLOW_US
    if (c->interrupts % 10 == 0) {
        ULONG left;
        for (left = SLOW_US; left; left -= min(left, 50))
            KeStallExecutionProcessor(min(left, 50));
    }
#endif
    if (c->left && !--c->left)
        halt(sync, c);
    c->group->lpVtbl->RequestService(c->group);
    return STATUS_SUCCESS;
}

#ifdef REPORT
int _vsnprintf(char *to, size_t room, const char *format, va_list words);

static void report(const char *format, ...)
{
    UNICODE_STRING name = RTL_CONSTANT_STRING(L"\\??\\C:\\csc4232.txt");
    OBJECT_ATTRIBUTES o;
    IO_STATUS_BLOCK io;
    LARGE_INTEGER end = { .LowPart = FILE_WRITE_TO_END_OF_FILE, .HighPart = -1 };
    HANDLE file;
    char line[200];
    va_list words;
    int n;

    if (KeGetCurrentIrql() != PASSIVE_LEVEL)
        return;
    va_start(words, format);
    n = _vsnprintf(line, sizeof line, format, words);
    va_end(words);
    InitializeObjectAttributes(&o, &name, OBJ_KERNEL_HANDLE | OBJ_CASE_INSENSITIVE, NULL, NULL);
    if (n <= 0 || ZwCreateFile(&file, FILE_APPEND_DATA | SYNCHRONIZE, &o, &io, NULL, FILE_ATTRIBUTE_NORMAL, FILE_SHARE_READ,
                               FILE_OPEN_IF, FILE_SYNCHRONOUS_IO_NONALERT | FILE_NON_DIRECTORY_FILE, NULL, 0))
        return;
    ZwWriteFile(file, NULL, NULL, NULL, &io, line, n, &end, NULL);
    ZwClose(file);
}
#else
#define report(...) ((void)0)
#endif

/* ---------------------------------------------------------------- the stream */

static NTSTATUS NTAPI stream_query(IMiniportWaveCyclicStream *me, REFIID id, PVOID *out)
{
    if (!IsEqualGUID(id, &IID_IUnknown) && !IsEqualGUID(id, &IID_IMiniportWaveCyclicStream)) {
        *out = NULL;
        return STATUS_INVALID_PARAMETER;
    }
    *out = me;
    me->lpVtbl->AddRef(me);
    return STATUS_SUCCESS;
}

static ULONG NTAPI stream_add(IMiniportWaveCyclicStream *me)
{
    return InterlockedIncrement(&((STREAM *)me)->references);
}

static ULONG NTAPI stream_release(IMiniportWaveCyclicStream *me)
{
    STREAM *s = (STREAM *)me;
    CARD *c = s->card;
    ULONG left = InterlockedDecrement(&s->references);

    if (left)
        return left;
    c->interrupt->lpVtbl->CallSynchronizedRoutine(c->interrupt, halt, c);
    if (s->started)
        c->dma->lpVtbl->Stop(c->dma);
    report("stream closed: %lu Hz, %lu bytes a frame, started %ld times, interrupts %ld, others %ld\r\n", s->rate, s->block, s->runs,
           c->interrupts, c->foreign);
    c->stream = NULL;
    c->face.lpVtbl->Release(&c->face);
    ExFreePoolWithTag(s, TAG);
    return 0;
}

/* A format the chip has: fills in I8, the rate and the size of a frame */
static NTSTATUS understand(PKSDATAFORMAT format, STREAM *s)
{
    WAVEFORMATEX *w = &((PKSDATAFORMAT_WAVEFORMATEX)format)->WaveFormatEx;
    ULONG i;

    if (format->FormatSize < sizeof(KSDATAFORMAT_WAVEFORMATEX) || !IsEqualGUID(&format->MajorFormat, &KSDATAFORMAT_TYPE_AUDIO) ||
        !IsEqualGUID(&format->SubFormat, &KSDATAFORMAT_SUBTYPE_PCM) || !IsEqualGUID(&format->Specifier, &KSDATAFORMAT_SPECIFIER_WAVEFORMATEX))
        return STATUS_INVALID_PARAMETER;
    if (w->wFormatTag != WAVE_FORMAT_PCM || w->nChannels < 1 || w->nChannels > 2 || (w->wBitsPerSample != 8 && w->wBitsPerSample != 16))
        return STATUS_INVALID_PARAMETER;
    for (i = 0; i < RTL_NUMBER_OF(rates); i++)
        if (rates[i].rate == w->nSamplesPerSec) {
            s->format = rates[i].code | (w->nChannels == 2 ? 0x10 : 0) | (w->wBitsPerSample == 16 ? 0x40 : 0);
            s->rate = w->nSamplesPerSec;
            s->block = w->nChannels * w->wBitsPerSample / 8;
            s->silence8 = w->wBitsPerSample == 8;
            s->interval = s->rate / 100;
            return STATUS_SUCCESS;
        }
    return STATUS_INVALID_PARAMETER;
}

/* The port has taken the buffer's size when the stream was made, so a new format needs a new stream. */
static NTSTATUS NTAPI stream_format(IMiniportWaveCyclicStream *me, PKSDATAFORMAT format)
{
    STREAM *s = (STREAM *)me, asked;
    NTSTATUS status = understand(format, &asked);

    if (status)
        return status;
    return asked.format == s->format ? STATUS_SUCCESS : STATUS_INVALID_PARAMETER;
}

/*
 * The answer is the most the port copies at one interrupt. One interval would do if none ever came late; after a late one the port
 * has to catch up with several, or it stays behind for good and old parts are heard again. So it may fill the whole buffer.
 */
static ULONG NTAPI stream_frequency(IMiniportWaveCyclicStream *me, ULONG asked, PULONG bytes)
{
    STREAM *s = (STREAM *)me;

    UNREFERENCED_PARAMETER(asked);
    *bytes = s->intervals * s->interval * s->block;
    return 10;
}

/*
 * The DMA channel is set up once, at the first start, and stays so. Without requests of the chip it stands still, and after a pause
 * or a stop playback goes on where the port believes it to be.
 *
 * The port gives a program its data back when they are copied to the buffer, up to a turn of it before they are heard, and a program
 * that has all its data back closes the device. So the chip plays one more turn before it halts: without it the end of each sound is
 * missing. The interrupt counts the turn, since the port may have stopped filling the buffer by then.
 */
static NTSTATUS NTAPI stream_state(IMiniportWaveCyclicStream *me, KSSTATE state)
{
    STREAM *s = (STREAM *)me;
    CARD *c = s->card;

    if (state != KSSTATE_RUN) {
        if (c->plays && KeGetCurrentIrql() == PASSIVE_LEVEL) {
            LONG i;

            c->interrupt->lpVtbl->CallSynchronizedRoutine(c->interrupt, play_out, c);
            for (i = 0; i < 4 * INTERVALS && *(volatile BOOLEAN *)&c->plays; i++)
                rest(10);
        }
        return c->interrupt->lpVtbl->CallSynchronizedRoutine(c->interrupt, halt, c);
    }
    if (!s->started) {
        NTSTATUS status = c->dma->lpVtbl->Start(c->dma, c->dma->lpVtbl->BufferSize(c->dma), TRUE);
        if (!NT_SUCCESS(status))
            return status;
        s->started = TRUE;
    }
    s->runs++;
    return c->interrupt->lpVtbl->CallSynchronizedRoutine(c->interrupt, play, c);
}

static void NTAPI stream_silence(IMiniportWaveCyclicStream *me, PVOID buffer, ULONG bytes)
{
    RtlFillMemory(buffer, bytes, ((STREAM *)me)->silence8 ? 0x80 : 0);
}

/*
 * The port asks just before it fills the part that was played since it last asked. Without new data it leaves some of the old there,
 * which a turn later would be heard again; so that part is made silent first.
 */
static NTSTATUS NTAPI stream_position(IMiniportWaveCyclicStream *me, PULONG position)
{
    STREAM *s = (STREAM *)me;
    ULONG size = s->card->dma->lpVtbl->BufferSize(s->card->dma), at = 0;
    PUCHAR buffer = s->card->dma->lpVtbl->SystemAddress(s->card->dma);

    if (s->started) {
        at = (size - s->card->dma->lpVtbl->ReadCounter(s->card->dma)) % size;
        at -= at % s->block;
        if (at < s->heard) {
            stream_silence(me, buffer + s->heard, size - s->heard);
            s->heard = 0;
        }
        stream_silence(me, buffer + s->heard, at - s->heard);
        s->heard = at;
    }
    *position = at;
    return STATUS_SUCCESS;
}

static NTSTATUS NTAPI stream_normalize(IMiniportWaveCyclicStream *me, PLONGLONG position)
{
    STREAM *s = (STREAM *)me;

    *position = *position * 10000000 / (s->rate * s->block);
    return STATUS_SUCCESS;
}

static IMiniportWaveCyclicStreamVtbl stream_table = {
    stream_query, stream_add, stream_release, stream_format, stream_frequency, stream_state, stream_position, stream_normalize,
    stream_silence
};

/* ---------------------------------------------------------------- the card */

static KSDATARANGE_AUDIO played = {
    { { sizeof(KSDATARANGE_AUDIO), 0, 0, 0, { STATICGUIDOF(KSDATAFORMAT_TYPE_AUDIO) }, { STATICGUIDOF(KSDATAFORMAT_SUBTYPE_PCM) },
        { STATICGUIDOF(KSDATAFORMAT_SPECIFIER_WAVEFORMATEX) } } },
    2, 8, 16, 8000, 48000
};
static KSDATARANGE analog = {
    { sizeof(KSDATARANGE), 0, 0, 0, { STATICGUIDOF(KSDATAFORMAT_TYPE_AUDIO) }, { STATICGUIDOF(KSDATAFORMAT_SUBTYPE_ANALOG) },
      { STATICGUIDOF(KSDATAFORMAT_SPECIFIER_NONE) } }
};
static PKSDATARANGE played_ranges[] = { (PKSDATARANGE)&played }, analog_ranges[] = { &analog };
static GUID audio = { STATICGUIDOF(KSCATEGORY_AUDIO) }, speaker = { STATICGUIDOF(KSNODETYPE_SPEAKER) };
static GUID converter = { STATICGUIDOF(KSNODETYPE_DAC) };

static PCPIN_DESCRIPTOR pins[] = {
    { 1, 1, 0, NULL, { 0, NULL, 0, NULL, 1, played_ranges, KSPIN_DATAFLOW_IN, KSPIN_COMMUNICATION_SINK, &audio, NULL, { 0 } } },
    { 0, 0, 0, NULL, { 0, NULL, 0, NULL, 1, analog_ranges, KSPIN_DATAFLOW_OUT, KSPIN_COMMUNICATION_NONE, &speaker, NULL, { 0 } } }
};
static PCNODE_DESCRIPTOR nodes[] = { { 0, NULL, &converter, NULL } };
static PCCONNECTION_DESCRIPTOR links[] = { { PCFILTER_NODE, 0, 0, 1 }, { 0, 0, PCFILTER_NODE, 1 } };
static PCFILTER_DESCRIPTOR description = {
    0, NULL, sizeof(PCPIN_DESCRIPTOR), RTL_NUMBER_OF(pins), pins, sizeof(PCNODE_DESCRIPTOR), RTL_NUMBER_OF(nodes), nodes,
    RTL_NUMBER_OF(links), links, 0, NULL
};

static NTSTATUS NTAPI card_query(IMiniportWaveCyclic *me, REFIID id, PVOID *out)
{
    if (!IsEqualGUID(id, &IID_IUnknown) && !IsEqualGUID(id, &IID_IMiniport) && !IsEqualGUID(id, &IID_IMiniportWaveCyclic)) {
        *out = NULL;
        return STATUS_INVALID_PARAMETER;
    }
    *out = me;
    me->lpVtbl->AddRef(me);
    return STATUS_SUCCESS;
}

static ULONG NTAPI card_add(IMiniportWaveCyclic *me)
{
    return InterlockedIncrement(&((CARD *)me)->references);
}

static ULONG NTAPI card_release(IMiniportWaveCyclic *me)
{
    CARD *c = (CARD *)me;
    ULONG left = InterlockedDecrement(&c->references);

    if (left)
        return left;
    if (c->interrupt) {
        c->interrupt->lpVtbl->Disconnect(c->interrupt);
        c->interrupt->lpVtbl->Release(c->interrupt);
    }
    if (c->dma) {
        c->dma->lpVtbl->FreeBuffer(c->dma);
        c->dma->lpVtbl->Release(c->dma);
    }
    if (c->group)
        c->group->lpVtbl->Release(c->group);
    ExFreePoolWithTag(c, TAG);
    return 0;
}

static NTSTATUS NTAPI card_describe(IMiniportWaveCyclic *me, PPCFILTER_DESCRIPTOR *out)
{
    UNREFERENCED_PARAMETER(me);
    *out = &description;
    return STATUS_SUCCESS;
}

static NTSTATUS NTAPI card_intersect(IMiniportWaveCyclic *me, ULONG pin, PKSDATARANGE range, PKSDATARANGE mine, ULONG room, PVOID out,
                                     PULONG size)
{
    UNREFERENCED_PARAMETER(me);
    UNREFERENCED_PARAMETER(pin);
    UNREFERENCED_PARAMETER(range);
    UNREFERENCED_PARAMETER(mine);
    UNREFERENCED_PARAMETER(room);
    UNREFERENCED_PARAMETER(out);
    UNREFERENCED_PARAMETER(size);
    return STATUS_NOT_IMPLEMENTED;      /* the port does it */
}

/*
 * The port's NewSlaveDmaChannel cannot be used in ReactOS 0.4.16: the object it makes denies the interface it is asked for, and the
 * channel's number is not passed on. The object has the slave channel's functions all the same, in their usual order.
 */
static NTSTATUS new_channel(CARD *c, PDEVICE_OBJECT device, PRESOURCELIST resources)
{
    PCM_PARTIAL_RESOURCE_DESCRIPTOR r = resources->lpVtbl->FindTranslatedEntry(resources, CmResourceTypeDma, 0);
    DEVICE_DESCRIPTION d;

    if (!r)
        return STATUS_DEVICE_CONFIGURATION_ERROR;
    RtlZeroMemory(&d, sizeof d);
    d.Version = DEVICE_DESCRIPTION_VERSION;
    d.AutoInitialize = TRUE;
    d.DmaChannel = r->u.Dma.Channel;
    d.InterfaceType = Isa;
    d.DmaWidth = Width8Bits;
    d.DmaSpeed = Compatible;
    d.MaximumLength = BUFFER;
    return PcNewDmaChannel((PDMACHANNEL *)&c->dma, NULL, NonPagedPool, &d, device);
}

static NTSTATUS NTAPI card_init(IMiniportWaveCyclic *me, PUNKNOWN adapter, PRESOURCELIST resources, PPORTWAVECYCLIC port)
{
    CARD *c = (CARD *)me;
    PCM_PARTIAL_RESOURCE_DESCRIPTOR r = resources->lpVtbl->FindTranslatedEntry(resources, CmResourceTypePort, 0);
    NTSTATUS status;
    const char *step = "service group";

    UNREFERENCED_PARAMETER(adapter);
    if (!r)
        return STATUS_DEVICE_CONFIGURATION_ERROR;
    c->port = (PUCHAR)(ULONG_PTR)r->u.Port.Start.LowPart;       /* the codec's is the first */
    c->owner = port;
    status = PcNewServiceGroup(&c->group, NULL);
    if (NT_SUCCESS(status) && (step = "dma channel"))
        status = new_channel(c, adapter_device, resources);
    if (NT_SUCCESS(status) && (step = "buffer"))
        status = c->dma->lpVtbl->AllocateBuffer(c->dma, BUFFER, NULL);
    if (NT_SUCCESS(status) && (step = "interrupt")) {
        halt(NULL, c);
        status = PcNewInterruptSync(&c->interrupt, NULL, resources, 0, InterruptSyncModeNormal);
    }
    if (NT_SUCCESS(status))
        status = c->interrupt->lpVtbl->RegisterServiceRoutine(c->interrupt, on_interrupt, c, FALSE);
    if (NT_SUCCESS(status) && (step = "connect"))
        status = c->interrupt->lpVtbl->Connect(c->interrupt);
    report("card at %lx: last step %s, %08lx\r\n", (ULONG)(ULONG_PTR)c->port, step, status);
    return status;
}

static NTSTATUS NTAPI card_stream(IMiniportWaveCyclic *me, PMINIPORTWAVECYCLICSTREAM *out, PUNKNOWN outer, POOL_TYPE pool, ULONG pin,
                                  BOOLEAN capture, PKSDATAFORMAT format, PDMACHANNEL *dma, PSERVICEGROUP *group)
{
    CARD *c = (CARD *)me;
    STREAM *s;
    NTSTATUS status;
    ULONG bytes;

    UNREFERENCED_PARAMETER(pool);
    if (outer || pin || capture)
        return STATUS_INVALID_PARAMETER;
    if (c->stream)
        return STATUS_DEVICE_BUSY;
    s = ExAllocatePoolWithTag(NonPagedPool, sizeof *s, TAG);
    if (!s)
        return STATUS_INSUFFICIENT_RESOURCES;
    RtlZeroMemory(s, sizeof *s);
    s->face.lpVtbl = &stream_table;
    s->references = 1;
    s->card = c;
    status = understand(format, s);
    if (NT_SUCCESS(status))
        status = set_format(c, s->format, s->interval);
    if (!NT_SUCCESS(status)) {
        ExFreePoolWithTag(s, TAG);
        return status;
    }
    bytes = s->interval * s->block;
    s->intervals = min(INTERVALS, BUFFER / bytes);
    c->dma->lpVtbl->SetBufferSize(c->dma, bytes * s->intervals);
    c->interrupts = c->foreign = 0;
    c->stream = s;
    me->lpVtbl->AddRef(me);
    c->dma->lpVtbl->AddRef(c->dma);
    c->group->lpVtbl->AddRef(c->group);
    *dma = (PDMACHANNEL)c->dma;
    *group = c->group;
    *out = &s->face;
    return STATUS_SUCCESS;
}

static IMiniportWaveCyclicVtbl card_table = {
    card_query, card_add, card_release, card_describe, card_intersect, card_init, card_stream
};

/* ---------------------------------------------------------------- the way to the speakers */

/*
 * A second filter behind the wave filter: from the converter over a sum to the line output. It has no controls yet. ReactOS 0.4.16
 * needs it all the same: its sound library stops at an assertion if a wave filter has no filter behind it (mmixer, controls.c).
 */
static GUID sum = { STATICGUIDOF(KSNODETYPE_SUM) };
static PCPIN_DESCRIPTOR way_pins[] = {
    { 0, 0, 0, NULL, { 0, NULL, 0, NULL, 1, analog_ranges, KSPIN_DATAFLOW_IN, KSPIN_COMMUNICATION_NONE, &audio, NULL, { 0 } } },
    { 0, 0, 0, NULL, { 0, NULL, 0, NULL, 1, analog_ranges, KSPIN_DATAFLOW_OUT, KSPIN_COMMUNICATION_NONE, &speaker, NULL, { 0 } } }
};
static PCNODE_DESCRIPTOR way_nodes[] = { { 0, NULL, &sum, NULL } };
static PCFILTER_DESCRIPTOR way_description = {
    0, NULL, sizeof(PCPIN_DESCRIPTOR), RTL_NUMBER_OF(way_pins), way_pins, sizeof(PCNODE_DESCRIPTOR), RTL_NUMBER_OF(way_nodes), way_nodes,
    RTL_NUMBER_OF(links), links, 0, NULL
};

typedef struct {
    IMiniportTopology face;
    LONG references;
} WAY;

static NTSTATUS NTAPI way_query(IMiniportTopology *me, REFIID id, PVOID *out)
{
    if (!IsEqualGUID(id, &IID_IUnknown) && !IsEqualGUID(id, &IID_IMiniport) && !IsEqualGUID(id, &IID_IMiniportTopology)) {
        *out = NULL;
        return STATUS_INVALID_PARAMETER;
    }
    *out = me;
    me->lpVtbl->AddRef(me);
    return STATUS_SUCCESS;
}

static ULONG NTAPI way_add(IMiniportTopology *me)
{
    return InterlockedIncrement(&((WAY *)me)->references);
}

static ULONG NTAPI way_release(IMiniportTopology *me)
{
    ULONG left = InterlockedDecrement(&((WAY *)me)->references);

    if (!left)
        ExFreePoolWithTag(me, TAG);
    return left;
}

static NTSTATUS NTAPI way_describe(IMiniportTopology *me, PPCFILTER_DESCRIPTOR *out)
{
    UNREFERENCED_PARAMETER(me);
    *out = &way_description;
    return STATUS_SUCCESS;
}

static NTSTATUS NTAPI way_intersect(IMiniportTopology *me, ULONG pin, PKSDATARANGE range, PKSDATARANGE mine, ULONG room, PVOID out,
                                    PULONG size)
{
    return card_intersect((IMiniportWaveCyclic *)me, pin, range, mine, room, out, size);
}

static NTSTATUS NTAPI way_init(IMiniportTopology *me, PUNKNOWN adapter, PRESOURCELIST resources, PPORTTOPOLOGY port)
{
    UNREFERENCED_PARAMETER(me);
    UNREFERENCED_PARAMETER(adapter);
    UNREFERENCED_PARAMETER(resources);
    UNREFERENCED_PARAMETER(port);
    return STATUS_SUCCESS;
}

static IMiniportTopologyVtbl way_table = { way_query, way_add, way_release, way_describe, way_intersect, way_init };

/* ---------------------------------------------------------------- the start */

/*
 * One port with its miniport, registered under a name. PcRegisterSubdevice of ReactOS 0.4.16 keeps the port's address but no
 * reference to it. A port released here would be gone when the first program opens the device, so a registered one stays until the
 * system ends.
 */
static NTSTATUS add_port(PDEVICE_OBJECT device, PIRP irp, PRESOURCELIST resources, REFCLSID kind, PUNKNOWN miniport, PWCHAR name,
                         PPORT *out)
{
    PPORT port;
    NTSTATUS status = PcNewPort(&port, kind);

    if (NT_SUCCESS(status)) {
        status = port->lpVtbl->Init(port, device, irp, miniport, NULL, resources);
        if (NT_SUCCESS(status))
            status = PcRegisterSubdevice(device, name, (PUNKNOWN)port);
        if (!NT_SUCCESS(status))
            port->lpVtbl->Release(port);
    }
    report("%S device: %08lx\r\n", name, status);
    *out = port;
    return status;
}

static NTSTATUS NTAPI start_card(PDEVICE_OBJECT device, PIRP irp, PRESOURCELIST resources)
{
    PPORT wave, way;
    CARD *c = ExAllocatePoolWithTag(NonPagedPool, sizeof *c, TAG);
    WAY *w = ExAllocatePoolWithTag(NonPagedPool, sizeof *w, TAG);
    NTSTATUS status;

    if (!c || !w) {
        if (c)
            ExFreePoolWithTag(c, TAG);
        if (w)
            ExFreePoolWithTag(w, TAG);
        return STATUS_INSUFFICIENT_RESOURCES;
    }
    adapter_device = device;
    RtlZeroMemory(c, sizeof *c);
    c->face.lpVtbl = &card_table;
    c->references = 1;
    w->face.lpVtbl = &way_table;
    w->references = 1;
    status = add_port(device, irp, resources, &CLSID_PortWaveCyclic, (PUNKNOWN)c, L"Wave", &wave);
    if (NT_SUCCESS(status))
        status = add_port(device, irp, resources, &CLSID_PortTopology, (PUNKNOWN)w, L"Topology", &way);
    if (NT_SUCCESS(status))
        status = PcRegisterPhysicalConnection(device, (PUNKNOWN)wave, 1, (PUNKNOWN)way, 0);
    report("connected: %08lx\r\n", status);
    c->face.lpVtbl->Release(&c->face);
    w->face.lpVtbl->Release(&w->face);
    return status;
}

/* ---------------------------------------------------------------- resources */

/*
 * Two faults of ReactOS 0.4.16 stand between the chip and its resources; filter and add_interrupt go around them.
 *
 * It marks the first of several alternatives as required. If that one is taken, it tries none of the others. Marked as preferred,
 * all alternatives and all lists are tried.
 *
 * It takes the processor vectors 0 to 47, which the HAL reports as its own, for interrupt lines, so every line of an ISA card
 * counts as taken. The interrupts are therefore left out of the wishes; the first line wished for is remembered.
 */
static ULONG line;

static NTSTATUS filter(PDEVICE_OBJECT device, PIRP irp)
{
    PIO_RESOURCE_REQUIREMENTS_LIST wishes, mine;
    PIO_RESOURCE_LIST from, to;
    NTSTATUS status = PcForwardIrpSynchronous(device, irp);
    ULONG i, j;

    wishes = (PIO_RESOURCE_REQUIREMENTS_LIST)irp->IoStatus.Information;
    if (!wishes)
        wishes = IoGetCurrentIrpStackLocation(irp)->Parameters.FilterResourceRequirements.IoResourceRequirementList;
    if (!wishes || !(mine = ExAllocatePoolWithTag(PagedPool, wishes->ListSize, TAG)))
        return status;
    RtlCopyMemory(mine, wishes, wishes->ListSize);
    from = wishes->List;
    to = mine->List;
    line = 0;
    for (i = 0; i < wishes->AlternativeLists; i++) {
        to->Version = from->Version;
        to->Revision = from->Revision;
        to->Count = 0;
        for (j = 0; j < from->Count; j++) {
            PIO_RESOURCE_DESCRIPTOR wish = &from->Descriptors[j];

            if (wish->Type == CmResourceTypeInterrupt) {
                if (!line)
                    line = wish->u.Interrupt.MinimumVector;
                continue;
            }
            to->Descriptors[to->Count] = *wish;
            if (wish->Option == 0)
                to->Descriptors[to->Count].Option = IO_RESOURCE_PREFERRED;
            to->Count++;
        }
        from = (PIO_RESOURCE_LIST)&from->Descriptors[from->Count];
        to = (PIO_RESOURCE_LIST)&to->Descriptors[to->Count];
    }
    mine->ListSize = (ULONG)((PUCHAR)to - (PUCHAR)mine);
    if (irp->IoStatus.Information)
        ExFreePool((PVOID)irp->IoStatus.Information);
    irp->IoStatus.Information = (ULONG_PTR)mine;
    return STATUS_SUCCESS;
}

/* A copy of the system's list with the interrupt behind it. The new
   descriptor is reached by address: the header declares an array of one, and GCC may take an index behind it as impossible. */
static PCM_RESOURCE_LIST add_interrupt(PCM_RESOURCE_LIST list, ULONG level, ULONG vector, KAFFINITY processors)
{
    ULONG n = list->List[0].PartialResourceList.Count;
    ULONG size = FIELD_OFFSET(CM_RESOURCE_LIST, List[0].PartialResourceList.PartialDescriptors) + n * sizeof(CM_PARTIAL_RESOURCE_DESCRIPTOR);
    PCM_RESOURCE_LIST mine = ExAllocatePoolWithTag(PagedPool, size + sizeof(CM_PARTIAL_RESOURCE_DESCRIPTOR), TAG);
    PCM_PARTIAL_RESOURCE_DESCRIPTOR r;

    if (!mine)
        return NULL;
    RtlCopyMemory(mine, list, size);
    r = (PCM_PARTIAL_RESOURCE_DESCRIPTOR)((ULONG_PTR)mine + size);
    RtlZeroMemory(r, sizeof *r);
    r->Type = CmResourceTypeInterrupt;
    r->ShareDisposition = CmResourceShareDeviceExclusive;
    r->Flags = CM_RESOURCE_INTERRUPT_LATCHED;
    r->u.Interrupt.Level = level;
    r->u.Interrupt.Vector = vector;
    r->u.Interrupt.Affinity = processors;
    mine->List[0].PartialResourceList.Count = n + 1;
    return mine;
}

static NTSTATUS start(PDEVICE_OBJECT device, PIRP irp)
{
    PIO_STACK_LOCATION here = IoGetCurrentIrpStackLocation(irp);
    PCM_RESOURCE_LIST raw = here->Parameters.StartDevice.AllocatedResources, more = NULL;
    PCM_RESOURCE_LIST translated = here->Parameters.StartDevice.AllocatedResourcesTranslated, more_translated = NULL;
    NTSTATUS status;

    if (raw && translated && line) {
        KIRQL level = 0;
        KAFFINITY processors = 0;
        ULONG vector = HalGetInterruptVector(Isa, 0, line, line, &level, &processors);

        more = add_interrupt(raw, line, line, processors);
        more_translated = add_interrupt(translated, level, vector, processors);
        if (more && more_translated) {
            here->Parameters.StartDevice.AllocatedResources = more;
            here->Parameters.StartDevice.AllocatedResourcesTranslated = more_translated;
        }
    }
    status = PcDispatchIrp(device, irp);        /* the port copies the lists and passes them down */
    if (more)
        ExFreePoolWithTag(more, TAG);
    if (more_translated)
        ExFreePoolWithTag(more_translated, TAG);
    return status;
}

static NTSTATUS NTAPI on_pnp(PDEVICE_OBJECT device, PIRP irp)
{
    UCHAR minor = IoGetCurrentIrpStackLocation(irp)->MinorFunction;
    NTSTATUS status;

    if (minor == IRP_MN_START_DEVICE)
        return start(device, irp);
    if (minor != IRP_MN_FILTER_RESOURCE_REQUIREMENTS)
        return PcDispatchIrp(device, irp);
    status = filter(device, irp);
    irp->IoStatus.Status = status;
    IoCompleteRequest(irp, IO_NO_INCREMENT);
    return status;
}

static NTSTATUS NTAPI add_device(PDRIVER_OBJECT driver, PDEVICE_OBJECT bus)
{
    return PcAddAdapterDevice(driver, bus, start_card, 2, 0);
}

NTSTATUS NTAPI DriverEntry(PDRIVER_OBJECT driver, PUNICODE_STRING key)
{
    NTSTATUS status = PcInitializeAdapterDriver(driver, key, add_device);

    if (NT_SUCCESS(status))
        driver->MajorFunction[IRP_MJ_PNP] = on_pnp;
    return status;
}
