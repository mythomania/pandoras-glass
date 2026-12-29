// "Open with" of Windows, for this user alone. https://learn.microsoft.com/en-us/windows/win32/shell/app-registration ("Applications" subkeys)
#include "own.h"
#include <shlobj.h>
#include <stdio.h>

#define AT L"Software\\Classes\\Applications\\"

// The key of a program by the name of its file, and the command that opens a file with it.
static bool read_program(const char *program, wchar_t *key, wchar_t *command)
{
	wchar_t *path = own_path(program);
	const wchar_t *plain = path && !wcsncmp(path, L"\\\\?\\", 4) ? path + 4 : path, *name = plain ? wcsrchr(plain, L'\\') : NULL;
	bool is_one = name && name[1] && swprintf(key, MAX_PATH, AT L"%ls", name + 1) > 0 && swprintf(command, MAX_PATH * 2, L"\"%ls\" \"%%1\"", plain) > 0;
	free(path);
	return is_one;
}

GIVEN int win_is_open_with(const char *program)
{
	wchar_t key[MAX_PATH], wanted[MAX_PATH * 2], command[MAX_PATH * 2];
	DWORD size = sizeof command;
	if (!read_program(program, key, wanted) || wcslen(key) + 20 > MAX_PATH)
		return 0;
	wcscat(key, L"\\shell\\open\\command");
	return !RegGetValueW(HKEY_CURRENT_USER, key, NULL, RRF_RT_REG_SZ, NULL, command, &size) && !wcscmp(command, wanted);
}

static LSTATUS put(const wchar_t *key, const wchar_t *below, const wchar_t *name, const wchar_t *text)
{
	wchar_t full[MAX_PATH * 2];
	if (swprintf(full, MAX_PATH * 2, L"%ls%ls", key, below) < 0)
		return ERROR_FILENAME_EXCED_RANGE;
	return RegSetKeyValueW(HKEY_CURRENT_USER, full, name, REG_SZ, text, (DWORD)((wcslen(text) + 1) * sizeof *text));
}

GIVEN int win_open_with(const char *program, const char *title, const char *endings, int is_on)
{
	wchar_t key[MAX_PATH], command[MAX_PATH * 2];
	if (!read_program(program, key, command))
		return -(int)ERROR_FILENAME_EXCED_RANGE;
	LSTATUS code = RegDeleteTreeW(HKEY_CURRENT_USER, key);
	if (code == ERROR_FILE_NOT_FOUND)
		code = 0;
	if (is_on && !code) {
		wchar_t *shown = own_wide(title, -1), *all = own_wide(endings, -1), *rest = NULL;
		code = shown && all ? put(key, L"", L"FriendlyAppName", shown) : ERROR_NOT_ENOUGH_MEMORY;
		for (wchar_t *one = all ? wcstok(all, L" ", &rest) : NULL; one && !code; one = wcstok(NULL, L" ", &rest)) {
			wchar_t ending[64];
			if (swprintf(ending, 64, L".%ls", one) > 0)
				code = put(key, L"\\SupportedTypes", ending, L"");
		}
		// Last, as this is what says whether it's there.
		if (!code)
			code = put(key, L"\\shell\\open\\command", NULL, command);
		free(shown);
		free(all);
	}
	SHChangeNotify(SHCNE_ASSOCCHANGED, SHCNF_IDLIST, NULL, NULL);
	return -(int)code;
}
