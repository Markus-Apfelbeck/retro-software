/*
 * HP41CV.app's entry. "HP41CV -selftest [vectors [romdir]]" runs the HP-41CV test vectors on the
 * core without opening a window (it needs no window server, so it also runs from a plain shell)
 * and exits with the number of failures; otherwise the application starts.
 */
#import <AppKit/AppKit.h>
#import "HP41Controller.h"
#include <stdio.h>
#include <string.h>
#include "core/selftest41.h"

static char *slurp(const char *path, long *size)
{
    FILE *f = fopen(path, "rb");
    char *b;
    long n;
    if (!f) return 0;
    fseek(f, 0, SEEK_END); n = ftell(f); fseek(f, 0, SEEK_SET);
    b = (char *)malloc(n + 1);
    if ((long)fread(b, 1, n, f) != n) { fclose(f); free(b); return 0; }
    fclose(f);
    b[n] = 0;
    if (size) *size = n;
    return b;
}

static int load(void *ctx, const char *name, unsigned short *words)
{
    char path[1024];
    long n;
    char *b;
    int rc;
    sprintf(path, "%s/%s", (const char *)ctx, name);
    if (!(b = slurp(path, &n))) return -1;
    rc = hp41_parse_rom((unsigned char *)b, n, words);
    free(b);
    return rc;
}

static int load_mod(void *ctx, const char *name, struct hp41 *m, int port, char *err, int errlen)
{
    char path[1024];
    long n;
    char *b;
    int rc;
    sprintf(path, "%s/%s", (const char *)ctx, name);
    if (!(b = slurp(path, &n))) { sprintf(err, "cannot read %s", name); return -1; }
    rc = hp41_load_mod(m, (unsigned char *)b, n, port, err, errlen);
    free(b);
    return rc;
}

static void out(void *ctx, const char *line) { fprintf((FILE *)ctx, "%s\n", line); fflush((FILE *)ctx); }

int main(int argc, const char *argv[])
{
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    if (argc > 1 && !strcmp(argv[1], "-selftest")) {
        NSString *res = [[NSBundle mainBundle] resourcePath];
        const char *vec = argc > 2 ? argv[2] : [[res stringByAppendingPathComponent:@"vectors41.txt"] cString];
        const char *roms = argc > 3 ? argv[3] : "/LocalLibrary/HP41CV/ROMs";
        char *v = slurp(vec, 0);
        int fails;
        if (!v) { fprintf(stderr, "HP41CV: cannot read %s\n", vec); return 2; }
        fails = hp41_selftest(v, load, load_mod, (void *)roms, out, stdout);
        [pool release];
        return fails ? 1 : 0;
    }
    [NSApplication sharedApplication];
    [NSApp setDelegate:[[HP41Controller alloc] init]];
    [NSApp run];
    [pool release];
    return 0;
}
