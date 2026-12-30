// The icon in the notification area. https://learn.microsoft.com/en-us/windows/win32/api/shellapi/nf-shellapi-shell_notifyiconw
#include "own.h"
#include "windows.h"

#define SAID (WM_APP + 1) // from the taskbar, to the window here
#define MENU (WM_APP + 2) // to the window here: lparam: the items, which it frees
#define MOST 32 // of what the person did and nobody has asked for yet

// All of this belongs to the thread of the windows, but for what happened, which has a lock.
static HWND window;
static HICON picture;
static wchar_t title[128];
static POINT menu_at;
static UINT taskbar_created;
static int happened[MOST], first, count;
static SRWLOCK lock = SRWLOCK_INIT;

static void say(int what)
{
	AcquireSRWLockExclusive(&lock);
	if (count < MOST)
		happened[(first + count++) % MOST] = what;
	ReleaseSRWLockExclusive(&lock);
	own_wake(NULL);
}

static NOTIFYICONDATAW about(void)
{
	NOTIFYICONDATAW data = { .cbSize = sizeof data, .hWnd = window, .uID = 1, .uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP | NIF_SHOWTIP, .uCallbackMessage = SAID, .hIcon = picture };
	wcscpy(data.szTip, title);
	return data;
}

static bool add(void)
{
	NOTIFYICONDATAW data = about();
	if (!Shell_NotifyIconW(NIM_ADD, &data))
		return false;
	data.uVersion = NOTIFYICON_VERSION_4;
	Shell_NotifyIconW(NIM_SETVERSION, &data);
	return true;
}

static void show_menu(wchar_t *items)
{
	HMENU menu = CreatePopupMenu();
	int number = 0;
	for (wchar_t *item = items, *end; menu && (end = wcschr(item, L'\n')); item = end + 1, number++) {
		*end = 0;
		// Identifiers begin at 1, as 0 is that nothing was chosen. Items are texts as they are: "&" would mark a letter.
		wchar_t text[256];
		int length = 0;
		for (const wchar_t *from = item; *from && length < 253; from++) {
			if (*from == L'&')
				text[length++] = L'&';
			text[length++] = *from;
		}
		text[length] = 0;
		AppendMenuW(menu, *item ? MF_STRING : MF_SEPARATOR, number + 1, *item ? text : NULL);
	}
	// Else it stays when the person clicks elsewhere, and the next one goes at once (TrackPopupMenu, "Remarks").
	SetForegroundWindow(window);
	int chosen = menu ? TrackPopupMenu(menu, TPM_RETURNCMD | TPM_RIGHTBUTTON, menu_at.x, menu_at.y, 0, window, NULL) : 0;
	PostMessageW(window, WM_NULL, 0, 0);
	if (menu)
		DestroyMenu(menu);
	if (chosen)
		say(WIN_TRAY_CHOSEN + chosen - 1);
}

static LRESULT CALLBACK procedure(HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam)
{
	// The taskbar has forgotten all icons, or only says that the density has changed: then there is one still, which is changed.
	if (message == taskbar_created && picture) {
		NOTIFYICONDATAW data = about();
		if (!add())
			Shell_NotifyIconW(NIM_MODIFY, &data);
		return 0;
	}
	if (message == MENU) {
		show_menu((wchar_t *)lparam);
		free((wchar_t *)lparam);
		return 0;
	}
	if (message == SAID) {
		switch (LOWORD(lparam)) {
		case NIN_SELECT:
		case NIN_KEYSELECT:
			say(WIN_TRAY_PRESSED);
			break;
		case WM_CONTEXTMENU:
			menu_at = (POINT){ GET_X_LPARAM(wparam), GET_Y_LPARAM(wparam) };
			say(WIN_TRAY_MENU);
			break;
		}
		return 0;
	}
	return DefWindowProcW(hwnd, message, wparam, lparam);
}

typedef struct { const unsigned char *bytes; int side; const wchar_t *title; } showing;

static HICON icon_of(const unsigned char *bytes, int side)
{
	BITMAPINFO info = { .bmiHeader = { .biSize = sizeof info.bmiHeader, .biWidth = side, .biHeight = -side, .biPlanes = 1, .biBitCount = 32 } };
	void *pixels = NULL;
	HBITMAP color = CreateDIBSection(NULL, &info, DIB_RGB_COLORS, &pixels, NULL, 0), mask = CreateBitmap(side, side, 1, 1, NULL);
	HICON icon = NULL;
	if (color && mask) {
		memcpy(pixels, bytes, (size_t)side * side * 4);
		ICONINFO both = { .fIcon = TRUE, .hbmMask = mask, .hbmColor = color };
		icon = CreateIconIndirect(&both);
	}
	if (color)
		DeleteObject(color);
	if (mask)
		DeleteObject(mask);
	return icon;
}

static int show_there(void *with)
{
	showing *what = with;
	if (!window) {
		// Not one for messages alone: those aren't told that the taskbar is there again.
		WNDCLASSEXW kind = { .cbSize = sizeof kind, .lpfnWndProc = procedure, .hInstance = GetModuleHandleW(NULL), .lpszClassName = L"own tray" };
		taskbar_created = RegisterWindowMessageW(L"TaskbarCreated");
		RegisterClassExW(&kind);
		window = CreateWindowExW(WS_EX_TOOLWINDOW, L"own tray", L"", WS_POPUP, 0, 0, 0, 0, NULL, NULL, kind.hInstance, NULL);
		if (!window)
			return own_failure();
	}
	HICON before = picture, now = icon_of(what->bytes, what->side);
	if (!now)
		return own_failure();
	picture = now;
	wcsncpy(title, what->title, 127);
	if (before) {
		NOTIFYICONDATAW data = about();
		Shell_NotifyIconW(NIM_MODIFY, &data);
		DestroyIcon(before);
	} else
		// Without a taskbar it fails, and is added once there is one.
		add();
	return 0;
}

GIVEN int win_tray_show(const unsigned char *bytes, size_t length, int side, const char *name)
{
	if (side < 1 || side > 256 || length != (size_t)side * side * 4)
		return -(int)ERROR_INVALID_PARAMETER;
	wchar_t *wide = own_wide(name, -1);
	showing what = { bytes, side, wide };
	int result = wide ? own_there(show_there, &what) : own_failure();
	free(wide);
	return result;
}

static int remove_there(void *with)
{
	if (picture) {
		NOTIFYICONDATAW data = about();
		Shell_NotifyIconW(NIM_DELETE, &data);
		DestroyIcon(picture);
		picture = NULL;
	}
	return 0;
}

GIVEN void win_tray_remove(void)
{
	own_there(remove_there, NULL);
	AcquireSRWLockExclusive(&lock);
	count = 0;
	ReleaseSRWLockExclusive(&lock);
}

GIVEN int win_tray_next(void)
{
	int what = WIN_TRAY_NOTHING;
	AcquireSRWLockExclusive(&lock);
	if (count) {
		what = happened[first];
		first = (first + 1) % MOST, count--;
	}
	ReleaseSRWLockExclusive(&lock);
	return what;
}

// Not own_there: whoever asks would wait for as long as the menu is open.
static int menu_there(void *with)
{
	return PostMessageW(window, MENU, 0, (LPARAM)with) ? 0 : own_failure();
}

GIVEN int win_tray_menu(const char *items)
{
	wchar_t *all = own_wide(items, -1);
	if (!all)
		return own_failure();
	int result = window ? own_there(menu_there, all) : -(int)ERROR_INVALID_WINDOW_HANDLE;
	if (result < 0)
		free(all);
	return result;
}
