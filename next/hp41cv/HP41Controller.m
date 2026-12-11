/*
 * HP41CV.app: the controller. The machine runs at the calculator's own speed (about 6,300
 * instructions a second, the service manual's word time) from a 20 ms timer, or twenty times
 * faster ("Fast"); while it sleeps the Time Module's clock still runs. Continuous memory is a file
 * (~/Library/HP41CV/Memory.hp41), the module choice the user's defaults (domain HP41CV).
 */
#import "HP41Controller.h"
#import "HP41Face.h"
#import "HP41Paper.h"
#import <SoundKit/SoundKit.h>
#include <stdio.h>
#include <time.h>
#include <sys/time.h>
#include <libc.h>

#define INSTR_PER_SECOND 6300.0

enum { MOD_MATH, MOD_STAT, MOD_TIME, MOD_READER, MOD_PRINTER };
static NSString *MOD_KEYS[5] = { @"MathPac", @"StatPac", @"TimeModule", @"CardReader", @"Printer" };
static NSString *MOD_TITLES[5] = { @"Math Pac (port 1)", @"Stat Pac (port 2)", @"Time Module (port 3)", @"Card Reader", @"Printer" };

static double now_s(void)
{
    struct timeval tv;
    gettimeofday(&tv, 0);
    return tv.tv_sec + tv.tv_usec / 1e6;
}

static void line_cb(void *ctx, const struct hp41_print_line *l) { [(HP41Controller *)ctx printerLine:l]; }
static void eject_cb(void *ctx, const struct hp41_card *c, int wrote) { [(HP41Controller *)ctx cardEjected:c wrote:wrote != 0]; }
static void tone_cb(void *ctx, int fo) { [(HP41Controller *)ctx toneEdge:fo]; }

@implementation HP41Controller

- (struct hp41 *)machine { return &machine; }

/* ---- ROMs and modules ------------------------------------------------------------------------- */

- (NSString *)findRomDir
{
    NSFileManager *fm = [NSFileManager defaultManager];
    NSMutableArray *dirs = [NSMutableArray array];
    char *env = getenv("HP41_ROMS");
    int i;
    if (env) [dirs addObject:[NSString stringWithCString:env]];
    [dirs addObject:[NSHomeDirectory() stringByAppendingPathComponent:@"Library/HP41CV/ROMs"]];
    [dirs addObject:@"/LocalLibrary/HP41CV/ROMs"];
    [dirs addObject:[[[NSBundle mainBundle] resourcePath] stringByAppendingPathComponent:@"ROMs"]];
    for (i = 0; i < (int)[dirs count]; i++)
        if ([fm fileExistsAtPath:[[dirs objectAtIndex:i] stringByAppendingPathComponent:@"page0.rom"]] ||
            [fm fileExistsAtPath:[[dirs objectAtIndex:i] stringByAppendingPathComponent:@"NUT-CV.MOD"]]) return [dirs objectAtIndex:i];
    return nil;
}

- (BOOL)loadRom:(NSString *)name page:(int)page
{
    NSData *d = [NSData dataWithContentsOfFile:[romDir stringByAppendingPathComponent:name]];
    unsigned short w[4096];
    if (!d || hp41_parse_rom([d bytes], [d length], w)) return NO;
    hp41_load_page(&machine, page, 1, w, 0);
    return YES;
}

- (BOOL)loadMod:(NSString *)name port:(int)port
{
    NSData *d = [NSData dataWithContentsOfFile:[romDir stringByAppendingPathComponent:name]];
    char err[128];
    if (!d) return NO;
    return hp41_load_mod(&machine, [d bytes], [d length], port, err, sizeof err) > 0;
}

- (BOOL)module:(int)k
{
    NSUserDefaults *u = [NSUserDefaults standardUserDefaults];
    id v = [u objectForKey:MOD_KEYS[k]];
    return v ? [u boolForKey:MOD_KEYS[k]] : (k == MOD_READER || k == MOD_PRINTER);
}

/* Fits the modules the preferences ask for (the system pages stay). */
- (void)fitModules
{
    int p;
    for (p = 3; p < 16; p++) hp41_clear_page(&machine, p);
    hp41_printer_detach(&machine);
    hp41_reader_detach(&machine);
    hp41_timer_detach(&machine);
    if ([self module:MOD_MATH]) [self loadMod:@"MATH.MOD" port:1];
    if ([self module:MOD_STAT]) [self loadMod:@"STAT.MOD" port:2];
    if ([self module:MOD_TIME] && [self loadMod:@"TIME.MOD" port:3]) {
        time_t t = time(0);
        struct tm *lt = localtime(&t);
        hp41_timer_attach(&machine);
        hp41_timer_set_now(&machine, lt->tm_year + 1900, lt->tm_mon + 1, lt->tm_mday, lt->tm_hour, lt->tm_min, lt->tm_sec);
    }
    if ([self module:MOD_READER] && [self loadMod:@"CARD-RDR.MOD" port:0]) hp41_reader_attach(&machine);
    if ([self module:MOD_PRINTER] && ([self loadRom:@"page6.rom" page:6] || [self loadMod:@"PRINTER.MOD" port:0]))
        hp41_printer_attach(&machine, 1);
}

/* ---- continuous memory ------------------------------------------------------------------------ */

- (NSString *)memoryPath
{
    return [NSHomeDirectory() stringByAppendingPathComponent:@"Library/HP41CV/Memory.hp41"];
}

- (void)saveMemory
{
    unsigned char buf[32768];
    long n = hp41_save_state(&machine, buf, sizeof buf);
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *lib = [NSHomeDirectory() stringByAppendingPathComponent:@"Library"];
    if (n <= 0) return;
    if (![fm fileExistsAtPath:lib]) [fm createDirectoryAtPath:lib attributes:nil];
    lib = [lib stringByAppendingPathComponent:@"HP41CV"];
    if (![fm fileExistsAtPath:lib]) [fm createDirectoryAtPath:lib attributes:nil];
    [[NSData dataWithBytes:buf length:n] writeToFile:[self memoryPath] atomically:YES];
    lastSave = now_s();
}

- (void)restoreMemory
{
    NSData *d = [NSData dataWithContentsOfFile:[self memoryPath]];
    if (!d || hp41_load_state(&machine, [d bytes], [d length])) hp41_cold_start(&machine);
    if ([self module:MOD_TIME] && machine.timer.present) {
        time_t t = time(0);
        struct tm *lt = localtime(&t);
        hp41_timer_set_now(&machine, lt->tm_year + 1900, lt->tm_mon + 1, lt->tm_mday, lt->tm_hour, lt->tm_min, lt->tm_sec);
    }
}

/* ---- the machine's clock ---------------------------------------------------------------------- */

- (void)tick:(NSTimer *)t
{
    double now = now_s(), dt = now - lastTick;
    long budget;
    if (dt > 1.0) dt = 1.0;
    lastTick = now;
    if (machine.cpu.awake) {
        budget = (long)(dt * INSTR_PER_SECOND * (fast ? 20 : 1));
        if (budget < 1) budget = 1;
        hp41_run(&machine, budget);
    } else hp41_idle(&machine, (long)(dt * 1000));
    if (machine.display_version != shownVersion) {
        shownVersion = machine.display_version;
        [face setNeedsDisplayInRect:[HP41Face lcdRect]];
    }
    if (nedges) { if (++quietTicks > 3 && !machine.cpu.awake) [self playTone]; }
    if (now - lastSave > 10) [self saveMemory];
}

- (void)press:(int)code
{
    hp41_press(&machine, code);
    hp41_run(&machine, 200);
}

- (void)release:(int)code
{
    hp41_release(&machine, code);
}

- (void)tap:(int)code
{
    hp41_press(&machine, code);
    hp41_run(&machine, 3000);
    hp41_release(&machine, code);
    hp41_run(&machine, 60000);
}

/* ---- X on the pasteboard ---------------------------------------------------------------------- */

/* X (data register 3: sign digit 13, mantissa 12..3, exponent sign 2, exponent 1..0) as text */
- (NSString *)xString
{
    unsigned char *x = machine.ram[3];
    double v = 0;
    int i, e;
    char buf[64];
    if (x[13] != 0 && x[13] != 9) return nil;   /* ALPHA data */
    for (i = 12; i >= 3; i--) { if (x[i] > 9) return nil; v = v * 10 + x[i]; }
    v /= 1e9;
    e = x[1] * 10 + x[0];
    if (x[2] == 9) e = -(100 - e);
    while (e > 0) { v *= 10; e--; }
    while (e < 0) { v /= 10; e++; }
    if (x[13] == 9) v = -v;
    sprintf(buf, "%.10g", v);
    return [NSString stringWithCString:buf];
}

- (void)copyX:sender
{
    NSPasteboard *pb = [NSPasteboard generalPasteboard];
    NSString *s = [self xString];
    if (!s) { NSBeep(); return; }
    [pb declareTypes:[NSArray arrayWithObject:NSStringPboardType] owner:nil];
    [pb setString:s forType:NSStringPboardType];
}

/* types a number as keys: mantissa, CHS, EEX, exponent, CHS */
- (void)enterNumber:(NSString *)s
{
    char buf[64], *p, *ex;
    double v;
    int neg, eneg = 0;
    v = atof([s cString]);
    sprintf(buf, "%.10G", v < 0 ? -v : v);
    neg = v < 0;
    ex = strchr(buf, 'E');
    if (ex) { *ex++ = 0; if (*ex == '-') { eneg = 1; ex++; } else if (*ex == '+') ex++; }
    for (p = buf; *p; p++) {
        if (*p >= '0' && *p <= '9') [self tap:(*p == '0' ? hp41_key_code(1, 7) : hp41_key_code(1 + (*p - '1') % 3, 6 - (*p - '1') / 3))];
        else if (*p == '.') [self tap:hp41_key_code(2, 7)];
    }
    if (neg) [self tap:hp41_key_code(2, 3)];
    if (ex) {
        [self tap:hp41_key_code(3, 3)];
        while (*ex == '0' && ex[1]) ex++;
        for (p = ex; *p; p++) if (*p >= '0' && *p <= '9') [self tap:(*p == '0' ? hp41_key_code(1, 7) : hp41_key_code(1 + (*p - '1') % 3, 6 - (*p - '1') / 3))];
        if (eneg) [self tap:hp41_key_code(2, 3)];
    }
    [face setNeedsDisplay:YES];
}

- (void)pasteX:sender
{
    NSString *s = [[NSPasteboard generalPasteboard] stringForType:NSStringPboardType];
    if (s) [self enterNumber:s]; else NSBeep();
}

/* ---- the printer ------------------------------------------------------------------------------ */

- (void)printerLine:(const struct hp41_print_line *)line
{
    [paper addLine:line];
    if (![paperWindow isVisible]) [paperWindow orderFront:nil];
}

- (void)showPaper:sender { [paperWindow makeKeyAndOrderFront:nil]; }
- (void)printPaper:sender { [paper print:sender]; }
- (void)clearPaper:sender { [paper clear]; }
- (void)printKey:sender { hp41_printer_key(&machine, 0); }
- (void)advKey:sender { hp41_printer_key(&machine, 1); }
- (void)printerModeChanged:sender
{
    machine.printer.mode = [sender indexOfSelectedItem];
    [[NSUserDefaults standardUserDefaults] setInteger:machine.printer.mode forKey:@"PrinterMode"];
}

/* ---- cards ------------------------------------------------------------------------------------ */

- (void)cardEjected:(const struct hp41_card *)card wrote:(BOOL)wrote
{
    char json[8192];
    lastCard = *card;
    haveLastCard = YES;
    if (wrote && cardFile) {
        hp41_card_to_json(card, json, sizeof json);
        [[NSData dataWithBytes:json length:strlen(json)] writeToFile:cardFile atomically:YES];
    }
}

- (void)insertCardFromFile:(int)track
{
    NSOpenPanel *op = [NSOpenPanel openPanel];
    NSData *d;
    struct hp41_card card;
    char err[128], *json;
    if (!machine.reader.present) { NSRunAlertPanel(@"Card Reader", @"Fit the card reader in Preferences first.", @"OK", nil, nil); return; }
    if ([op runModalForTypes:[NSArray arrayWithObjects:@"hp41card", @"json", nil]] != NSOKButton) return;
    d = [NSData dataWithContentsOfFile:[op filename]];
    json = (char *)malloc([d length] + 1);
    memcpy(json, [d bytes], [d length]);
    json[[d length]] = 0;
    if (hp41_card_from_json(json, &card, err, sizeof err)) {
        NSRunAlertPanel(@"Card", [NSString stringWithCString:err], @"OK", nil, nil);
        free(json);
        return;
    }
    free(json);
    [cardFile release];
    cardFile = [[op filename] retain];
    hp41_reader_insert(&machine, &card, track);
}

- (void)insertCard:sender { [self insertCardFromFile:0]; }
- (void)insertCardTrack2:sender { [self insertCardFromFile:1]; }

- (void)insertBlankCard:sender
{
    struct hp41_card card;
    if (!machine.reader.present) { NSRunAlertPanel(@"Card Reader", @"Fit the card reader in Preferences first.", @"OK", nil, nil); return; }
    hp41_card_blank(&card);
    [cardFile release];
    cardFile = nil;
    hp41_reader_insert(&machine, &card, 0);
}

- (void)saveCard:sender
{
    NSSavePanel *sp = [NSSavePanel savePanel];
    char json[8192];
    if (!haveLastCard) { NSRunAlertPanel(@"Card", @"No card has been through the reader yet.", @"OK", nil, nil); return; }
    [sp setRequiredFileType:@"hp41card"];
    if ([sp runModal] != NSOKButton) return;
    hp41_card_to_json(&lastCard, json, sizeof json);
    [[NSData dataWithBytes:json length:strlen(json)] writeToFile:[sp filename] atomically:YES];
    [cardFile release];
    cardFile = [[sp filename] retain];
}

/* ---- the beeper (HP's TONE toggles flag-out bit 0; beeper41.ts) -------------------------------- */

- (void)toneEdge:(int)fo
{
    int level = fo & 1;
    if (nedges && edgeLevel[nedges - 1] == level) return;
    if (nedges < 4096) { edgeAt[nedges] = machine.cpu.cycles; edgeLevel[nedges] = (unsigned char)level; nedges++; }
    quietTicks = 0;
}

- (void)playTone
{
    static Sound *sound = nil;
    double rate = 22050, first = edgeAt[0], last = edgeAt[nedges - 1];
    long n = (long)((last - first) / INSTR_PER_SECOND * rate) + 1, i, k = 0;
    unsigned char *buf;
    NSString *path;
    FILE *f;
    unsigned long hdr[6];
    if (nedges < 2) { nedges = 0; return; }
    if (n > rate * 5) n = (long)(rate * 5);
    buf = (unsigned char *)malloc(24 + 2 * n);
    hdr[0] = 0x2e736e64; hdr[1] = 24; hdr[2] = 2 * n; hdr[3] = 3; hdr[4] = 22050; hdr[5] = 1;
    for (i = 0; i < 6; i++) { buf[4 * i] = (unsigned char)(hdr[i] >> 24); buf[4 * i + 1] = (unsigned char)(hdr[i] >> 16); buf[4 * i + 2] = (unsigned char)(hdr[i] >> 8); buf[4 * i + 3] = (unsigned char)hdr[i]; }
    for (i = 0; i < n; i++) {
        double c = first + i / rate * INSTR_PER_SECOND;
        int v;
        while (k + 1 < nedges && edgeAt[k + 1] <= c) k++;
        /* a gap longer than a 60 Hz half period is silence */
        v = (k + 1 < nedges && edgeAt[k + 1] - edgeAt[k] < INSTR_PER_SECOND / 120) ? (edgeLevel[k] ? 6000 : -6000) : 0;
        buf[24 + 2 * i] = (unsigned char)((v >> 8) & 0xff);
        buf[25 + 2 * i] = (unsigned char)(v & 0xff);
    }
    nedges = 0;
    path = [NSString stringWithFormat:@"/tmp/HP41CV-%d.snd", getpid()];
    f = fopen([path cString], "wb");
    if (f) { fwrite(buf, 1, 24 + 2 * n, f); fclose(f); }
    free(buf);
    [sound stop];
    [sound release];
    sound = [[Sound alloc] initFromSoundfile:path];
    [sound play];
}

/* ---- menus, windows, preferences ------------------------------------------------------------- */

- (void)toggleFast:sender
{
    fast = !fast;
    [sender setState:fast];
}

- (void)resetMemory:sender
{
    if (NSRunAlertPanel(@"Reset Memory", @"Clear continuous memory (as taking the batteries out)?", @"Clear", @"Cancel", nil) != NSAlertDefaultReturn) return;
    hp41_cold_start(&machine);
    [face setNeedsDisplay:YES];
}

- (void)info:sender
{
    NSRunAlertPanel(@"HP-41CV",
        @"An HP-41CV for OPENSTEP: our own Nut processor model in portable C, the same as the browser HP-41 of the calculator-sim project (MIT). HP's ROM pages and module files are loaded at run time from ~/Library/HP41CV/ROMs or /LocalLibrary/HP41CV/ROMs.",
        @"OK", nil, nil);
}

- (void)moduleChanged:sender
{
    int k;
    for (k = 0; k < 5; k++) [[NSUserDefaults standardUserDefaults] setBool:[checks[k] state] forKey:MOD_KEYS[k]];
    [[NSUserDefaults standardUserDefaults] synchronize];
    [self fitModules];
    [face setNeedsDisplay:YES];
}

- (void)preferences:sender
{
    int k;
    if (!prefsPanel) {
        NSTextField *t;
        prefsPanel = [[NSPanel alloc] initWithContentRect:NSMakeRect(420, 420, 260, 210) styleMask:NSTitledWindowMask | NSClosableWindowMask backing:NSBackingStoreBuffered defer:NO];
        [prefsPanel setTitle:@"HP-41CV Preferences"];
        t = [[NSTextField alloc] initWithFrame:NSMakeRect(16, 176, 230, 20)];
        [t setStringValue:@"Modules (as in the browser's RSL):"];
        [t setEditable:NO]; [t setBezeled:NO]; [t setDrawsBackground:NO];
        [[prefsPanel contentView] addSubview:t];
        for (k = 0; k < 5; k++) {
            checks[k] = [[NSButton alloc] initWithFrame:NSMakeRect(24, 148 - 26 * k, 220, 22)];
            [checks[k] setButtonType:NSSwitchButton];
            [checks[k] setBordered:NO];
            [checks[k] setImagePosition:NSImageLeft];
            [checks[k] setAlignment:NSLeftTextAlignment];
            [checks[k] setTitle:MOD_TITLES[k]];
            [checks[k] setTarget:self];
            [checks[k] setAction:@selector(moduleChanged:)];
            [[prefsPanel contentView] addSubview:checks[k]];
        }
    }
    for (k = 0; k < 5; k++) [checks[k] setState:[self module:k]];
    [prefsPanel makeKeyAndOrderFront:nil];
}

- (void)buildMenus
{
    NSMenu *main = [[NSMenu alloc] initWithTitle:@"HP-41CV"], *sub;
    id item;
    item = [main addItemWithTitle:@"Info" action:NULL keyEquivalent:@""];
    sub = [[NSMenu alloc] initWithTitle:@"Info"];
    [sub addItemWithTitle:@"Info Panel..." action:@selector(info:) keyEquivalent:@""];
    [sub addItemWithTitle:@"Preferences..." action:@selector(preferences:) keyEquivalent:@","];
    [main setSubmenu:sub forItem:item];
    item = [main addItemWithTitle:@"Edit" action:NULL keyEquivalent:@""];
    sub = [[NSMenu alloc] initWithTitle:@"Edit"];
    [sub addItemWithTitle:@"Copy X" action:@selector(copyX:) keyEquivalent:@"c"];
    [sub addItemWithTitle:@"Paste X" action:@selector(pasteX:) keyEquivalent:@"v"];
    [main setSubmenu:sub forItem:item];
    item = [main addItemWithTitle:@"Card" action:NULL keyEquivalent:@""];
    sub = [[NSMenu alloc] initWithTitle:@"Card"];
    [sub addItemWithTitle:@"Insert Card..." action:@selector(insertCard:) keyEquivalent:@"o"];
    [sub addItemWithTitle:@"Insert Card, Track 2..." action:@selector(insertCardTrack2:) keyEquivalent:@""];
    [sub addItemWithTitle:@"Insert Blank Card" action:@selector(insertBlankCard:) keyEquivalent:@"b"];
    [sub addItemWithTitle:@"Save Card As..." action:@selector(saveCard:) keyEquivalent:@"s"];
    [main setSubmenu:sub forItem:item];
    item = [main addItemWithTitle:@"Printer" action:NULL keyEquivalent:@""];
    sub = [[NSMenu alloc] initWithTitle:@"Printer"];
    [sub addItemWithTitle:@"Show Paper" action:@selector(showPaper:) keyEquivalent:@""];
    [sub addItemWithTitle:@"Print Paper..." action:@selector(printPaper:) keyEquivalent:@"p"];
    [sub addItemWithTitle:@"Tear Off Paper" action:@selector(clearPaper:) keyEquivalent:@""];
    [sub addItemWithTitle:@"PRINT Key" action:@selector(printKey:) keyEquivalent:@""];
    [sub addItemWithTitle:@"ADV Key" action:@selector(advKey:) keyEquivalent:@""];
    [main setSubmenu:sub forItem:item];
    item = [main addItemWithTitle:@"Calculator" action:NULL keyEquivalent:@""];
    sub = [[NSMenu alloc] initWithTitle:@"Calculator"];
    [sub addItemWithTitle:@"Fast" action:@selector(toggleFast:) keyEquivalent:@"f"];
    [sub addItemWithTitle:@"Reset Memory..." action:@selector(resetMemory:) keyEquivalent:@""];
    [main setSubmenu:sub forItem:item];
    item = [main addItemWithTitle:@"Windows" action:NULL keyEquivalent:@""];
    sub = [[NSMenu alloc] initWithTitle:@"Windows"];
    [sub addItemWithTitle:@"Arrange in Front" action:@selector(arrangeInFront:) keyEquivalent:@""];
    [sub addItemWithTitle:@"Miniaturize Window" action:@selector(performMiniaturize:) keyEquivalent:@"m"];
    [sub addItemWithTitle:@"Close Window" action:@selector(performClose:) keyEquivalent:@"w"];
    [main setSubmenu:sub forItem:item];
    [NSApp setWindowsMenu:sub];
    item = [main addItemWithTitle:@"Services" action:NULL keyEquivalent:@""];
    sub = [[NSMenu alloc] initWithTitle:@"Services"];
    [main setSubmenu:sub forItem:item];
    [NSApp setServicesMenu:sub];
    [main addItemWithTitle:@"Hide" action:@selector(hide:) keyEquivalent:@"h"];
    [main addItemWithTitle:@"Quit" action:@selector(terminate:) keyEquivalent:@"q"];
    [NSApp setMainMenu:main];
}

- (void)buildPaperWindow
{
    NSScrollView *sv;
    NSButton *b;
    NSView *cv;
    paperWindow = [[NSWindow alloc] initWithContentRect:NSMakeRect(640, 160, 300, 420) styleMask:NSTitledWindowMask | NSClosableWindowMask | NSMiniaturizableWindowMask | NSResizableWindowMask backing:NSBackingStoreBuffered defer:YES];
    [paperWindow setTitle:@"HP 82143A Printer"];
    cv = [paperWindow contentView];
    sv = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 40, 300, 380)];
    [sv setHasVerticalScroller:YES];
    [sv setBorderType:NSBezelBorder];
    [sv setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable];
    paper = [[HP41Paper alloc] initWithFrame:NSMakeRect(0, 0, [sv contentSize].width, 10)];
    [sv setDocumentView:paper];
    [cv addSubview:sv];
    b = [[NSButton alloc] initWithFrame:NSMakeRect(10, 8, 60, 24)];
    [b setTitle:@"PRINT"]; [b setTarget:self]; [b setAction:@selector(printKey:)];
    [cv addSubview:b];
    b = [[NSButton alloc] initWithFrame:NSMakeRect(76, 8, 50, 24)];
    [b setTitle:@"ADV"]; [b setTarget:self]; [b setAction:@selector(advKey:)];
    [cv addSubview:b];
    printerMode = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(140, 8, 80, 24) pullsDown:NO];
    [printerMode addItemWithTitle:@"MAN"];
    [printerMode addItemWithTitle:@"NORM"];
    [printerMode addItemWithTitle:@"TRACE"];
    [printerMode selectItemAtIndex:machine.printer.mode];
    [printerMode setTarget:self];
    [printerMode setAction:@selector(printerModeChanged:)];
    [cv addSubview:printerMode];
    b = [[NSButton alloc] initWithFrame:NSMakeRect(226, 8, 64, 24)];
    [b setTitle:@"Print..."]; [b setTarget:self]; [b setAction:@selector(printPaper:)];
    [cv addSubview:b];
}

- (void)applicationDidFinishLaunching:(NSNotification *)n
{
    NSSize sz = [HP41Face faceSize];
    hp41_init(&machine);
    machine.printer.on_line = line_cb;
    machine.printer.ctx = self;
    machine.reader.on_eject = eject_cb;
    machine.reader.ctx = self;
    machine.on_tone = tone_cb;
    machine.tone_ctx = self;
    romDir = [[self findRomDir] retain];
    [self buildMenus];
    window = [[NSWindow alloc] initWithContentRect:NSMakeRect(160, 140, sz.width, sz.height) styleMask:NSTitledWindowMask | NSClosableWindowMask | NSMiniaturizableWindowMask backing:NSBackingStoreBuffered defer:NO];
    [window setTitle:@"HP-41CV"];
    face = [[HP41Face alloc] initWithFrame:NSMakeRect(0, 0, sz.width, sz.height) controller:self];
    [window setContentView:face];
    [window makeFirstResponder:face];
    [NSApp registerServicesMenuSendTypes:[NSArray arrayWithObject:NSStringPboardType] returnTypes:[NSArray arrayWithObject:NSStringPboardType]];
    machine.printer.mode = [[NSUserDefaults standardUserDefaults] integerForKey:@"PrinterMode"];
    [self buildPaperWindow];
    /* HP's system pages: page0-2.rom, or hp41.org's NUT-CV.MOD (the same words) */
    if (!romDir || !(([self loadRom:@"page0.rom" page:0] && [self loadRom:@"page1.rom" page:1] && [self loadRom:@"page2.rom" page:2]) || [self loadMod:@"NUT-CV.MOD" port:0])) {
        NSRunAlertPanel(@"HP-41CV", @"HP's system ROM (NUT-CV.MOD, or page0.rom to page2.rom) was not found in ~/Library/HP41CV/ROMs or /LocalLibrary/HP41CV/ROMs.", @"OK", nil, nil);
    }
    [self fitModules];
    [self restoreMemory];
    [window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
    lastTick = now_s();
    lastSave = lastTick;
    timer = [[NSTimer scheduledTimerWithTimeInterval:0.02 target:self selector:@selector(tick:) userInfo:nil repeats:YES] retain];
}

- (void)applicationWillTerminate:(NSNotification *)n
{
    [self saveMemory];
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)a { return NO; }

@end
