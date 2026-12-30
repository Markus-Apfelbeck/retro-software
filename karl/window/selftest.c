/*
 * selftest.c -- the window's self-test (selftest.h). Compiled for a 486, as win32/report.c is: it has to be able to say that a processor is too old.
 *
 * Our own code, MIT licence.
 */
#include <windows.h>
#include <string.h>
#include "window.h"
#include "wide.h"
#include "game.h"
#include "report.h"
#include "selftest.h"
#include "version.h"

#define ROUNDS 3
#define PATIENCE 60000                  /* milliseconds for one answer of Karl's, at the level of 2 seconds */

static int on, faults, step, round_;
static DWORD since;

/* Before anything of the program that such a processor may not know, WinMain() included. */
static void __attribute__((constructor)) processor(void)
{
    if (!processor_fits()) {
        MessageBoxA(NULL, "This program needs a Pentium Pro or a later processor (the CMOV instructions).", NAME, MB_OK | MB_ICONSTOP);
        ExitProcess(3);
    }
}

int selftest_asked(const char *line)
{
    return strstr(line, "/selftest") != NULL;
}

int selftest_on(void) { return on; }
int selftest_code(void) { return faults != 0; }

static void result(int good, const char *yes, const char *no)
{
    report_result("%s", good ? yes : no);
    faults += !good;
}

/* What an error of the processor's leaves behind: the unfinished line and this one. */
static LONG WINAPI stopped(EXCEPTION_POINTERS *e)
{
    report_result("STOPPED by error %08lx at %08lx", e->ExceptionRecord->ExceptionCode, (DWORD)(ULONG_PTR)e->ExceptionRecord->ExceptionAddress);
    ExitProcess(2);
    return EXCEPTION_EXECUTE_HANDLER;
}

/* karl.exe tests itself and writes into the same report. */
static void karl(void)
{
    char path[MAX_PATH], line[] = "karl.exe selftest -", name[MAX_PATH];
    SECURITY_ATTRIBUTES inherit;
    STARTUPINFOA s;
    PROCESS_INFORMATION it;
    HANDLE out;
    DWORD code = 1;

    report_step("karl.exe started, for its own test");
    if (!beside(path, "karl.exe") || !beside(name, REPORT_KARL)) {
        result(0, "", "NO, its folder is not to be found");
        return;
    }
    inherit.nLength = sizeof inherit;
    inherit.lpSecurityDescriptor = NULL;
    inherit.bInheritHandle = TRUE;
    out = CreateFileA(name, GENERIC_WRITE, FILE_SHARE_READ, &inherit, CREATE_ALWAYS, FILE_FLAG_WRITE_THROUGH, NULL);
    ZeroMemory(&s, sizeof s);
    s.cb = sizeof s;
    s.dwFlags = STARTF_USESTDHANDLES | STARTF_USESHOWWINDOW;
    s.wShowWindow = SW_HIDE;
    s.hStdInput = s.hStdOutput = s.hStdError = out;
    if (!CreateProcessA(path, line, NULL, NULL, TRUE, CREATE_NO_WINDOW, NULL, NULL, &s, &it)) {
        report_result("NO, error %lu", GetLastError());
        faults++;
    } else {
        if (WaitForSingleObject(it.hProcess, 5 * PATIENCE) != WAIT_OBJECT_0)
            TerminateProcess(it.hProcess, 1);
        else
            GetExitCodeProcess(it.hProcess, &code);
        CloseHandle(it.hThread);
        CloseHandle(it.hProcess);
        result(code == 0, "yes, all right; see " REPORT_KARL, "started, but NOT ALL RIGHT; see " REPORT_KARL);
    }
    if (out != INVALID_HANDLE_VALUE)
        CloseHandle(out);
}

void selftest_start(void)
{
    on = 1;
    if (!report_open(REPORT_WINDOW, NULL)) {
        MessageBoxA(NULL, "The report cannot be written beside the program. Copy the program to a folder you may write to.", NAME, MB_OK | MB_ICONSTOP);
        ExitProcess(4);
    }
    SetUnhandledExceptionFilter(stopped);
    report_line(NAME " " EDITION " " VERSION ", engine " ENGINE ", self-test of the window");
    report_system();
    report_line("texts go through ... %s functions of Windows", wide_is_narrow() ? "the narrow" : "the wide");
    report_functions();
    karl();
    report_step("window made");
}

void selftest_window(HWND w)
{
    result(w != NULL, "yes", "NO");
}

/* A move for White that is always legal by the third round: these six cannot all be taken away in two answers. */
static u32 some_move(void)
{
    static const char *const moves[] = { "e2e4", "g1f3", "b1c3", "d2d3", "a2a3", "h2h3" };
    u32 m = 0;
    int i;
    for (i = 0; i < 6 && !m; i++)
        m = game_read(moves[i]);
    return m;
}

static void file(HWND w, const char *game)
{
    WCHAR wide[MAX_PATH];
    char path[MAX_PATH], back[8192];
    int n = (int)strlen(game);
    (void)w;
    report_step("game written to a file and read again");
    if (!beside(path, "SELFTEST.PGN") || !MultiByteToWideChar(CP_ACP, 0, path, -1, wide, MAX_PATH)) {
        result(0, "", "NO, no path");
        return;
    }
    result(file_write(wide, game, n) && file_read(wide, back, sizeof back) && !strcmp(game, back), "yes, the same", "NO");
    DeleteFileA(path);
}

static void sound(void)
{
    UINT (WINAPI *cards)(void);
    report_step("sound");
    *(FARPROC *)&cards = function("winmm.dll", "waveOutGetNumDevs");
    report_result("the system's beep %s, sound outputs: %d", MessageBeep(MB_OK) ? "asked for" : "REFUSED", cards ? (int)cards() : -1);
}

int selftest_tick(HWND w, void (*play)(u32 move), const char *(*game)(void))
{
    HDC dc;
    RECT r;
    int (WINAPI *caps)(HDC, int);
    if (step == 0) {
        report_step("window on the screen");
        GetClientRect(w, &r);
        dc = GetDC(w);
        *(FARPROC *)&caps = function("gdi32.dll", "GetDeviceCaps");
        report_result("%s, %ld by %ld dots, %d bits a dot", IsWindowVisible(w) ? "yes" : "NO", r.right, r.bottom, caps ? caps(dc, BITSPIXEL) * caps(dc, PLANES) : 0);
        faults += !IsWindowVisible(w);
        ReleaseDC(w, dc);
        step = 1;
    } else if (step == 1) {             /* the player's move */
        report_step("move %d", round_ + 1);
        step = 2;
        since = GetTickCount();
        play(some_move());
    } else if (step == 2) {             /* and Karl's */
        if (game_count() == 2 * round_ + 2) {
            report_result("%s, Karl answers %s", game_text(2 * round_), game_text(2 * round_ + 1));
            step = ++round_ < ROUNDS ? 1 : 3;
        } else if (GetTickCount() - since > PATIENCE) {
            report_result("NO ANSWER within a minute");
            faults++;
            step = 3;
        }
    } else if (step == 3) {
        sound();
        file(w, game());
        report_line(faults ? "END, with %d faults" : "END, everything as it should be", faults);
        report_close();
        step = 4;
        return 0;
    }
    return step < 4;
}
