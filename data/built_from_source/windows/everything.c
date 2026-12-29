// everything.exe: runs lua/everything/start.lua, as bin/everything does elsewhere. luajit.exe would open a console window if it isn't started from one.
#include <windows.h>
#include <shlobj.h>
#include <dwmapi.h>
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

// Says that it starts, if there is no window after so long (ms). The first start after a virus scanner has something new takes half a minute.
#define QUIET 1500
#define LOOK 50

struct shown { HWND own; BOOL is_there; };

static BOOL CALLBACK look_for_ours(HWND window, LPARAM given)
{
	struct shown *shown = (struct shown *)given;
	DWORD process;
	GetWindowThreadProcessId(window, &process);
	if (window != shown->own && process == GetCurrentProcessId() && IsWindowVisible(window))
		shown->is_there = TRUE;
	return !shown->is_there;
}

static LRESULT CALLBACK hear(HWND window, UINT message, WPARAM first, LPARAM second)
{
	if (message != WM_PAINT)
		return DefWindowProcW(window, message, first, second);
	DWORD is_light = 1, size = sizeof is_light;
	RegGetValueW(HKEY_CURRENT_USER, L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize", L"AppsUseLightTheme", RRF_RT_REG_DWORD, NULL, &is_light, &size);
	PAINTSTRUCT paint;
	RECT room;
	HDC to = BeginPaint(window, &paint);
	HBRUSH ground = CreateSolidBrush(is_light ? RGB(255, 255, 255) : RGB(21, 23, 28));
	NONCLIENTMETRICSW about = { .cbSize = sizeof about };
	SystemParametersInfoForDpi(SPI_GETNONCLIENTMETRICS, sizeof about, &about, 0, GetDpiForWindow(window));
	HFONT letters = CreateFontIndirectW(&about.lfMessageFont);
	HGDIOBJ before = SelectObject(to, letters);
	GetClientRect(window, &room);
	FillRect(to, &room, ground);
	SetBkMode(to, TRANSPARENT);
	SetTextColor(to, is_light ? RGB(21, 23, 28) : RGB(230, 233, 239));
	DrawTextW(to, L"Starting Everything\u2026", -1, &room, DT_CENTER | DT_VCENTER | DT_SINGLELINE);
	SelectObject(to, before);
	DeleteObject(letters);
	DeleteObject(ground);
	EndPaint(window, &paint);
	return 0;
}

static DWORD WINAPI say_that_it_starts(void *given)
{
	(void)given;
	struct shown shown = { NULL, FALSE };
	for (int waited = 0;; waited += LOOK) {
		EnumWindows(look_for_ours, (LPARAM)&shown);
		if (shown.is_there)
			break;
		if (waited >= QUIET && !shown.own) {
			WNDCLASSW kind = { .lpfnWndProc = hear, .hInstance = GetModuleHandleW(NULL), .hCursor = LoadCursorW(NULL, (LPCWSTR)IDC_APPSTARTING), .lpszClassName = L"everything starts" };
			RegisterClassW(&kind);
			UINT scale = GetDpiForSystem();
			int w = MulDiv(260, scale, 96), h = MulDiv(64, scale, 96);
			shown.own = CreateWindowExW(WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE | WS_EX_TOPMOST, kind.lpszClassName, L"Everything", WS_POPUP, (GetSystemMetrics(SM_CXSCREEN) - w) / 2, (GetSystemMetrics(SM_CYSCREEN) - h) / 2, w, h,
				NULL, NULL, kind.hInstance, NULL);
			// DWMWA_WINDOW_CORNER_PREFERENCE, DWMWCP_ROUND
			DWORD round = 2;
			DwmSetWindowAttribute(shown.own, 33, &round, sizeof round);
			ShowWindow(shown.own, SW_SHOWNOACTIVATE);
		}
		MsgWaitForMultipleObjects(0, NULL, FALSE, LOOK, QS_ALLINPUT);
		for (MSG message; PeekMessageW(&message, NULL, 0, 0, PM_REMOVE);)
			DispatchMessageW(&message);
	}
	if (shown.own)
		DestroyWindow(shown.own);
	return 0;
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
	CloseHandle(CreateThread(NULL, 0, say_that_it_starts, NULL, 0, NULL));
	// In UTF-8, as the manifest says.
	return start(__argc, __argv);
}
