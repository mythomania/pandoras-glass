// Virtual desktops, as far as Microsoft documents them: which one a window of ours is on, and to put it on another. win.h says what each does.
#include "own.h"
#include "windows.h"
#include <shobjidl.h>

static const CLSID MANAGER = { 0xaa509086, 0x5ca9, 0x4c25, { 0x8f, 0x95, 0x58, 0x9d, 0x3c, 0x07, 0xb4, 0x8a } };
static const IID IS_MANAGER = { 0xa5cd92ff, 0x29be, 0x454c, { 0x8d, 0x04, 0xd8, 0x28, 0x79, 0xfb, 0x3f, 0x1b } };

enum wanted { WHICH, PUT, IS_SEEN };

// On the thread of who asks, as the answer comes from another process, and COM refuses to ask one while a message sent by another thread is being answered (RPC_E_CANTCALLOUT_ININPUTSYNCCALL).
static HRESULT ask(enum wanted what, HWND hwnd, GUID *desktop, BOOL *is_seen)
{
	IVirtualDesktopManager *manager = NULL;
	HRESULT begun = CoInitializeEx(NULL, COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE);
	HRESULT result = CoCreateInstance(&MANAGER, NULL, CLSCTX_INPROC_SERVER, &IS_MANAGER, (void **)&manager);
	if (SUCCEEDED(result)) {
		result = what == WHICH ? IVirtualDesktopManager_GetWindowDesktopId(manager, hwnd, desktop) : what == PUT ? IVirtualDesktopManager_MoveWindowToDesktop(manager, hwnd, desktop)
			: IVirtualDesktopManager_IsWindowOnCurrentVirtualDesktop(manager, hwnd, is_seen);
		IVirtualDesktopManager_Release(manager);
	}
	if (SUCCEEDED(begun))
		CoUninitialize();
	return result;
}

static int failure_of(HRESULT result)
{
	return -(int)(HRESULT_FACILITY(result) == FACILITY_WIN32 && HRESULT_CODE(result) ? HRESULT_CODE(result) : ERROR_NOT_FOUND);
}

GIVEN int win_window_desktop(win_window *window, unsigned char *room, size_t size)
{
	GUID desktop = { 0 };
	HRESULT result = ask(WHICH, window->hwnd, &desktop, NULL);
	wchar_t text[40];
	// All zero until Windows has noticed the window.
	if (FAILED(result) || IsEqualGUID(&desktop, &GUID_NULL) || !StringFromGUID2(&desktop, text, 40))
		return FAILED(result) ? failure_of(result) : -(int)ERROR_NOT_FOUND;
	return own_give(own_text(text, -1), room, size);
}

static bool read_desktop(const char *text, GUID *desktop)
{
	wchar_t *wide = own_wide(text, -1);
	bool is_one = wide && SUCCEEDED(IIDFromString(wide, desktop));
	free(wide);
	return is_one;
}

GIVEN int win_window_to_desktop(win_window *window, const char *text)
{
	GUID desktop;
	if (!read_desktop(text, &desktop))
		return -(int)ERROR_INVALID_PARAMETER;
	HRESULT result = ask(PUT, window->hwnd, &desktop, NULL);
	return FAILED(result) ? failure_of(result) : 0;
}

GIVEN int win_window_is_on_desktop(win_window *window)
{
	BOOL is_seen = TRUE;
	return FAILED(ask(IS_SEEN, window->hwnd, NULL, &is_seen)) || is_seen;
}

// Windows documents no way to ask for it. It's only used to say something to a person.
GIVEN int win_desktop_number(const char *text)
{
	GUID desktop, all[256];
	DWORD size = sizeof all;
	if (!read_desktop(text, &desktop) || RegGetValueW(HKEY_CURRENT_USER, L"Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\VirtualDesktops", L"VirtualDesktopIDs", RRF_RT_REG_BINARY, NULL, all, &size))
		return 0;
	for (DWORD at = 0; at < size / sizeof *all; at++)
		if (IsEqualGUID(&all[at], &desktop))
			return (int)at + 1;
	return 0;
}
