// What the files here share. win.h, in data/c/win, is what Lua sees.
#define WIN32_LEAN_AND_MEAN
#define UNICODE
#define _WIN32_WINNT 0x0A00
#define COBJMACROS
#include <winsock2.h>
#include <ws2tcpip.h>
#include <mswsock.h>
#include <windows.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include <wchar.h>
#include "win.h"

#define GIVEN __declspec(dllexport)

// A text in UTF-16, to be freed; NULL if it isn't UTF-8 or there's no memory.
wchar_t *own_wide(const char *text, int length);
// A path as Windows takes it, to be freed; NULL, and GetLastError, if it can't be one. "/" gives L"".
wchar_t *own_path(const char *path);
// Such a path as ours, in UTF-8, or a text. To be freed.
char *own_text(const wchar_t *text, int length);
char *own_path_back(const wchar_t *path);
// Copies as much of a text as fits and frees it. Returns its length, or a failure if it's NULL.
int own_give(char *text, unsigned char *room, size_t size);
int own_failure(void);
// NULL, with this for GetLastError
void *own_nothing(DWORD code);
// What is behind a file, or INVALID_HANDLE_VALUE
HANDLE own_handle_of(win_file *file);

// Something that Windows does meanwhile, and says in the port when it's done. What it uses has to stay until then: so whoever has one that is pending when it
// isn't wanted any more gives it up, and it's freed once it's said to be done.
typedef struct own_doing {
	OVERLAPPED overlapped;
	bool is_pending, is_given_up;
	DWORD count, code;
	void (*free)(struct own_doing *);
} own_doing;
extern HANDLE own_port;
HANDLE own_get_port(void);
void own_give_up(HANDLE handle, own_doing *doing);
// Says in the port that something happened, from any thread. doing: that this is done, or NULL
void own_wake(own_doing *doing);
