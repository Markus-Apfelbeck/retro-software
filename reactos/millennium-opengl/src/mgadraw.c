/*
 * mgadraw.sys: triangles by the drawing engine of a Matrox Millennium (MGA-2064W), beside the system's own display driver
 *
 * Copyright (C) 2026 the CalcSim authors
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * Written from Matrox's "MGA-2064W Specification", 10470-MS-0300 (February 1996).
 *
 * The display driver sets the mode and draws in the visible picture without the engine. This driver uses the engine
 * alone, and only in the upper half of an 8 MB card: a visible picture of 1024 by 768 in 32 bits ends below it. The
 * registers are not given to programs; every request is checked here, and the engine's own clipping window (which
 * cannot be switched off) keeps it in its surface.
 *
 * Refused: a card with less memory. Not yet: a visible picture larger than half of it, a surface for each program: one
 * program at a time can open the device.
 */
#include <ntddk.h>
#include "mgadraw.h"

#define MATROX 0x102b
#define MGA_2064W 0x0519
#define CONTROL_BYTES 0x4000
#define MEMORY_BYTES 0x800000
#define FIRST_FREE 0x400000
#define MOST_LINES 2048

/* Registers in the control window, table 3-4. A write to the same place 100h higher starts the engine. */
enum {
    DWGCTL = 0x1c00, MACCESS = 0x1c04, ZORG = 0x1c0c, PLNWT = 0x1c1c, FCOL = 0x1c24, SGN = 0x1c58,
    AR0 = 0x1c60, AR1 = 0x1c64, AR2 = 0x1c68, AR4 = 0x1c70, AR5 = 0x1c74, AR6 = 0x1c78,
    CXBNDRY = 0x1c80, FXBNDRY = 0x1c84, YDSTLEN = 0x1c88, PITCH = 0x1c8c, YDSTORG = 0x1c94, YTOP = 0x1c98, YBOT = 0x1c9c,
    DR0 = 0x1cc0, START = 0x100, FIFOSTATUS = 0x1e10, STATUS = 0x1e14
};
#define FREE_PLACES 0x3f                /* FIFOSTATUS: of 32 */
#define ENGINE_BUSY (1 << 16)           /* STATUS */
#define PIXELS_32 2                     /* MACCESS */
#define NO_DITHER (1 << 30)
#define LEFT_BACK (1 << 1)              /* SGN: the edge goes to the left */
#define RIGHT_BACK (1 << 5)
/* DWGCTL */
#define TRAPEZOID 4
#define SHADE_WITH_DEPTH (3 << 4)
#define SHADE_ALONE (7 << 4)            /* the depth is compared, not written */
#define SOLID (1 << 11)
#define EDGES_UPRIGHT (3 << 12)         /* arzero and sgnzero */
#define NO_SHIFT (1 << 14)
#define COPY (12 << 16)

typedef struct {
    volatile UCHAR *control;
    UCHAR *memory;
    FAST_MUTEX engine;
    ULONG operations;
} CARD;

static void put(CARD *card, ULONG at, ULONG v)
{
    WRITE_REGISTER_ULONG((ULONG *)(card->control + at), v);
}

/* Whether `places` registers can be written at once; for 0 places, whether the engine has finished everything. */
static BOOLEAN is_ready(CARD *card, ULONG places)
{
    if (places)
        return (READ_REGISTER_ULONG((ULONG *)(card->control + FIFOSTATUS)) & FREE_PLACES) >= places;
    return !(READ_REGISTER_ULONG((ULONG *)(card->control + STATUS)) & ENGINE_BUSY);
}

static NTSTATUS wait_until_ready(CARD *card, ULONG places)
{
    LARGE_INTEGER a_while;
    int i;

    for (i = 0; i < 100000; i++)
        if (is_ready(card, places))
            return STATUS_SUCCESS;
    a_while.QuadPart = -10000;          /* 1 ms */
    for (i = 0; i < 1000; i++) {
        KeDelayExecutionThread(KernelMode, FALSE, &a_while);
        if (is_ready(card, places))
            return STATUS_SUCCESS;
    }
    return STATUS_IO_TIMEOUT;
}

/*
 * A card with less memory answers in its upper half with the lower one, or not at all: a word written there is then lost when
 * its shadows are written. The three words are put back.
 */
static BOOLEAN has_all_memory(CARD *card)
{
    static const ULONG at[3] = {MEMORY_BYTES - 16, MEMORY_BYTES / 2 - 16, MEMORY_BYTES / 4 - 16};
    ULONG before[3], read;
    int i;

    for (i = 0; i < 3; i++)
        before[i] = READ_REGISTER_ULONG((ULONG *)(card->memory + at[i]));
    for (i = 0; i < 3; i++)
        WRITE_REGISTER_ULONG((ULONG *)(card->memory + at[i]), 0x4d474130 + i);
    read = READ_REGISTER_ULONG((ULONG *)(card->memory + at[0]));
    for (i = 2; i >= 0; i--)
        WRITE_REGISTER_ULONG((ULONG *)(card->memory + at[i]), before[i]);
    return read == 0x4d474130;
}

static BOOLEAN lies_behind(ULONG address, ULONG bytes)
{
    return address >= FIRST_FREE && address % 512 == 0 && address < MEMORY_BYTES && bytes <= MEMORY_BYTES - address;
}

static BOOLEAN surface_is_right(const MGADRAW_SURFACE *s)
{
    ULONG pixels;

    /* pitches the engine can multiply with */
    if (s->pitch != 640 && s->pitch != 800 && s->pitch != 1024 && s->pitch != 1280 && s->pitch != 1600)
        return FALSE;
    if (s->width == 0 || s->width > s->pitch || s->height == 0 || s->height > MOST_LINES)
        return FALSE;
    pixels = s->pitch * s->height;
    return lies_behind(s->colour, 4 * pixels) && lies_behind(s->depth, 2 * pixels) &&
           (s->colour + 4 * pixels <= s->depth || s->depth + 2 * pixels <= s->colour);
}

static BOOLEAN edge_is_right(const MGADRAW_EDGE *e)
{
    /* without a major step the engine would never leave the line; its counters have 18 bits */
    return e->x >= -0x8000 && e->x < 0x8000 && e->major > 0 && e->major < 0x20000 && e->minor > -0x20000 &&
           e->minor < 0x20000 && e->error >= -0x20000 && e->error < 0x20000;
}

static BOOLEAN trapezoid_is_right(const MGADRAW_TRAPEZOID *t)
{
    if (t->y < -0x8000 || t->y >= 0x8000 || t->lines <= 0 || t->lines > MOST_LINES)
        return FALSE;
    if (t->kind == MGADRAW_FILL)
        return t->left.x >= -0x8000 && t->left.x < 0x8000 && t->right.x >= -0x8000 && t->right.x < 0x8000;
    return t->kind == MGADRAW_SHADE && edge_is_right(&t->left) && edge_is_right(&t->right) && t->compare <= MGADRAW_GREATER_EQUAL && t->compare != 1;
}

/* What every operation needs first. */
static void choose_surface(CARD *card, const MGADRAW_SURFACE *s)
{
    ULONG origin = s->colour / 4;

    put(card, PITCH, s->pitch);
    put(card, YDSTORG, origin);
    put(card, MACCESS, PIXELS_32 | NO_DITHER);
    put(card, CXBNDRY, (s->width - 1) << 16);
    put(card, YTOP, origin);
    put(card, YBOT, origin + (s->height - 1) * s->pitch);
    put(card, ZORG, (s->depth - 2 * origin) & 0x7fffff);
}

static ULONG set_edge(CARD *card, const MGADRAW_EDGE *e, ULONG major, ULONG error, ULONG minor, ULONG back)
{
    put(card, major, e->major);
    put(card, error, e->error);
    put(card, minor, e->minor < 0 ? e->minor : -e->minor);
    return e->minor < 0 ? back : 0;
}

/*
 * The engine's registers are written through a FIFO of 32 places. The card holds up a write that finds it full with PCI
 * retries, so that normally nobody has to look. But it does so only up to a limit, a bit in its configuration
 * (noretry in OPTION) takes the retries away for chip sets that cannot bear them, and while they last the processor
 * stands still. So each group of writes waits for its room first.
 */
#define PLACES_SURFACE 7
#define PLACES_FILL 5
#define PLACES_SHADE 24

static NTSTATUS draw(CARD *card, const MGADRAW_TRAPEZOID *t)
{
    static const UCHAR first[4] = {0, 4, 8, 12};  /* DR0 depth, DR4 red, DR8 green, DR12 blue */
    NTSTATUS status = wait_until_ready(card, t->kind == MGADRAW_FILL ? PLACES_FILL : PLACES_SHADE);
    ULONG sign;
    int i;

    if (!NT_SUCCESS(status))
        return status;
    put(card, PLNWT, t->keep_colour ? 0 : 0xffffffff);  /* the depth is written all the same */
    if (t->kind == MGADRAW_FILL) {
        put(card, DWGCTL, TRAPEZOID | SOLID | EDGES_UPRIGHT | NO_SHIFT | COPY);
        put(card, FCOL, t->colour);
    } else {
        put(card, DWGCTL, TRAPEZOID | (t->keep_depth ? SHADE_ALONE : SHADE_WITH_DEPTH) | t->compare << 8 | NO_SHIFT | COPY);
        sign = set_edge(card, &t->left, AR0, AR1, AR2, LEFT_BACK);
        sign |= set_edge(card, &t->right, AR6, AR4, AR5, RIGHT_BACK);
        put(card, SGN, sign);
        for (i = 0; i < 4; i++) {
            put(card, DR0 + 4 * first[i], t->start[i]);
            put(card, DR0 + 4 * (first[i] + 2), t->along[i]);
            put(card, DR0 + 4 * (first[i] + 3), t->down[i]);
        }
        put(card, FCOL, 0);
    }
    put(card, FXBNDRY, (ULONG)t->right.x << 16 | (t->left.x & 0xffff));
    put(card, YDSTLEN + START, (ULONG)t->y << 16 | t->lines);
    card->operations++;
    return STATUS_SUCCESS;
}

static NTSTATUS draw_list(CARD *card, const MGADRAW_LIST *list, ULONG bytes)
{
    ULONG head = FIELD_OFFSET(MGADRAW_LIST, trapezoid), i;
    NTSTATUS status;

    if (bytes < head || list->count > (bytes - head) / sizeof(MGADRAW_TRAPEZOID) || !surface_is_right(&list->surface))
        return STATUS_INVALID_PARAMETER;
    for (i = 0; i < list->count; i++)
        if (!trapezoid_is_right(&list->trapezoid[i]))
            return STATUS_INVALID_PARAMETER;
    ExAcquireFastMutex(&card->engine);
    status = wait_until_ready(card, PLACES_SURFACE);
    if (NT_SUCCESS(status))
        choose_surface(card, &list->surface);
    for (i = 0; i < list->count && NT_SUCCESS(status); i++)
        status = draw(card, &list->trapezoid[i]);
    ExReleaseFastMutex(&card->engine);
    return status;
}

/* `buffer` holds the request and takes the answer. */
static NTSTATUS read_piece(CARD *card, void *buffer, ULONG in, ULONG room, ULONG *answer)
{
    MGADRAW_PIECE piece;
    NTSTATUS status;
    ULONG line;

    if (in < sizeof piece)
        return STATUS_INVALID_PARAMETER;
    piece = *(MGADRAW_PIECE *)buffer;
    if (piece.address < FIRST_FREE || piece.address >= MEMORY_BYTES || (piece.address | piece.bytes | piece.step) & 3)
        return STATUS_INVALID_PARAMETER;
    if (piece.bytes == 0 || piece.bytes > piece.step || piece.lines == 0 || piece.lines > MOST_LINES ||
        piece.step > (MEMORY_BYTES - piece.address) / piece.lines)
        return STATUS_INVALID_PARAMETER;
    *answer = piece.lines * piece.bytes;
    if (*answer > room)
        return STATUS_BUFFER_TOO_SMALL;
    ExAcquireFastMutex(&card->engine);
    status = wait_until_ready(card, 0);
    if (NT_SUCCESS(status))
        for (line = 0; line < piece.lines; line++)
            READ_REGISTER_BUFFER_ULONG((ULONG *)(card->memory + piece.address + line * piece.step),
                                       (ULONG *)((UCHAR *)buffer + line * piece.bytes), piece.bytes / 4);
    ExReleaseFastMutex(&card->engine);
    return status;
}

static NTSTATUS finish(IRP *irp, NTSTATUS status, ULONG bytes)
{
    irp->IoStatus.Status = status;
    irp->IoStatus.Information = NT_SUCCESS(status) ? bytes : 0;
    IoCompleteRequest(irp, IO_NO_INCREMENT);
    return status;
}

static NTSTATUS NTAPI open_or_close(DEVICE_OBJECT *device, IRP *irp)
{
    (void)device;
    return finish(irp, STATUS_SUCCESS, 0);
}

static NTSTATUS NTAPI control(DEVICE_OBJECT *device, IRP *irp)
{
    CARD *card = device->DeviceExtension;
    IO_STACK_LOCATION *io = IoGetCurrentIrpStackLocation(irp);
    ULONG in = io->Parameters.DeviceIoControl.InputBufferLength;
    ULONG out = io->Parameters.DeviceIoControl.OutputBufferLength;
    void *buffer = irp->AssociatedIrp.SystemBuffer;

    switch (io->Parameters.DeviceIoControl.IoControlCode) {
    case IOCTL_MGADRAW_ASK: {
        MGADRAW_ANSWER *a = buffer;

        if (out < sizeof *a)
            return finish(irp, STATUS_BUFFER_TOO_SMALL, 0);
        a->version = MGADRAW_VERSION;
        a->memory = MEMORY_BYTES;
        a->first_free = FIRST_FREE;
        a->operations = card->operations;
        return finish(irp, STATUS_SUCCESS, sizeof *a);
    }
    case IOCTL_MGADRAW_DRAW:
        return finish(irp, draw_list(card, buffer, in), 0);
    case IOCTL_MGADRAW_READ: {
        ULONG answer = 0;
        NTSTATUS status = read_piece(card, buffer, in, out, &answer);

        return finish(irp, status, answer);
    }
    }
    return finish(irp, STATUS_INVALID_DEVICE_REQUEST, 0);
}

/* The card's windows in memory: its control registers and its picture memory. */
static BOOLEAN find_card(PHYSICAL_ADDRESS *registers, PHYSICAL_ADDRESS *memory)
{
    PCI_COMMON_CONFIG c;
    PCI_SLOT_NUMBER slot;
    ULONG bus, device;

    for (bus = 0; bus < 256; bus++)
        for (device = 0; device < PCI_MAX_DEVICES; device++) {
            slot.u.AsULONG = 0;
            slot.u.bits.DeviceNumber = device;
            if (HalGetBusData(PCIConfiguration, bus, slot.u.AsULONG, &c, PCI_COMMON_HDR_LENGTH) < PCI_COMMON_HDR_LENGTH)
                continue;
            if (c.VendorID != MATROX || c.DeviceID != MGA_2064W || !(c.Command & PCI_ENABLE_MEMORY_SPACE))
                continue;
            registers->QuadPart = c.u.type0.BaseAddresses[0] & PCI_ADDRESS_MEMORY_ADDRESS_MASK;
            memory->QuadPart = c.u.type0.BaseAddresses[1] & PCI_ADDRESS_MEMORY_ADDRESS_MASK;
            return registers->QuadPart && memory->QuadPart;
        }
    return FALSE;
}

static void unmap(CARD *card)
{
    if (card->control)
        MmUnmapIoSpace((void *)card->control, CONTROL_BYTES);
    if (card->memory)
        MmUnmapIoSpace(card->memory, MEMORY_BYTES);
}

static void NTAPI unload(DRIVER_OBJECT *driver)
{
    UNICODE_STRING link;

    RtlInitUnicodeString(&link, L"\\DosDevices\\MgaDraw");
    IoDeleteSymbolicLink(&link);
    unmap(driver->DeviceObject->DeviceExtension);
    IoDeleteDevice(driver->DeviceObject);
}

NTSTATUS NTAPI DriverEntry(DRIVER_OBJECT *driver, UNICODE_STRING *path)
{
    PHYSICAL_ADDRESS registers, memory;
    UNICODE_STRING name, link;
    DEVICE_OBJECT *device;
    NTSTATUS status;
    CARD *card;

    (void)path;
    if (!find_card(&registers, &memory)) {
        DbgPrint("mgadraw: no MGA-2064W\n");
        return STATUS_NO_SUCH_DEVICE;
    }
    RtlInitUnicodeString(&name, L"\\Device\\MgaDraw");
    RtlInitUnicodeString(&link, L"\\DosDevices\\MgaDraw");
    status = IoCreateDevice(driver, sizeof(CARD), &name, 0x8000, 0, TRUE /* one program at a time */, &device);
    if (!NT_SUCCESS(status))
        return status;
    card = device->DeviceExtension;
    RtlZeroMemory(card, sizeof *card);
    ExInitializeFastMutex(&card->engine);
    card->control = MmMapIoSpace(registers, CONTROL_BYTES, MmNonCached);
    card->memory = MmMapIoSpace(memory, MEMORY_BYTES, MmNonCached);
    status = card->control && card->memory ? wait_until_ready(card, 0) : STATUS_INSUFFICIENT_RESOURCES;
    if (NT_SUCCESS(status) && !has_all_memory(card)) {
        DbgPrint("mgadraw: the card has less than 8 MB\n");
        status = STATUS_NOT_SUPPORTED;
    }
    if (NT_SUCCESS(status))
        status = IoCreateSymbolicLink(&link, &name);
    if (!NT_SUCCESS(status)) {
        unmap(card);
        IoDeleteDevice(device);
        return status;
    }
    driver->MajorFunction[IRP_MJ_CREATE] = open_or_close;
    driver->MajorFunction[IRP_MJ_CLOSE] = open_or_close;
    driver->MajorFunction[IRP_MJ_DEVICE_CONTROL] = control;
    driver->DriverUnload = unload;
    DbgPrint("mgadraw: registers at %08lx, memory at %08lx, status %08lx\n", registers.LowPart, memory.LowPart,
             READ_REGISTER_ULONG((ULONG *)(card->control + STATUS)));
    return STATUS_SUCCESS;
}
