// everything.exe: runs lua/everything/start.lua, as bin/everything does elsewhere. luajit.exe would open a console window if it isn't started from one.
#include <windows.h>
#include <shlobj.h>
#include <stdio.h>
#include <stdlib.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

// Bytes; what's older is dropped when it's more.
#define MOST_LOG (1 << 20)

// What goes wrong is written into a file where there's no console to read it: %LOCALAPPDATA%\everything\log.txt
static void have_somewhere_to_write(void)
{
	wchar_t path[MAX_PATH + 40];
	DWORD kind = GetFileType(GetStdHandle(STD_ERROR_HANDLE));
	if (kind != FILE_TYPE_UNKNOWN || SHGetFolderPathW(NULL, CSIDL_LOCAL_APPDATA, NULL, 0, path) != S_OK)
		return;
	wcscat(path, L"\\everything");
	CreateDirectoryW(path, NULL);
	wcscat(path, L"\\log.txt");
	WIN32_FILE_ATTRIBUTE_DATA about;
	int is_much = GetFileAttributesExW(path, GetFileExInfoStandard, &about) && about.nFileSizeLow > MOST_LOG;
	if (_wfreopen(path, is_much ? L"w" : L"a", stderr))
		setvbuf(stderr, NULL, _IONBF, 0);
}

static int with_trace(lua_State *L)
{
	luaL_traceback(L, L, lua_tostring(L, 1), 1);
	return 1;
}

static int start(int count, char **words)
{
	char script[MAX_PATH * 4];
	DWORD length = GetModuleFileNameA(NULL, script, sizeof script - 40);
	char *name = strrchr(script, '\\');
	lua_State *L = luaL_newstate();
	if (!length || length >= sizeof script - 40 || !name || !L)
		return 1;
	strcpy(name, "\\..\\lua\\everything\\start.lua");
	for (char *at = script; *at; at++)
		if (*at == '\\')
			*at = '/';
	luaL_openlibs(L);
	lua_createtable(L, count, 0);
	lua_pushstring(L, script);
	lua_rawseti(L, -2, 0);
	for (int i = 1; i < count; i++) {
		lua_pushstring(L, words[i]);
		lua_rawseti(L, -2, i);
	}
	lua_setglobal(L, "arg");
	lua_pushcfunction(L, with_trace);
	if (luaL_loadfile(L, script) || lua_pcall(L, 0, 0, -2)) {
		const char *why = lua_tostring(L, -1);
		fprintf(stderr, "%s\n", why ? why : "it ended with an error");
		MessageBoxA(NULL, why ? why : "It ended with an error.", "Everything", MB_OK | MB_ICONERROR);
		return 1;
	}
	lua_close(L);
	return 0;
}

int WINAPI WinMain(HINSTANCE self, HINSTANCE before, LPSTR line, int how)
{
	(void)self, (void)before, (void)line, (void)how;
	have_somewhere_to_write();
	// In UTF-8, as the manifest says.
	return start(__argc, __argv);
}
