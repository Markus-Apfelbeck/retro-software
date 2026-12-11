/*
 * hp41test: the HP-41CV test vectors on the native core, from a shell (the host's or
 * OPENSTEP's). hp41test <vectors41.txt> <rom dir>   (page0-2.rom, page6.rom, the MOD files)
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "selftest41.h"

static char *slurp(const char *path, long *size)
{
    FILE *f = fopen(path, "rb");
    char *b;
    long n;
    if (!f) return 0;
    fseek(f, 0, SEEK_END); n = ftell(f); fseek(f, 0, SEEK_SET);
    b = (char *)malloc(n + 1);
    if (fread(b, 1, n, f) != (size_t)n) { fclose(f); free(b); return 0; }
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
    b = slurp(path, &n);
    if (!b) return -1;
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
    b = slurp(path, &n);
    if (!b) { sprintf(err, "cannot read %s", name); return -1; }
    rc = hp41_load_mod(m, (unsigned char *)b, n, port, err, errlen);
    free(b);
    return rc;
}

static void out(void *ctx, const char *line) { (void)ctx; printf("%s\n", line); fflush(stdout); }

int main(int argc, char **argv)
{
    char *v;
    if (argc < 3) { fprintf(stderr, "usage: hp41test vectors41.txt romdir\n"); return 2; }
    v = slurp(argv[1], 0);
    if (!v) { fprintf(stderr, "hp41test: cannot read %s\n", argv[1]); return 2; }
    return hp41_selftest(v, load, load_mod, argv[2], out, 0) ? 1 : 0;
}
