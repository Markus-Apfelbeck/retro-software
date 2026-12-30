/*
 * mgainst         puts mgadraw.sys and mgagl.dll from its own directory to work
 * mgainst off     gives OpenGL programs the system's own renderer again
 * mgainst remove  the same, and takes both files and their settings out of the system
 *
 * Copyright (C) 2026 the CalcSim authors
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * ReactOS's opengl32 loads the client driver named in the user's Software\ReactOS\OpenGL, whatever the display driver is.
 * An empty name stands for the system's own renderer. The setting belongs to the user, the files to the system; the kernel driver
 * starts with the system.
 */
#include <windows.h>
#include <stdio.h>
#include <string.h>

#define NAME "mgagl"
#define DRIVERS "SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion\\OpenGLDrivers"

static int failed(const char *what)
{
    printf("%s: error %lu\n", what, GetLastError());
    return 1;
}

static LONG set(HKEY root, const char *key, const char *name, DWORD type, const void *data, DWORD bytes)
{
    HKEY k;
    LONG e = RegCreateKeyExA(root, key, 0, NULL, 0, KEY_WRITE, NULL, &k, NULL);

    if (e)
        return e;
    e = RegSetValueExA(k, name, 0, type, data, bytes);
    RegCloseKey(k);
    return e;
}

/* The file `name` beside this program. A copy from a CD would keep the mark "read only" and could not be replaced or deleted. */
static BOOL copy(const char *name, const char *to)
{
    char from[MAX_PATH + 32], *end;

    GetModuleFileNameA(NULL, from, MAX_PATH);
    end = strrchr(from, '\\');
    strcpy(end ? end + 1 : from, name);
    SetFileAttributesA(to, FILE_ATTRIBUTE_NORMAL);
    return CopyFileA(from, to, FALSE) && SetFileAttributesA(to, FILE_ATTRIBUTE_NORMAL);
}

/* A file in use goes at the next start. */
static void take_away(const char *file)
{
    SetFileAttributesA(file, FILE_ATTRIBUTE_NORMAL);
    if (DeleteFileA(file) || GetLastError() == ERROR_FILE_NOT_FOUND)
        printf("%s: gone\n", file);
    else if (MoveFileExA(file, NULL, MOVEFILE_DELAY_UNTIL_REBOOT))
        printf("%s: goes at the next start\n", file);
    else
        printf("%s: still there, error %lu\n", file, GetLastError());
}

static int install(const char *kernel, const char *client)
{
    DWORD version = 1, flags = 0;
    SC_HANDLE manager, service;
    LONG e;

    manager = OpenSCManagerA(NULL, NULL, SC_MANAGER_ALL_ACCESS);
    if (!copy("mgadraw.sys", kernel))
        return failed("mgadraw.sys");
    service = CreateServiceA(manager, "mgadraw", "Matrox Millennium drawing engine", SERVICE_ALL_ACCESS, SERVICE_KERNEL_DRIVER,
                             SERVICE_AUTO_START, SERVICE_ERROR_NORMAL, "System32\\drivers\\mgadraw.sys", NULL, NULL, NULL, NULL,
                             NULL);
    if (!service)
        service = OpenServiceA(manager, "mgadraw", SERVICE_ALL_ACCESS);
    if (!service || (!StartServiceA(service, 0, NULL) && GetLastError() != ERROR_SERVICE_ALREADY_RUNNING)) {
        printf("The kernel driver did not start, error %lu. It needs a Matrox Millennium (MGA-2064W) with 8 MB.\n", GetLastError());
        if (service)
            DeleteService(service);
        take_away(kernel);
        return 1;
    }
    if (!copy("mgagl.dll", client))
        return failed("mgagl.dll");
    e = set(HKEY_LOCAL_MACHINE, DRIVERS "\\" NAME, "Dll", REG_SZ, "mgagl.dll", sizeof "mgagl.dll");
    if (!e) e = set(HKEY_LOCAL_MACHINE, DRIVERS "\\" NAME, "Version", REG_DWORD, &version, sizeof version);
    if (!e) e = set(HKEY_LOCAL_MACHINE, DRIVERS "\\" NAME, "DriverVersion", REG_DWORD, &version, sizeof version);
    if (!e) e = set(HKEY_LOCAL_MACHINE, DRIVERS "\\" NAME, "Flags", REG_DWORD, &flags, sizeof flags);
    if (e)
        printf("the registry: error %ld\n", e);
    return e != 0;
}

static void uninstall(const char *kernel, const char *client)
{
    SC_HANDLE manager = OpenSCManagerA(NULL, NULL, SC_MANAGER_ALL_ACCESS);
    SC_HANDLE service = OpenServiceA(manager, "mgadraw", SERVICE_ALL_ACCESS);
    SERVICE_STATUS status;

    if (service) {
        ControlService(service, SERVICE_CONTROL_STOP, &status);
        printf(DeleteService(service) ? "the kernel driver: signed off\n" : "the kernel driver: error %lu\n", GetLastError());
    }
    take_away(kernel);
    take_away(client);
    RegDeleteKeyA(HKEY_LOCAL_MACHINE, DRIVERS "\\" NAME);
}

int main(int count, char **words)
{
    char system[MAX_PATH], kernel[MAX_PATH + 32], client[MAX_PATH + 32];
    BOOL on = count < 2;
    LONG e;

    if (count > 2 || (count == 2 && strcmp(words[1], "off") && strcmp(words[1], "remove"))) {
        printf("mgainst, mgainst off or mgainst remove\n");
        return 2;
    }
    GetSystemDirectoryA(system, sizeof system);
    sprintf(kernel, "%s\\drivers\\mgadraw.sys", system);
    sprintf(client, "%s\\mgagl.dll", system);
    if (on && install(kernel, client))
        return 1;
    e = set(HKEY_CURRENT_USER, "Software\\ReactOS\\OpenGL", "", REG_SZ, on ? NAME : "", on ? sizeof NAME : 1);
    if (!on && !strcmp(words[1], "remove"))
        uninstall(kernel, client);
    printf(e ? "the registry: error %ld\n" : on ? "OpenGL draws by the card\n" : "OpenGL draws by the system\n", e);
    return e != 0;
}
