/*
 * engine.c -- Karl as a process of its own at the other end of two pipes (window.h).
 *
 * Our own code, MIT licence.
 */
#include <windows.h>
#include <string.h>
#include "window.h"

#define LINE 2048

static HANDLE process, to, from;
static HWND window;

/* Reads what Karl writes and hands it on line by line. It ends when Karl does. */
static DWORD WINAPI reader(LPVOID unused)
{
    char buffer[1024], line[LINE];
    DWORD got, i;
    int n = 0;

    (void)unused;
    while (ReadFile(from, buffer, sizeof buffer, &got, NULL) && got)
        for (i = 0; i < got; i++) {
            if (buffer[i] != '\n' && buffer[i] != '\r') {
                if (n < LINE - 1)
                    line[n++] = buffer[i];
            } else if (n) {
                char *copy = HeapAlloc(GetProcessHeap(), 0, (DWORD)n + 1);
                if (copy) {
                    CopyMemory(copy, line, (DWORD)n);
                    copy[n] = 0;
                    if (!PostMessage(window, WM_ENGINE, 0, (LPARAM)copy))
                        HeapFree(GetProcessHeap(), 0, copy);
                }
                n = 0;
            }
        }
    CloseHandle(from);
    PostMessage(window, WM_ENGINE, 0, 0);
    return 0;
}

/* A pipe of which Karl inherits one end only: with a copy of the other it would never see the end of its input. */
static int pipe_for(HANDLE *his, HANDLE *ours, int he_reads)
{
    SECURITY_ATTRIBUTES inherit;
    HANDLE r, w, *hers = he_reads ? &r : &w, *mine = he_reads ? &w : &r;

    inherit.nLength = sizeof inherit;
    inherit.lpSecurityDescriptor = NULL;
    inherit.bInheritHandle = TRUE;
    if (!CreatePipe(&r, &w, &inherit, 16384))
        return 0;
    *his = *hers;
    if (!DuplicateHandle(GetCurrentProcess(), *mine, GetCurrentProcess(), ours, 0, FALSE, DUPLICATE_SAME_ACCESS | DUPLICATE_CLOSE_SOURCE)) {
        CloseHandle(*hers);
        return 0;
    }
    return 1;
}

int engine_start(HWND w)
{
    char path[MAX_PATH + 16], *p, *name = path;
    STARTUPINFOA s;
    PROCESS_INFORMATION it;
    HANDLE his_in, his_out, thread;
    DWORD id;
    int good;

    if (process)
        return 1;
    window = w;
    if (!GetModuleFileNameA(NULL, path, MAX_PATH))
        return 0;
    for (p = path; *p; p = CharNextA(p))
        if (*p == '\\')
            name = p + 1;
    lstrcpyA(name, "karl.exe");
    if (!pipe_for(&his_in, &to, 1))
        return 0;
    if (!pipe_for(&his_out, &from, 0)) {
        CloseHandle(his_in);
        CloseHandle(to);
        return 0;
    }
    ZeroMemory(&s, sizeof s);
    s.cb = sizeof s;
    s.dwFlags = STARTF_USESTDHANDLES;
    s.hStdInput = his_in;
    s.hStdOutput = s.hStdError = his_out;
    good = CreateProcessA(path, NULL, NULL, NULL, TRUE, CREATE_NO_WINDOW, NULL, NULL, &s, &it);
    CloseHandle(his_in);
    CloseHandle(his_out);
    if (!good) {
        CloseHandle(to);
        CloseHandle(from);
        return 0;
    }
    /* Karl thinks in one thread. Just below the others, it leaves the window and the rest of the desktop their time. */
    SetThreadPriority(it.hThread, THREAD_PRIORITY_BELOW_NORMAL);
    CloseHandle(it.hThread);
    process = it.hProcess;
    thread = CreateThread(NULL, 0, reader, NULL, 0, &id);
    if (thread)
        CloseHandle(thread);
    return 1;
}

void engine_say(const char *line)
{
    DWORD n;
    if (!process)
        return;
    WriteFile(to, line, (DWORD)lstrlenA(line), &n, NULL);
    WriteFile(to, "\n", 1, &n, NULL);
}

/* At once, also in the middle of a search: it looks at its input every few milliseconds, and "quit" costs it nothing. */
void engine_end(void)
{
    if (!process)
        return;
    engine_say("quit");
    CloseHandle(to);
    if (WaitForSingleObject(process, 300) != WAIT_OBJECT_0)
        TerminateProcess(process, 1);
    CloseHandle(process);
    process = NULL;
}
