/*
 * report.c -- the self-test's report (report.h).
 *
 * This file is compiled for a 486, unlike the rest: it has to run on a processor that is too old for the program, to say so.
 *
 * Our own code, MIT licence.
 */
#include <windows.h>
#include <cpuid.h>
#include <stdarg.h>
#include <stdio.h>
#include <string.h>
#include "report.h"

static HANDLE file = INVALID_HANDLE_VALUE, second;

int processor_fits(void)
{
    unsigned a, b, c, d;
    return __get_cpuid(1, &a, &b, &c, &d) && (d & bit_CMOV);
}

FARPROC function(const char *dll, const char *name)
{
    HMODULE m = GetModuleHandleA(dll);
    if (!m)
        m = LoadLibraryA(dll);
    return m ? GetProcAddress(m, name) : NULL;
}

int beside(char *path, const char *name)
{
    BOOL (WINAPI *lead)(BYTE);
    char *p, *end = path;
    *(FARPROC *)&lead = function("kernel32.dll", "IsDBCSLeadByte");
    if (!GetModuleFileNameA(NULL, path, MAX_PATH))
        return 0;
    for (p = path; *p; p++)             /* a backslash can be the second half of a Japanese character */
        if (lead && lead((BYTE)*p) && p[1])
            p++;
        else if (*p == '\\')
            end = p + 1;
    if (end - path + strlen(name) >= MAX_PATH)
        return 0;
    strcpy(end, name);
    return 1;
}

int report_open(const char *name, HANDLE copy)
{
    char path[MAX_PATH];
    second = copy;
    if (beside(path, name))
        file = CreateFileA(path, GENERIC_WRITE, FILE_SHARE_READ, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL | FILE_FLAG_WRITE_THROUGH, NULL);
    return file != INVALID_HANDLE_VALUE;
}

void report_to(HANDLE out)
{
    second = out;
}

static void put(const char *s)
{
    DWORD n;
    if (file != INVALID_HANDLE_VALUE) {
        WriteFile(file, s, (DWORD)strlen(s), &n, NULL);
        FlushFileBuffers(file);
    }
    if (second)
        WriteFile(second, s, (DWORD)strlen(s), &n, NULL);       /* unbuffered: the program writes there too */
}

static void put_all(const char *what, va_list a, const char *end)
{
    char s[2048];
    vsprintf(s, what, a);
    strcat(s, end);
    put(s);
}

#define PUT(end) do { va_list a; va_start(a, what); put_all(what, a, end); va_end(a); } while (0)
void report_step(const char *what, ...) { PUT(" ... "); }
void report_result(const char *what, ...) { PUT("\r\n"); }
void report_line(const char *what, ...) { PUT("\r\n"); }

void report_close(void)
{
    if (file != INVALID_HANDLE_VALUE)
        CloseHandle(file);
    file = INVALID_HANDLE_VALUE;
}

/* Later Windows versions tell an older program what it wants to hear; the kernel's own library does not. */
static void windows(void)
{
    OSVERSIONINFOA v;
    OSVERSIONINFOW w;
    BOOL (WINAPI *get)(OSVERSIONINFOA *);
    LONG (WINAPI *true_one)(OSVERSIONINFOW *);
    const char *(CDECL *wine)(void);
    LONG (WINAPI *open)(HKEY, const char *, DWORD, REGSAM, HKEY *);
    LONG (WINAPI *query)(HKEY, const char *, DWORD *, DWORD *, BYTE *, DWORD *);
    LONG (WINAPI *shut)(HKEY);
    HKEY k;

    report_step("Windows, as it tells programs");
    memset(&v, 0, sizeof v);
    v.dwOSVersionInfoSize = sizeof v;
    *(FARPROC *)&get = function("kernel32.dll", "GetVersionExA");
    if (get && get(&v))
        report_result("%s %lu.%lu, build %lu, %s", v.dwPlatformId == VER_PLATFORM_WIN32_NT ? "NT line" : "95/98 line", v.dwMajorVersion, v.dwMinorVersion,
                      v.dwBuildNumber & (v.dwPlatformId == VER_PLATFORM_WIN32_NT ? 0xffffffff : 0xffff), *v.szCSDVersion ? v.szCSDVersion : "no service pack");
    else
        report_result("%08lx", GetVersion());
    *(FARPROC *)&true_one = function("ntdll.dll", "RtlGetVersion");
    memset(&w, 0, sizeof w);
    w.dwOSVersionInfoSize = sizeof w;
    if (true_one && true_one(&w) == 0)
        report_line("Windows, as its kernel says ... %lu.%lu, build %lu", w.dwMajorVersion, w.dwMinorVersion, w.dwBuildNumber);
    *(FARPROC *)&open = function("advapi32.dll", "RegOpenKeyExA");
    *(FARPROC *)&query = function("advapi32.dll", "RegQueryValueExA");
    *(FARPROC *)&shut = function("advapi32.dll", "RegCloseKey");
    if (open && query && shut && open(HKEY_LOCAL_MACHINE, "Software\\Microsoft\\Windows NT\\CurrentVersion", 0, KEY_READ, &k) == ERROR_SUCCESS) {
        char name[100];
        DWORD type, n = sizeof name - 1;
        memset(name, 0, sizeof name);
        if (query(k, "ProductName", NULL, &type, (BYTE *)name, &n) == ERROR_SUCCESS && type == REG_SZ)
            report_line("the system's name for itself ... %s", name);
        shut(k);
    }
    *(FARPROC *)&wine = function("ntdll.dll", "wine_get_version");
    if (wine)
        report_line("this is Wine ... %s", wine());
}

void report_system(void)
{
    unsigned a = 0, b = 0, c = 0, d = 0, top;
    char maker[13];

    windows();
    memset(maker, 0, sizeof maker);
    report_step("processor");
    if (__get_cpuid(0, &top, &b, &c, &d)) {
        memcpy(maker, &b, 4);
        memcpy(maker + 4, &d, 4);
        memcpy(maker + 8, &c, 4);
        __get_cpuid(1, &a, &b, &c, &d);
        report_result("%s, family %u, model %u, stepping %u; CMOV %s, MMX %s, SSE %s", maker, (a >> 8 & 15) + ((a >> 8 & 15) == 15 ? a >> 20 & 255 : 0),
                      (a >> 4 & 15) | (a >> 12 & 240), a & 15, d & bit_CMOV ? "yes" : "NO", d & bit_MMX ? "yes" : "no", d & bit_SSE ? "yes" : "no");
    } else
        report_result("before CPUID; CMOV NO");
    report_line("code page ... %u", GetACP());
}

/* The program's own table of imports, read from its image in memory. */
void report_functions(void)
{
    BYTE *base = (BYTE *)GetModuleHandleA(NULL);
    IMAGE_NT_HEADERS32 *h = (IMAGE_NT_HEADERS32 *)(base + ((IMAGE_DOS_HEADER *)base)->e_lfanew);
    IMAGE_IMPORT_DESCRIPTOR *i = (IMAGE_IMPORT_DESCRIPTOR *)(base + h->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT].VirtualAddress);
    for (; i->Name; i++) {
        const char *dll = (const char *)base + i->Name;
        DWORD *n = (DWORD *)(base + i->OriginalFirstThunk);
        char missing[1024];
        int all = 0, there = 0;
        *missing = 0;
        report_step("functions of %s", dll);
        for (; *n; n++) {
            const char *name = (const char *)base + *n + 2;     /* behind its number */
            if (*n & IMAGE_ORDINAL_FLAG32)
                continue;
            all++;
            if (function(dll, name))
                there++;
            else if (strlen(missing) + strlen(name) + 3 < sizeof missing)
                strcat(strcat(missing, " "), name);
        }
        report_result("%d of %d there%s%s", there, all, *missing ? "; missing:" : "", missing);
    }
}
