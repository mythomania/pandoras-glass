// Files, time and this process. win.h says what each does.
#include "own.h"
#include <bcrypt.h>
#include <io.h>
#include <shlobj.h>
#include <winioctl.h>
#include <aclapi.h>
#include <wincrypt.h>
#include <sddl.h>
#include <shlwapi.h>
#include <stdio.h>

// Texts ------------------------------------------------------------------------------------------

int own_failure(void)
{
	DWORD code = GetLastError();
	return code ? -(int)code : -(int)ERROR_GEN_FAILURE;
}

void *own_nothing(DWORD code)
{
	SetLastError(code);
	return NULL;
}

// A name of a file is any 16-bit units there, also halves of pairs alone. Such a half is written as UTF-8 would write its number (WTF-8,
// https://wtf-8.codeberg.page), so that every file can be named here.
wchar_t *own_wide(const char *text, int length)
{
	size_t bytes = length < 0 ? strlen(text) : (size_t)length, at = 0, used = 0;
	const unsigned char *from = (const unsigned char *)text;
	wchar_t *wide = malloc((bytes + 1) * sizeof *wide);
	if (!wide)
		return own_nothing(ERROR_NOT_ENOUGH_MEMORY);
	while (at < bytes) {
		unsigned first = from[at], more = first < 0x80 ? 0 : first >= 0xC2 && first < 0xE0 ? 1 : first >= 0xE0 && first < 0xF0 ? 2 : first >= 0xF0 && first < 0xF5 ? 3 : 4;
		unsigned long code = more == 0 ? first : first & (0x3Fu >> more);
		bool is_right = more < 4 && at + more < bytes;
		for (unsigned next = 1; is_right && next <= more; next++) {
			is_right = (from[at + next] & 0xC0) == 0x80;
			code = code << 6 | (from[at + next] & 0x3F);
		}
		// The shortest way to write it is the only one.
		if (!is_right || (more == 2 && code < 0x800) || (more == 3 && (code < 0x10000 || code > 0x10FFFF))) {
			free(wide);
			return own_nothing(ERROR_NO_UNICODE_TRANSLATION);
		}
		at += more + 1;
		if (code >= 0x10000) {
			wide[used++] = (wchar_t)(0xD800 + ((code - 0x10000) >> 10));
			wide[used++] = (wchar_t)(0xDC00 + ((code - 0x10000) & 0x3FF));
		} else {
			wide[used++] = (wchar_t)code;
		}
	}
	wide[used] = 0;
	return wide;
}

char *own_text(const wchar_t *wide, int length)
{
	size_t units = length < 0 ? wcslen(wide) : (size_t)length, used = 0;
	unsigned char *text = malloc(units * 3 + 1);
	if (!text)
		return own_nothing(ERROR_NOT_ENOUGH_MEMORY);
	for (size_t at = 0; at < units; at++) {
		unsigned long code = wide[at];
		if (code >= 0xD800 && code < 0xDC00 && at + 1 < units && wide[at + 1] >= 0xDC00 && wide[at + 1] < 0xE000)
			code = 0x10000 + ((code - 0xD800) << 10) + (wide[++at] - 0xDC00);
		if (code < 0x80) {
			text[used++] = (unsigned char)code;
			continue;
		}
		int more = code < 0x800 ? 1 : code < 0x10000 ? 2 : 3;
		text[used++] = (unsigned char)((0xFF00 >> (more + 1) & 0xFF) | code >> 6 * more);
		while (more--)
			text[used++] = (unsigned char)(0x80 | (code >> 6 * more & 0x3F));
	}
	text[used] = 0;
	return (char *)text;
}

int own_give(char *text, unsigned char *room, size_t size)
{
	if (!text)
		return own_failure();
	size_t length = strlen(text);
	memcpy(room, text, length < size ? length : size);
	free(text);
	return (int)length;
}

// Paths ------------------------------------------------------------------------------------------

// https://learn.microsoft.com/en-us/windows/win32/fileio/naming-a-file. With \\?\ in front, Windows itself takes a space or a dot at the end, but then no other
// program can open the file.
static bool can_be_name(const wchar_t *name, size_t length)
{
	for (size_t at = 0; at < length; at++)
		if (name[at] < 32 || wcschr(L"<>:\"\\|?*", name[at]))
			return false;
	return length > 0 && length <= 255 && name[length - 1] != L' ' && name[length - 1] != L'.';
}

wchar_t *own_path(const char *path)
{
	wchar_t *wide = own_wide(path, -1);
	if (!wide)
		return NULL;
	wchar_t *result = malloc((wcslen(wide) + 10) * sizeof *result);
	if (!result) {
		free(wide);
		return own_nothing(ERROR_NOT_ENOUGH_MEMORY);
	}
	wchar_t *to = result;
	*to = 0;
	int names = 0;
	bool is_right = wide[0] == L'/' || (iswalpha(wide[0]) && wide[1] == L':' && wide[2] == L'/'), is_shared = false;
	for (const wchar_t *at = wide; is_right && *at;) {
		while (*at == L'/')
			at++;
		size_t length = wcscspn(at, L"/");
		if (!length)
			break;
		if (names == 0 && length == 2 && at[1] == L':' && iswalpha(at[0])) {
			to += swprintf(to, 8, L"\\\\?\\%c:", towupper(at[0]));
		} else if (names == 0 && length == 3 && !wcsncmp(at, L"UNC", 3)) {
			to += swprintf(to, 9, L"\\\\?\\UNC");
			is_shared = true;
		} else if (names > 0 && length <= 2 && at[0] == L'.' && at[length - 1] == L'.') {
			// As Windows does it with other paths, whatever is a link in it
			at += length;
			if (length == 2 && names > (is_shared ? 3 : 1)) {
				while (*--to != L'\\')
					;
				*to = 0;
				names--;
			}
			continue;
		} else if (names > 0 && can_be_name(at, length)) {
			*to++ = L'\\';
			memcpy(to, at, length * sizeof *to);
			to += length;
			*to = 0;
		} else {
			// The root has only drives, so nothing else is there.
			SetLastError(names ? ERROR_INVALID_NAME : ERROR_PATH_NOT_FOUND);
			is_right = false;
			break;
		}
		at += length;
		names++;
	}
	if (is_right && is_shared && names < 3) {
		SetLastError(ERROR_PATH_NOT_FOUND);
		is_right = false;
	} else if (is_right && names == 1) {
		// The drive's own folder, and not where some program was on it last
		*to++ = L'\\';
		*to = 0;
	} else if (!is_right && wide[0] != L'/') {
		SetLastError(ERROR_INVALID_NAME);
	}
	free(wide);
	if (is_right)
		return result;
	DWORD code = GetLastError();
	free(result);
	return own_nothing(code);
}

char *own_path_back(const wchar_t *path)
{
	const wchar_t *rest = path;
	bool is_shared = false;
	if (!wcsncmp(rest, L"\\\\?\\UNC\\", 8))
		rest += 7, is_shared = true;
	else if (!wcsncmp(rest, L"\\\\?\\", 4))
		rest += 4;
	else if (!wcsncmp(rest, L"\\\\", 2))
		rest += 1, is_shared = true;
	char *text = own_text(rest, -1);
	if (!text)
		return NULL;
	char *result = malloc(strlen(text) + 8);
	if (!result) {
		free(text);
		return own_nothing(ERROR_NOT_ENOUGH_MEMORY);
	}
	sprintf(result, is_shared ? "/UNC%s" : "/%s", text);
	free(text);
	for (char *at = result; *at; at++)
		if (*at == '\\')
			*at = '/';
	size_t length = strlen(result);
	if (length > 1 && result[length - 1] == '/')
		result[length - 1] = 0;
	return result;
}

GIVEN int win_shown(const char *path, unsigned char *room, size_t size)
{
	wchar_t *wide = own_path(path);
	if (!wide)
		return own_failure();
	const wchar_t *shown = !wcsncmp(wide, L"\\\\?\\UNC\\", 8) ? wide + 6 : wide[0] ? wide + 4 : L"\\";
	char *text = own_text(shown, -1);
	if (text && !wcsncmp(wide, L"\\\\?\\UNC\\", 8))
		text[0] = '\\';
	free(wide);
	return own_give(text, room, size);
}

GIVEN int win_written(const char *text, unsigned char *room, size_t size)
{
	wchar_t *wide = own_wide(text, -1), full[32768];
	if (!wide)
		return own_failure();
	// One of ours, as it can only be there: Windows would take it for a folder of the drive where this process is.
	bool is_ours = wide[0] == L'/' && ((iswalpha(wide[1]) && wide[2] == L':') || !wcsncmp(wide, L"/UNC/", 5));
	if (is_ours) {
		free(wide);
		wide = own_path(text);
		if (!wide)
			return own_failure();
	}
	DWORD length = GetFullPathNameW(wide, 32768, full, NULL);
	free(wide);
	if (!length || length >= 32768)
		return own_failure();
	return own_give(own_path_back(full), room, size);
}

// This process ------------------------------------------------------------------------------------

GIVEN const char *win_version(void)
{
	return "win-1";
}

GIVEN int win_message(int code, unsigned char *room, size_t size)
{
	wchar_t wide[1024];
	DWORD length = FormatMessageW(FORMAT_MESSAGE_FROM_SYSTEM | FORMAT_MESSAGE_IGNORE_INSERTS | FORMAT_MESSAGE_MAX_WIDTH_MASK, NULL, (DWORD)code, 0, wide, 1024, NULL);
	while (length && (wide[length - 1] == L' ' || wide[length - 1] == L'.'))
		length--;
	char *text = length ? own_text(wide, (int)length) : NULL;
	if (!text) {
		text = malloc(32);
		if (!text)
			return 0;
		sprintf(text, "error %d of Windows", code);
	}
	return own_give(text, room, size);
}

GIVEN double win_now_ms(void)
{
	LARGE_INTEGER now, second;
	QueryPerformanceCounter(&now);
	QueryPerformanceFrequency(&second);
	return (double)now.QuadPart * 1000 / (double)second.QuadPart;
}

// 100 ns since 1601
static const long long TICKS = 10000000, UNTIL_1970 = 11644473600;

GIVEN double win_unix_time(void)
{
	FILETIME time;
	GetSystemTimePreciseAsFileTime(&time);
	long long ticks = (long long)time.dwHighDateTime << 32 | time.dwLowDateTime;
	return (double)(ticks - UNTIL_1970 * TICKS) / (double)TICKS;
}

GIVEN int win_random(unsigned char *room, size_t size)
{
	return BCryptGenRandom(NULL, room, (ULONG)size, BCRYPT_USE_SYSTEM_PREFERRED_RNG) ? -(int)ERROR_GEN_FAILURE : 0;
}

GIVEN int win_process_id(void)
{
	return (int)GetCurrentProcessId();
}

GIVEN int win_is_alive(int process)
{
	HANDLE handle = OpenProcess(SYNCHRONIZE, FALSE, (DWORD)process);
	if (!handle)
		return GetLastError() == ERROR_ACCESS_DENIED;
	DWORD state = WaitForSingleObject(handle, 0);
	CloseHandle(handle);
	return state == WAIT_TIMEOUT;
}

// https://pubs.opengroup.org/onlinepubs/9799919799/basedefs/V1_chap08.html#tag_08_03, TZ
static char *zone(void)
{
	TIME_ZONE_INFORMATION about;
	if (GetTimeZoneInformation(&about) == TIME_ZONE_ID_INVALID)
		return NULL;
	char *text = malloc(128);
	if (!text)
		return own_nothing(ERROR_NOT_ENOUGH_MEMORY);
	// POSIX counts westward, as Windows does.
	int standard = (int)(about.Bias + about.StandardBias), summer = (int)(about.Bias + about.DaylightBias);
	char *to = text;
	to += sprintf(to, "<STD>%s%d:%02d", standard < 0 ? "-" : "", abs(standard) / 60, abs(standard) % 60);
	// With a year, it's a rule for that year alone.
	if (about.StandardDate.wMonth && about.DaylightDate.wMonth && !about.StandardDate.wYear) {
		const SYSTEMTIME *begin = &about.DaylightDate, *end = &about.StandardDate;
		to += sprintf(to, "<DST>%s%d:%02d", summer < 0 ? "-" : "", abs(summer) / 60, abs(summer) % 60);
		// Both count the weeks from 1 to 5 for the last, and the days from Sunday.
		to += sprintf(to, ",M%d.%d.%d/%d:%02d", begin->wMonth, begin->wDay, begin->wDayOfWeek, begin->wHour, begin->wMinute);
		sprintf(to, ",M%d.%d.%d/%d:%02d", end->wMonth, end->wDay, end->wDayOfWeek, end->wHour, end->wMinute);
	}
	return text;
}

// The authorities that this user trusts for servers, in PEM. Windows gets those that it knows only when it needs them first
// (https://learn.microsoft.com/en-us/windows-server/identity/ad-cs/certificate-trust), so there can be fewer than there would be.
static char *certificates(void)
{
	char *all = calloc(1, 1);
	size_t length = 0;
	HCERTSTORE store = CertOpenSystemStoreW(0, L"ROOT");
	if (!store) {
		free(all);
		return NULL;
	}
	for (const CERT_CONTEXT *one = NULL; all && (one = CertEnumCertificatesInStore(store, one));) {
		DWORD size = 0;
		if (CertVerifyTimeValidity(NULL, one->pCertInfo) || !CryptBinaryToStringA(one->pbCertEncoded, one->cbCertEncoded, CRYPT_STRING_BASE64HEADER, NULL, &size))
			continue;
		char *more = realloc(all, length + size + 1);
		if (!more)
			break;
		all = more;
		if (CryptBinaryToStringA(one->pbCertEncoded, one->cbCertEncoded, CRYPT_STRING_BASE64HEADER, all + length, &size))
			length += size;
		all[length] = 0;
	}
	CertCloseStore(store, 0);
	return all;
}

GIVEN int win_about(int what, unsigned char *room, size_t size)
{
	wchar_t wide[32768];
	if (what == WIN_DIRECTORY || what == WIN_PROGRAM || what == WIN_TEMPORARY) {
		DWORD length = what == WIN_DIRECTORY ? GetCurrentDirectoryW(32768, wide) : what == WIN_PROGRAM ? GetModuleFileNameW(NULL, wide, 32768) : GetTempPathW(32768, wide);
		return length && length < 32768 ? own_give(own_path_back(wide), room, size) : own_failure();
	} else if (what == WIN_LOCAL_DATA || what == WIN_HOME || what == WIN_FONTS || what == WIN_SHARED_DATA) {
		PWSTR found = NULL;
		HRESULT result = SHGetKnownFolderPath(what == WIN_LOCAL_DATA ? &FOLDERID_LocalAppData : what == WIN_HOME ? &FOLDERID_Profile : what == WIN_FONTS ? &FOLDERID_Fonts : &FOLDERID_RoamingAppData, 0, NULL, &found);
		char *text = result == S_OK ? own_path_back(found) : own_nothing(ERROR_PATH_NOT_FOUND);
		CoTaskMemFree(found);
		return own_give(text, room, size);
	} else if (what == WIN_LANGUAGE) {
		return GetUserDefaultLocaleName(wide, LOCALE_NAME_MAX_LENGTH) ? own_give(own_text(wide, -1), room, size) : own_failure();
	} else if (what == WIN_CERTIFICATES) {
		return own_give(certificates(), room, size);
	} else if (what == WIN_ZONE) {
		return own_give(zone(), room, size);
	}
	return -(int)ERROR_INVALID_PARAMETER;
}

static LONG was_called;

static void CALLBACK is_called(void *given, BOOLEAN timed_out)
{
	(void)given, (void)timed_out;
	InterlockedExchange(&was_called, 1);
	own_wake(NULL);
}

GIVEN int win_only_one(const char *name)
{
	wchar_t *wide = own_wide(name, -1), full[300];
	if (!wide)
		return own_failure();
	// A backslash would lead elsewhere. The name is the user's, as each session has "Local" for itself.
	for (wchar_t *at = wide; *at; at++)
		if (*at == L'\\')
			*at = L'/';
	int length = swprintf(full, 300, L"Local\\%ls", wide);
	free(wide);
	if (length < 0)
		return -(int)ERROR_FILENAME_EXCED_RANGE;
	HANDLE event = CreateEventW(NULL, FALSE, FALSE, full);
	if (!event)
		return own_failure();
	if (GetLastError() != ERROR_ALREADY_EXISTS) {
		HANDLE wait;
		return own_get_port() && RegisterWaitForSingleObject(&wait, event, is_called, NULL, INFINITE, WT_EXECUTEDEFAULT) ? 1 : own_failure();
	}
	// Whoever was started just now may come to the front, and lets the other one do so instead.
	AllowSetForegroundWindow(ASFW_ANY);
	SetEvent(event);
	CloseHandle(event);
	return 0;
}

GIVEN int win_was_called(void)
{
	return InterlockedExchange(&was_called, 0);
}

// https://learn.microsoft.com/en-us/windows/apps/desktop/modernize/ui/apply-windows-themes asks a class of WinRT for a color; this is where that has it from.
static HKEY colors;
static HANDLE colors_changed;
static LONG is_dark;

static void CALLBACK look_at_colors(void *given, BOOLEAN timed_out)
{
	(void)given, (void)timed_out;
	// First, so that nothing is missed in between.
	RegNotifyChangeKeyValue(colors, FALSE, REG_NOTIFY_CHANGE_LAST_SET | REG_NOTIFY_THREAD_AGNOSTIC, colors_changed, TRUE);
	DWORD is_light = 1, size = sizeof is_light;
	RegGetValueW(colors, NULL, L"AppsUseLightTheme", RRF_RT_REG_DWORD, NULL, &is_light, &size);
	if (InterlockedExchange(&is_dark, !is_light) != !is_light)
		own_wake(NULL);
}

GIVEN int win_is_dark(void)
{
	HANDLE wait;
	if (!colors_changed && own_get_port()) {
		colors_changed = CreateEventW(NULL, FALSE, FALSE, NULL);
		if (colors_changed && !RegOpenKeyExW(HKEY_CURRENT_USER, L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize", 0, KEY_READ, &colors)) {
			look_at_colors(NULL, FALSE);
			RegisterWaitForSingleObject(&wait, colors_changed, look_at_colors, NULL, INFINITE, WT_EXECUTEDEFAULT);
		}
	}
	return InterlockedCompareExchange(&is_dark, 0, 0);
}

// Files ------------------------------------------------------------------------------------------

struct win_file {
	HANDLE handle;
	// Of a list of notes: the names, and where reading is
	char *list;
	size_t length, at;
};

static const DWORD ALL_SHARED = FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE;

static HANDLE open_to_look(const wchar_t *path, DWORD access, bool follows)
{
	return CreateFileW(path, access, ALL_SHARED, NULL, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS | (follows ? 0 : FILE_FLAG_OPEN_REPARSE_POINT), NULL);
}

static win_file *file_of(HANDLE handle)
{
	if (handle == INVALID_HANDLE_VALUE)
		return NULL;
	win_file *file = calloc(1, sizeof *file);
	if (!file) {
		CloseHandle(handle);
		return own_nothing(ERROR_NOT_ENOUGH_MEMORY);
	}
	file->handle = handle;
	return file;
}

HANDLE own_handle_of(win_file *file)
{
	return file->handle;
}

GIVEN win_file *win_open_passing(void)
{
	wchar_t folder[MAX_PATH + 1], name[MAX_PATH + 1];
	if (!GetTempPathW(MAX_PATH, folder) || !GetTempFileNameW(folder, L"own", 0, name))
		return own_nothing(GetLastError());
	// Written to the disk only if memory is short.
	return file_of(CreateFileW(name, GENERIC_READ | GENERIC_WRITE | DELETE, ALL_SHARED, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_TEMPORARY | FILE_FLAG_DELETE_ON_CLOSE, NULL));
}

GIVEN win_file *win_open(const char *path, int how)
{
	wchar_t *wide = own_path(path);
	if (!wide)
		return NULL;
	if ((how == WIN_HOLD || how == WIN_HOLD_TARGET) && !*wide) {
		// All drives together, which are no folder to Windows.
		free(wide);
		win_file *file = calloc(1, sizeof *file);
		if (!file)
			return own_nothing(ERROR_NOT_ENOUGH_MEMORY);
		file->handle = INVALID_HANDLE_VALUE;
		return file;
	}
	if (how == WIN_HOLD || how == WIN_HOLD_TARGET) {
		// Who only asks for attributes shares everything, so it asks to read. Nobody can rename a folder in which something is open.
		HANDLE handle = CreateFileW(wide, FILE_READ_DATA | FILE_READ_ATTRIBUTES, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS | (how == WIN_HOLD ? FILE_FLAG_OPEN_REPARSE_POINT : 0), NULL);
		DWORD code = GetLastError();
		free(wide);
		SetLastError(code);
		return file_of(handle);
	}
	// Others may rename or remove it meanwhile, as on every other system.
	HANDLE handle = how == WIN_CREATE ? CreateFileW(wide, GENERIC_READ | GENERIC_WRITE, ALL_SHARED, NULL, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, NULL)
		: CreateFileW(wide, GENERIC_READ, ALL_SHARED, NULL, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL);
	DWORD code = GetLastError();
	free(wide);
	SetLastError(code);
	return file_of(handle);
}

static wchar_t *with_note(const char *path, const char *name)
{
	wchar_t *wide = own_path(path), *own = wide ? own_wide(name, -1) : NULL, *all = NULL;
	if (own && *own && !wcspbrk(own, L":\\/"))
		all = malloc((wcslen(wide) + wcslen(own) + 2) * sizeof *all);
	if (all)
		swprintf(all, wcslen(wide) + wcslen(own) + 2, L"%ls:%ls", wide, own);
	else if (own)
		SetLastError(ERROR_INVALID_NAME);
	DWORD code = GetLastError();
	free(wide);
	free(own);
	SetLastError(code);
	return all;
}

// https://learn.microsoft.com/en-us/windows/win32/fileio/file-streams: "::$DATA" is the content, and "Zone.Identifier" where it was loaded from.
static win_file *list_notes(const char *path)
{
	wchar_t *wide = own_path(path);
	if (!wide)
		return NULL;
	win_file *file = calloc(1, sizeof *file);
	WIN32_FIND_STREAM_DATA found;
	HANDLE search = file ? FindFirstStreamW(wide, FindStreamInfoStandard, &found, 0) : INVALID_HANDLE_VALUE;
	DWORD code = GetLastError();
	free(wide);
	if (!file)
		return own_nothing(ERROR_NOT_ENOUGH_MEMORY);
	file->handle = INVALID_HANDLE_VALUE;
	if (search == INVALID_HANDLE_VALUE) {
		// A disk without such streams, or a folder without any
		if (code == ERROR_HANDLE_EOF || code == ERROR_INVALID_PARAMETER || code == ERROR_NOT_SUPPORTED || code == ERROR_INVALID_FUNCTION || code == ERROR_CALL_NOT_IMPLEMENTED)
			return file;
		free(file);
		return own_nothing(code);
	}
	do {
		wchar_t *end = wcschr(found.cStreamName + 1, L':');
		char *name = end && end > found.cStreamName + 1 ? own_text(found.cStreamName + 1, (int)(end - found.cStreamName - 1)) : NULL;
		char *more = name ? realloc(file->list, file->length + strlen(name) + 1) : NULL;
		if (more) {
			memcpy(more + file->length, name, strlen(name) + 1);
			file->list = more;
			file->length += strlen(name) + 1;
		}
		free(name);
	} while (FindNextStreamW(search, &found));
	FindClose(search);
	return file;
}

GIVEN win_file *win_open_note(const char *path, const char *name, int how)
{
	if (!*name)
		return list_notes(path);
	wchar_t *wide = with_note(path, name);
	if (!wide)
		return NULL;
	HANDLE handle = CreateFileW(wide, how == WIN_CREATE ? GENERIC_READ | GENERIC_WRITE : GENERIC_READ, ALL_SHARED, NULL, how == WIN_CREATE ? CREATE_ALWAYS : OPEN_EXISTING,
		FILE_FLAG_BACKUP_SEMANTICS, NULL);
	DWORD code = GetLastError();
	free(wide);
	SetLastError(code);
	return file_of(handle);
}

GIVEN void win_close(win_file *file)
{
	if (file->handle != INVALID_HANDLE_VALUE)
		CloseHandle(file->handle);
	free(file->list);
	free(file);
}

GIVEN long long win_size(win_file *file)
{
	LARGE_INTEGER size;
	if (file->handle == INVALID_HANDLE_VALUE)
		return (long long)file->length;
	return GetFileSizeEx(file->handle, &size) ? size.QuadPart : own_failure();
}

static const size_t MOST = 1 << 30;

GIVEN int win_read(win_file *file, unsigned char *room, size_t size)
{
	size_t got = 0;
	if (size > MOST)
		size = MOST;
	if (file->handle == INVALID_HANDLE_VALUE) {
		got = file->length - file->at < size ? file->length - file->at : size;
		memcpy(room, file->list + file->at, got);
		file->at += got;
		return (int)got;
	}
	while (got < size) {
		DWORD count = 0;
		if (!ReadFile(file->handle, room + got, (DWORD)(size - got), &count, NULL) && GetLastError() != ERROR_HANDLE_EOF)
			return own_failure();
		if (!count)
			break;
		got += count;
	}
	return (int)got;
}

GIVEN int win_write(win_file *file, const unsigned char *bytes, size_t length)
{
	while (length) {
		DWORD count = 0;
		if (!WriteFile(file->handle, bytes, (DWORD)(length < MOST ? length : MOST), &count, NULL))
			return own_failure();
		bytes += count;
		length -= count;
	}
	return 0;
}

GIVEN int win_seek(win_file *file, long long at)
{
	LARGE_INTEGER place = { .QuadPart = at };
	return SetFilePointerEx(file->handle, place, NULL, FILE_BEGIN) ? 0 : own_failure();
}

GIVEN int win_sync(win_file *file)
{
	return FlushFileBuffers(file->handle) ? 0 : own_failure();
}

static int look_at(HANDLE handle, double *about)
{
	memset(about, 0, WIN_ABOUT * sizeof *about);
	BY_HANDLE_FILE_INFORMATION found;
	FILE_ATTRIBUTE_TAG_INFO tag = { 0 };
	FILE_BASIC_INFO basic = { 0 };
	DWORD type = GetFileType(handle);
	BOOL ok = GetFileInformationByHandle(handle, &found);
	DWORD code = GetLastError();
	GetFileInformationByHandleEx(handle, FileAttributeTagInfo, &tag, sizeof tag);
	GetFileInformationByHandleEx(handle, FileBasicInfo, &basic, sizeof basic);
	if (!ok && type != FILE_TYPE_DISK) {
		about[0] = WIN_OTHER, about[8] = 1;
		return 0;
	}
	SetLastError(code);
	if (!ok)
		return own_failure();
	bool is_link = (found.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) && (tag.ReparseTag == IO_REPARSE_TAG_SYMLINK || tag.ReparseTag == IO_REPARSE_TAG_MOUNT_POINT);
	long long ticks = ((long long)found.ftLastWriteTime.dwHighDateTime << 32 | found.ftLastWriteTime.dwLowDateTime) - UNTIL_1970 * TICKS;
	long long seconds = ticks / TICKS - (ticks % TICKS < 0);
	about[0] = is_link ? WIN_LINK : found.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY ? WIN_FOLDER : WIN_FILE;
	// Of a folder, that bit says something else.
	about[1] = about[0] == WIN_FOLDER || !(found.dwFileAttributes & FILE_ATTRIBUTE_READONLY);
	about[2] = (double)((long long)found.nFileSizeHigh << 32 | found.nFileSizeLow);
	about[3] = (double)seconds;
	about[4] = (double)((ticks - seconds * TICKS) * 100);
	about[5] = found.dwVolumeSerialNumber;
	about[6] = found.nFileIndexLow;
	about[7] = found.nFileIndexHigh;
	about[8] = found.nNumberOfLinks;
	// A disk that doesn't keep it, such as one with FAT, has a zero.
	long long changed = basic.ChangeTime.QuadPart > 0 ? basic.ChangeTime.QuadPart - UNTIL_1970 * TICKS : ticks;
	seconds = changed / TICKS - (changed % TICKS < 0);
	about[9] = (double)seconds;
	about[10] = (double)((changed - seconds * TICKS) * 100);
	long long made = basic.CreationTime.QuadPart > 0 ? basic.CreationTime.QuadPart - UNTIL_1970 * TICKS : 0;
	seconds = made / TICKS - (made % TICKS < 0);
	about[13] = (found.dwFileAttributes & FILE_ATTRIBUTE_ENCRYPTED) != 0;
	about[11] = (double)seconds;
	// What a drive has at its top is marked so, too.
	wchar_t path[8];
	about[14] = (found.dwFileAttributes & FILE_ATTRIBUTE_HIDDEN) && GetFinalPathNameByHandleW(handle, path, 8, VOLUME_NAME_NONE) != 1;
	about[12] = (double)((made - seconds * TICKS) * 100);
	return 0;
}

static int look_at_drives(double *about)
{
	memset(about, 0, WIN_ABOUT * sizeof *about);
	about[0] = WIN_FOLDER, about[8] = 1;
	return 0;
}

GIVEN int win_look_open(win_file *file, double *about)
{
	return file->handle == INVALID_HANDLE_VALUE ? look_at_drives(about) : look_at(file->handle, about);
}

GIVEN int win_look(const char *path, int follows, double *about)
{
	wchar_t *wide = own_path(path);
	if (!wide)
		return own_failure();
	if (!*wide) {
		free(wide);
		return look_at_drives(about);
	}
	HANDLE handle = open_to_look(wide, FILE_READ_ATTRIBUTES, follows != 0);
	DWORD code = GetLastError();
	free(wide);
	SetLastError(code);
	if (handle == INVALID_HANDLE_VALUE)
		return own_failure();
	int result = look_at(handle, about);
	code = GetLastError();
	CloseHandle(handle);
	SetLastError(code);
	return result;
}

struct win_list {
	HANDLE search;
	WIN32_FIND_DATAW found;
	bool is_there;
	DWORD drives;
};

GIVEN win_list *win_list_open(const char *path)
{
	wchar_t *wide = own_path(path);
	win_list *list = wide ? calloc(1, sizeof *list) : NULL;
	if (!list) {
		free(wide);
		return NULL;
	}
	list->search = INVALID_HANDLE_VALUE;
	if (!*wide) {
		list->drives = GetLogicalDrives();
		free(wide);
		return list;
	}
	size_t length = wcslen(wide);
	wchar_t *pattern = malloc((length + 3) * sizeof *pattern);
	if (pattern) {
		swprintf(pattern, length + 3, wide[length - 1] == L'\\' ? L"%ls*" : L"%ls\\*", wide);
		list->search = FindFirstFileExW(pattern, FindExInfoBasic, &list->found, FindExSearchNameMatch, NULL, FIND_FIRST_EX_LARGE_FETCH);
	}
	DWORD code = GetLastError();
	free(pattern);
	free(wide);
	list->is_there = list->search != INVALID_HANDLE_VALUE;
	// Only a drive's own folder can have nothing in it, as others have "." and "..".
	if (!list->is_there && code != ERROR_FILE_NOT_FOUND) {
		free(list);
		return own_nothing(code);
	}
	return list;
}

GIVEN void win_list_close(win_list *list)
{
	if (list->search != INVALID_HANDLE_VALUE)
		FindClose(list->search);
	free(list);
}

GIVEN int win_list_next(win_list *list, unsigned char *room, size_t size)
{
	size_t used = 0;
	for (int drive = 0; drive < 26 && size - used >= 4; drive++)
		if (list->drives & 1u << drive) {
			room[used] = WIN_FOLDER, room[used + 1] = (unsigned char)('A' + drive), room[used + 2] = ':', room[used + 3] = 0;
			used += 4;
			list->drives &= ~(1u << drive);
		}
	while (list->is_there) {
		const WIN32_FIND_DATAW *found = &list->found;
		if (wcscmp(found->cFileName, L".") && wcscmp(found->cFileName, L"..")) {
			char *name = own_text(found->cFileName, -1);
			size_t length = name ? strlen(name) + 1 : 0;
			if (!name || used + 1 + length > size) {
				free(name);
				return !name ? own_failure() : used ? (int)used : -(int)ERROR_INSUFFICIENT_BUFFER;
			}
			bool is_link = (found->dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) && (found->dwReserved0 == IO_REPARSE_TAG_SYMLINK || found->dwReserved0 == IO_REPARSE_TAG_MOUNT_POINT);
			room[used] = is_link ? WIN_LINK : found->dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY ? WIN_FOLDER : WIN_FILE;
			memcpy(room + used + 1, name, length);
			used += 1 + length;
			free(name);
		}
		list->is_there = FindNextFileW(list->search, &list->found);
		if (!list->is_there && GetLastError() != ERROR_NO_MORE_FILES)
			return own_failure();
	}
	return (int)used;
}

// Only this user, the system and who administers it: what Windows gives the user's own folders.
static BOOL make_own_folder(const wchar_t *path)
{
	HANDLE token;
	unsigned char room[256];
	DWORD size;
	LPWSTR user = NULL;
	wchar_t rule[400];
	SECURITY_ATTRIBUTES security = { sizeof security };
	if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token))
		return FALSE;
	BOOL ok = GetTokenInformation(token, TokenUser, room, sizeof room, &size) && ConvertSidToStringSidW(((TOKEN_USER *)room)->User.Sid, &user);
	CloseHandle(token);
	if (!ok)
		return FALSE;
	swprintf(rule, 400, L"D:P(A;OICI;FA;;;%ls)(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)", user);
	LocalFree(user);
	ok = ConvertStringSecurityDescriptorToSecurityDescriptorW(rule, SDDL_REVISION_1, &security.lpSecurityDescriptor, NULL) && CreateDirectoryW(path, &security);
	DWORD code = GetLastError();
	LocalFree(security.lpSecurityDescriptor);
	SetLastError(code);
	return ok;
}

static BOOL freeze(const wchar_t *path, bool is_frozen)
{
	DWORD now = GetFileAttributesW(path);
	return now != INVALID_FILE_ATTRIBUTES && SetFileAttributesW(path, is_frozen ? now | FILE_ATTRIBUTE_READONLY : now & ~(DWORD)FILE_ATTRIBUTE_READONLY);
}

// A link is a file or a folder of its own there, and what it leads to says which.
static BOOL make_link(const char *leads_to, const wchar_t *to)
{
	wchar_t *target = own_wide(leads_to, -1), full[32768];
	if (!target)
		return FALSE;
	const wchar_t *last = wcsrchr(to, L'\\');
	DWORD kind = INVALID_FILE_ATTRIBUTES;
	if (PathGetDriveNumberW(target) >= 0 || target[0] == L'\\')
		kind = GetFileAttributesW(target);
	else if (last && swprintf(full, 32768, L"%.*ls\\%ls", (int)(last - to), to, target) > 0) {
		// \\?\ takes no "..".
		wchar_t whole[32768];
		if (GetFullPathNameW(full + 4, 32768, whole, NULL))
			kind = GetFileAttributesW(whole);
	}
	DWORD flags = kind != INVALID_FILE_ATTRIBUTES && (kind & FILE_ATTRIBUTE_DIRECTORY) ? SYMBOLIC_LINK_FLAG_DIRECTORY : 0;
	BOOL ok = CreateSymbolicLinkW(to, target, flags | SYMBOLIC_LINK_FLAG_ALLOW_UNPRIVILEGED_CREATE);
	DWORD code = GetLastError();
	free(target);
	SetLastError(code);
	return ok;
}

GIVEN int win_do(int what, const char *from, const char *to)
{
	wchar_t *wide = what == WIN_REMOVE_NOTE ? with_note(to, from) : own_path(to);
	wchar_t *other = wide && (what == WIN_RENAME || what == WIN_RENAME_TO_FREE || what == WIN_ADD_NAME) ? own_path(from) : NULL;
	BOOL ok = FALSE;
	if (!wide || ((what == WIN_RENAME || what == WIN_RENAME_TO_FREE || what == WIN_ADD_NAME) && !other)) {
		DWORD code = GetLastError();
		free(wide);
		SetLastError(code);
		return own_failure();
	}
	switch (what) {
	case WIN_MAKE_FOLDER: ok = CreateDirectoryW(wide, NULL); break;
	case WIN_MAKE_OWN_FOLDER: ok = make_own_folder(wide); break;
	case WIN_REMOVE_FOLDER: ok = RemoveDirectoryW(wide); break;
	case WIN_REMOVE: {
		ok = DeleteFileW(wide);
		// A link to a folder is removed as one, and a file that can't be written can be removed on every other system.
		DWORD code = GetLastError(), kind = ok ? 0 : GetFileAttributesW(wide);
		SetLastError(code);
		if (!ok && code == ERROR_ACCESS_DENIED && kind != INVALID_FILE_ATTRIBUTES) {
			if ((kind & FILE_ATTRIBUTE_DIRECTORY) && (kind & FILE_ATTRIBUTE_REPARSE_POINT))
				ok = RemoveDirectoryW(wide);
			else if (!(kind & FILE_ATTRIBUTE_DIRECTORY) && (kind & FILE_ATTRIBUTE_READONLY) && freeze(wide, false) && !(ok = DeleteFileW(wide)))
				freeze(wide, true);
		}
		break;
	}
	case WIN_RENAME: ok = MoveFileExW(other, wide, MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH); break;
	case WIN_RENAME_TO_FREE: ok = MoveFileExW(other, wide, MOVEFILE_WRITE_THROUGH); break;
	case WIN_ADD_NAME: ok = CreateHardLinkW(wide, other, NULL); break;
	case WIN_LINK_TO: ok = make_link(from, wide); break;
	case WIN_REMOVE_NOTE: ok = DeleteFileW(wide); break;
	case WIN_FREEZE: ok = freeze(wide, true); break;
	case WIN_THAW: ok = freeze(wide, false); break;
	default: SetLastError(ERROR_INVALID_PARAMETER);
	}
	int result = ok ? 0 : own_failure();
	free(wide);
	free(other);
	return result;
}

// Not in the headers for programs: https://learn.microsoft.com/en-us/windows-hardware/drivers/ddi/ntifs/ns-ntifs-_reparse_data_buffer
typedef struct {
	ULONG tag;
	USHORT length, reserved, substitute_at, substitute_length, print_at, print_length;
	// A symbolic link has flags before the names, and a mount point doesn't.
	WCHAR names[1];
} link_data;

GIVEN int win_can_write(const char *path)
{
	wchar_t *wide = own_path(path);
	if (!wide)
		return 0;
	// FILE_WRITE_DATA is, of a folder, to add files to it.
	HANDLE handle = CreateFileW(wide, FILE_WRITE_DATA, ALL_SHARED, NULL, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, NULL);
	DWORD code = GetLastError();
	free(wide);
	if (handle == INVALID_HANDLE_VALUE)
		return code == ERROR_SHARING_VIOLATION || code == ERROR_LOCK_VIOLATION;
	CloseHandle(handle);
	return 1;
}

GIVEN int win_read_link(const char *path, unsigned char *room, size_t size)
{
	wchar_t *wide = own_path(path);
	if (!wide)
		return own_failure();
	HANDLE handle = open_to_look(wide, 0, false);
	DWORD code = GetLastError(), count;
	free(wide);
	SetLastError(code);
	if (handle == INVALID_HANDLE_VALUE)
		return own_failure();
	union { link_data data; unsigned char room[MAXIMUM_REPARSE_DATA_BUFFER_SIZE]; } found;
	BOOL ok = DeviceIoControl(handle, FSCTL_GET_REPARSE_POINT, NULL, 0, &found, sizeof found, &count, NULL);
	code = GetLastError();
	CloseHandle(handle);
	SetLastError(code);
	if (!ok)
		return own_failure();
	if (found.data.tag != IO_REPARSE_TAG_SYMLINK && found.data.tag != IO_REPARSE_TAG_MOUNT_POINT)
		return -(int)ERROR_NOT_A_REPARSE_POINT;
	const WCHAR *names = found.data.names + (found.data.tag == IO_REPARSE_TAG_SYMLINK ? 2 : 0);
	return own_give(own_text(names + found.data.print_at / 2, found.data.print_length / 2), room, size);
}

GIVEN int win_real_path(const char *path, unsigned char *room, size_t size)
{
	wchar_t *wide = own_path(path), found[32768];
	if (!wide)
		return own_failure();
	if (!*wide) {
		free(wide);
		return own_give(_strdup("/"), room, size);
	}
	HANDLE handle = open_to_look(wide, 0, true);
	DWORD code = GetLastError();
	free(wide);
	SetLastError(code);
	if (handle == INVALID_HANDLE_VALUE)
		return own_failure();
	DWORD length = GetFinalPathNameByHandleW(handle, found, 32768, FILE_NAME_NORMALIZED | VOLUME_NAME_DOS);
	code = GetLastError();
	CloseHandle(handle);
	SetLastError(code);
	return length && length < 32768 ? own_give(own_path_back(found), room, size) : own_failure();
}
