/*
 * cscinst         gives the CS4232 the wave driver beside this program and completes the list of audio devices
 * cscinst list    only the second
 * cscinst remove  takes the driver out of the system
 *
 * Copyright (C) 2026 the CalcSim authors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#include <windows.h>
#include <newdev.h>
#include <setupapi.h>
#include <regstr.h>
#include <stdio.h>
#include <string.h>

#define CHIP "ISAPNP\\CSC4232_DEV0000"

/*
 * ReactOS 0.4.16 lists no audio device at all if one entry below DeviceClasses has no DeviceInstance. Set-up files leave such entries
 * when their driver never starts, as happens to this board's MIDI port. The missing name follows from the entry's own name.
 */
static void complete_list(void)
{
    static const char root[] = "SYSTEM\\CurrentControlSet\\Control\\DeviceClasses", start[] = "##?#ISAPNP#CSC4232_";
    char class_name[80], entry[300], device[300], *c;
    HKEY classes, one, key;
    DWORD i, j, n, completed = 0;

    if (RegOpenKeyExA(HKEY_LOCAL_MACHINE, root, 0, KEY_READ, &classes))
        return;
    for (i = 0; n = sizeof class_name, !RegEnumKeyExA(classes, i, class_name, &n, NULL, NULL, NULL, NULL); i++) {
        if (RegOpenKeyExA(classes, class_name, 0, KEY_READ, &one))
            continue;
        for (j = 0; n = sizeof entry, !RegEnumKeyExA(one, j, entry, &n, NULL, NULL, NULL, NULL); j++) {
            if (_strnicmp(entry, start, sizeof start - 1) || RegOpenKeyExA(one, entry, 0, KEY_READ | KEY_WRITE, &key))
                continue;
            if (RegQueryValueExA(key, "DeviceInstance", NULL, NULL, NULL, &n) == ERROR_FILE_NOT_FOUND) {
                strcpy(device, entry + 4);
                if ((c = strrchr(device, '#')))
                    *c = 0;
                while ((c = strchr(device, '#')))
                    *c = '\\';
                if (!RegSetValueExA(key, "DeviceInstance", 0, REG_SZ, (BYTE *)device, strlen(device) + 1))
                    completed++;
            }
            RegCloseKey(key);
        }
        RegCloseKey(one);
    }
    RegCloseKey(classes);
    printf("list of audio devices: %lu entries completed\n", completed);
}

/* Whether ReactOS has given the chip this driver */
static BOOL has_driver(void)
{
    HDEVINFO all = SetupDiGetClassDevsA(NULL, "ISAPNP", NULL, DIGCF_ALLCLASSES | DIGCF_PRESENT);
    SP_DEVINFO_DATA device = {.cbSize = sizeof device};
    char id[400], service[80];
    BOOL found = FALSE;
    DWORD i, n;

    for (i = 0; all != INVALID_HANDLE_VALUE && !found && SetupDiEnumDeviceInfo(all, i, &device); i++) {
        memset(id, 0, sizeof id);
        memset(service, 0, sizeof service);
        found = SetupDiGetDeviceInstanceIdA(all, &device, id, sizeof id, &n) && !_strnicmp(id, CHIP "\\", sizeof CHIP) &&
                SetupDiGetDeviceRegistryPropertyA(all, &device, SPDRP_SERVICE, NULL, (BYTE *)service, sizeof service - 1, NULL) &&
                !_stricmp(service, "csc4232");
    }
    if (all != INVALID_HANDLE_VALUE)
        SetupDiDestroyDeviceInfoList(all);
    return found;
}

static int install(void)
{
    char inf[MAX_PATH + 32], *end;
    BOOL again = FALSE;

    GetModuleFileNameA(NULL, inf, MAX_PATH);
    end = strrchr(inf, '\\');
    strcpy(end ? end + 1 : inf, "csc4232.inf");
    /* On a system from which the driver had been removed before, the call fails although the chip has its driver at the next start */
    if (!UpdateDriverForPlugAndPlayDevicesA(NULL, CHIP, inf, INSTALLFLAG_FORCE, &again) && !has_driver()) {
        DWORD e = GetLastError();

        printf(e == ERROR_NO_SUCH_DEVINST ? "No CS4232 with plug and play in this PC.\n" : "The driver was not installed, error %08lx\n", e);
        return 1;
    }
    printf("the CS4232 has its driver\n");
    complete_list();
    printf("Please start the PC again.\n");
    return 0;
}

/* The copies of csc4232.inf that ReactOS made under names of its own */
static void take_away_inf(void)
{
    char folder[MAX_PATH], path[2 * MAX_PATH], text[200];
    WIN32_FIND_DATAA found;
    HANDLE search;
    FILE *f;

    GetWindowsDirectoryA(folder, sizeof folder);
    strcat(folder, "\\inf\\");
    sprintf(path, "%soem*.inf", folder);
    search = FindFirstFileA(path, &found);
    if (search == INVALID_HANDLE_VALUE)
        return;
    do {
        sprintf(path, "%s%s", folder, found.cFileName);
        f = fopen(path, "r");
        text[0] = 0;
        if (f) {
            if (!fgets(text, sizeof text, f))
                text[0] = 0;
            fclose(f);
        }
        if (!strncmp(text, "; csc4232:", 10) && SetFileAttributesA(path, FILE_ATTRIBUTE_NORMAL) && DeleteFileA(path)) {
            printf("%s: gone\n", path);
            strcpy(strrchr(path, '.'), ".pnf");
            SetFileAttributesA(path, FILE_ATTRIBUTE_NORMAL);
            DeleteFileA(path);
        }
    } while (FindNextFileA(search, &found));
    FindClose(search);
}

/*
 * ReactOS 0.4.16 has no SetupDiRemoveDevice yet. Instead the device forgets its driver and is marked as one whose driver was refused,
 * as after "Cancel" in the New Hardware Wizard, so that ReactOS does not ask for one at every start.
 */
static BOOL forget_driver(HDEVINFO all, SP_DEVINFO_DATA *device, const char *id)
{
    static const char *const values[] = {"Service", "Driver", "Class", "ClassGUID", "Mfg"};
    DWORD flags = CONFIGFLAG_FAILEDINSTALL, i;
    char path[500] = REGSTR_PATH_SYSTEMENUM "\\";
    HKEY key;
    LONG e;

    SetupDiDeleteDevRegKey(all, device, DICS_FLAG_GLOBAL, 0, DIREG_DRV);
    /* directly, since the configuration manager does not know a device that is not in the PC just now */
    if (RegOpenKeyExA(HKEY_LOCAL_MACHINE, strcat(path, id), 0, KEY_SET_VALUE, &key))
        return FALSE;
    for (i = 0; i < sizeof values / sizeof *values; i++)
        RegDeleteValueA(key, values[i]);
    e = RegSetValueExA(key, REGSTR_VAL_CONFIGFLAGS, 0, REG_DWORD, (BYTE *)&flags, sizeof flags);
    RegCloseKey(key);
    return e == ERROR_SUCCESS;
}

static int uninstall(void)
{
    HDEVINFO all = SetupDiGetClassDevsA(NULL, "ISAPNP", NULL, DIGCF_ALLCLASSES);
    SP_DEVINFO_DATA device = {.cbSize = sizeof device};
    SC_HANDLE service;
    char id[400], file[MAX_PATH + 32];
    DWORD i, n;

    for (i = 0; all != INVALID_HANDLE_VALUE && SetupDiEnumDeviceInfo(all, i, &device); i++) {
        memset(id, 0, sizeof id);
        if (SetupDiGetDeviceInstanceIdA(all, &device, id, sizeof id, &n) && !_strnicmp(id, CHIP "\\", sizeof CHIP))
            printf(SetupDiCallClassInstaller(DIF_REMOVE, all, &device) || forget_driver(all, &device, id) ? "%s: signed off\n" : "%s: still there\n", id);
    }
    service = OpenServiceA(OpenSCManagerA(NULL, NULL, SC_MANAGER_ALL_ACCESS), "csc4232", SERVICE_ALL_ACCESS);
    if (service)
        printf(DeleteService(service) ? "the driver: signed off\n" : "the driver: error %lu\n", GetLastError());
    GetSystemDirectoryA(file, MAX_PATH);
    strcat(file, "\\drivers\\csc4232.sys");
    SetFileAttributesA(file, FILE_ATTRIBUTE_NORMAL); /* a copy from a CD is marked "read only" */
    if (DeleteFileA(file) || GetLastError() == ERROR_FILE_NOT_FOUND)
        printf("%s: gone\n", file);
    else if (MoveFileExA(file, NULL, MOVEFILE_DELAY_UNTIL_REBOOT))
        printf("%s: goes at the next start\n", file);
    else
        printf("%s: still there, error %lu\n", file, GetLastError());
    take_away_inf();
    printf("Please start the PC again.\n");
    return 0;
}

int main(int n, char **words)
{
    if (n == 1)
        return install();
    if (n == 2 && !strcmp(words[1], "list")) {
        complete_list();
        return 0;
    }
    if (n == 2 && !strcmp(words[1], "remove"))
        return uninstall();
    printf("cscinst, cscinst list or cscinst remove\n");
    return 2;
}
