/*
 * selftest.c -- karl.exe selftest: writes KARLTEST.TXT beside the program: the system it runs on, and whether it searches the tree it should.
 *
 * "karl.exe selftest -" is the window's call (window/selftest.c): its output already goes to that file. Compiled for a 486, as win32/report.c is.
 *
 * Our own code, MIT licence.
 */
#include <windows.h>
#include <string.h>
#include "report.h"
#include "selftest.h"
#include "version.h"

static void say(const char *s)
{
    DWORD n;
    WriteFile(GetStdHandle(STD_ERROR_HANDLE), s, (DWORD)strlen(s), &n, NULL);
}

/* Before anything of the program that such a processor may not know, main() included. */
static void __attribute__((constructor)) processor(void)
{
    if (!processor_fits()) {
        say("karl: this program needs a Pentium Pro or a later processor (the CMOV instructions).\r\n");
        ExitProcess(3);
    }
}

static LONG WINAPI stopped(EXCEPTION_POINTERS *e)
{
    report_result("STOPPED by error %08lx at %08lx", e->ExceptionRecord->ExceptionCode, (DWORD)(ULONG_PTR)e->ExceptionRecord->ExceptionAddress);
    ExitProcess(2);
    return EXCEPTION_EXECUTE_HANDLER;
}

int karl_selftest(int called, int (*bench)(int depth, u64 nodes), const u32 *signature)
{
    HANDLE out = GetStdHandle(STD_OUTPUT_HANDLE);
    int good;
    if (!called && !report_open(REPORT_KARL, out)) {
        say("karl: " REPORT_KARL " cannot be written beside the program.\r\n");
        return 4;
    }
    if (called)
        report_to(out);
    SetUnhandledExceptionFilter(stopped);
    report_line("%s, engine of " NAME " " EDITION " " VERSION ", self-test", ENGINE);
    report_system();
    report_functions();
    report_line("search of the test positions to depth %d:", SELFTEST_DEPTH);
    bench(SELFTEST_DEPTH, 0);
    report_step("signature");
    if (strcmp(ENGINE, SELFTEST_ENGINE)) {
        report_result("%08x, not compared", *signature);
        good = 1;
    } else {
        good = *signature == SELFTEST_SIGNATURE;
        report_result("%08x, %s", *signature, good ? "right" : "WRONG");
    }
    report_line(good ? "END, everything as it should be" : "END, with a fault");
    report_close();
    return good ? 0 : 1;
}
