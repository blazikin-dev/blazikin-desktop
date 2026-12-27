#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdlib.h>
#include <string.h>

// Blazium does not allow Window.hide() on the root viewport.
int main(int argc, char **argv) {
    if (argc != 4) return 1;
    HWND hwnd = (HWND)(UINT_PTR)strtoull(argv[1], NULL, 10);
    DWORD owner = 0;
    GetWindowThreadProcessId(hwnd, &owner);
    if (!owner || owner != strtoul(argv[2], NULL, 10)) return 2;
    if (!strcmp(argv[3], "hide")) ShowWindowAsync(hwnd, SW_HIDE);
    else if (!strcmp(argv[3], "show")) ShowWindowAsync(hwnd, SW_SHOWNOACTIVATE);
    else return 3;
    return 0;
}
