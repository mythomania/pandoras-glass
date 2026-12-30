// The inside of a process that is shut in, on Windows. shut.h says what each does.
#define WIN32_LEAN_AND_MEAN
#define _WIN32_WINNT 0x0A00
#include <windows.h>
#include <string.h>
#include "shut.h"

#define GIVEN __declspec(dllexport)

static int failure(void)
{
	DWORD code = GetLastError();
	return code ? -(int)code : -(int)ERROR_GEN_FAILURE;
}

// Where windows.sandboxed_process puts them (tools/win/locked.c): the film is what FFmpeg takes for descriptor 0.
static HANDLE film(void) { return GetStdHandle(STD_INPUT_HANDLE); }
static HANDLE talk(void) { return GetStdHandle(STD_OUTPUT_HANDLE); }
static HANDLE place(void) { return GetStdHandle(STD_ERROR_HANDLE); }

GIVEN const char *shut_version(void)
{
	return "shut-1";
}

GIVEN int shut_film_read(long long at, unsigned char *room, size_t size)
{
	OVERLAPPED where = { .Offset = (DWORD)at, .OffsetHigh = (DWORD)(at >> 32) };
	DWORD count = 0;
	LARGE_INTEGER before;
	// Reading somewhere moves the place in the file, which is that of whoever reads without saying where.
	if (!SetFilePointerEx(film(), (LARGE_INTEGER){ 0 }, &before, FILE_CURRENT))
		return failure();
	int result = ReadFile(film(), room, size > 1 << 30 ? 1 << 30 : (DWORD)size, &count, &where) || GetLastError() == ERROR_HANDLE_EOF ? (int)count : failure();
	return SetFilePointerEx(film(), before, NULL, FILE_BEGIN) ? result : failure();
}

GIVEN int shut_film_rewind(void)
{
	return SetFilePointerEx(film(), (LARGE_INTEGER){ 0 }, NULL, FILE_BEGIN) ? 0 : failure();
}

GIVEN int shut_hear(unsigned char *room, size_t size)
{
	DWORD count = 0;
	if (ReadFile(talk(), room, (DWORD)size, &count, NULL))
		return (int)count;
	return GetLastError() == ERROR_BROKEN_PIPE ? 0 : failure();
}

GIVEN int shut_say(const unsigned char *bytes, size_t length)
{
	DWORD count = 0;
	return WriteFile(talk(), bytes, (DWORD)length, &count, NULL) ? (int)count : failure();
}

GIVEN int shut_place(long long at, const unsigned char *bytes, size_t length)
{
	static unsigned char *all;
	if (!all)
		all = MapViewOfFile(place(), FILE_MAP_WRITE, 0, 0, 0);
	if (!all)
		return failure();
	// The size of it is what was agreed, and Windows fails with more. It takes memory only where something is written.
	if (at < 0 || !VirtualAlloc(all + at, length ? length : 1, MEM_COMMIT, PAGE_READWRITE))
		return at < 0 ? -(int)ERROR_INVALID_PARAMETER : failure();
	memcpy(all + at, bytes, length);
	return 0;
}

GIVEN double shut_now_ms(void)
{
	LARGE_INTEGER now, second;
	QueryPerformanceCounter(&now);
	QueryPerformanceFrequency(&second);
	return (double)now.QuadPart * 1000 / (double)second.QuadPart;
}

static DWORD about_token(TOKEN_INFORMATION_CLASS what)
{
	union { DWORD number; TOKEN_GROUPS groups; unsigned char room[1024]; } found = { 0 };
	DWORD size = 0;
	HANDLE token;
	if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token))
		return 0;
	BOOL ok = GetTokenInformation(token, what, &found, sizeof found, &size);
	CloseHandle(token);
	return ok ? found.number : what == TokenCapabilities ? 1000 : 0;
}

GIVEN int shut_lock(void)
{
	if (!about_token(TokenIsAppContainer))
		return SHUT_NO_CONTAINER;
	// One is ours, for the files of this program (tools/win/locked.c).
	if (about_token(TokenCapabilities) > 1)
		return SHUT_HAS_NETWORK;
	JOBOBJECT_EXTENDED_LIMIT_INFORMATION job = { 0 };
	const DWORD wanted = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE | JOB_OBJECT_LIMIT_ACTIVE_PROCESS | JOB_OBJECT_LIMIT_PROCESS_MEMORY;
	if (!QueryInformationJobObject(NULL, JobObjectExtendedLimitInformation, &job, sizeof job, NULL) || (job.BasicLimitInformation.LimitFlags & wanted) != wanted || job.BasicLimitInformation.ActiveProcessLimit != 1)
		return SHUT_NO_JOB;
	PROCESS_MITIGATION_CHILD_PROCESS_POLICY children = { 0 };
	if (!GetProcessMitigationPolicy(GetCurrentProcess(), ProcessChildProcessPolicy, &children, sizeof children) || !children.NoChildProcessCreation)
		return SHUT_HAS_CHILDREN;
	PROCESS_MITIGATION_SYSTEM_CALL_DISABLE_POLICY windows = { 0 };
	if (!GetProcessMitigationPolicy(GetCurrentProcess(), ProcessSystemCallDisablePolicy, &windows, sizeof windows) || !windows.DisallowWin32kSystemCalls)
		return SHUT_HAS_WINDOWS;
	// Only signed by Microsoft from now on, so nothing that somebody has put somewhere.
	PROCESS_MITIGATION_BINARY_SIGNATURE_POLICY libraries = { .MicrosoftSignedOnly = 1 };
	SetProcessMitigationPolicy(ProcessSignaturePolicy, &libraries, sizeof libraries);
	PROCESS_MITIGATION_DYNAMIC_CODE_POLICY code = { .ProhibitDynamicCode = 1 };
	if (!SetProcessMitigationPolicy(ProcessDynamicCodePolicy, &code, sizeof code))
		return SHUT_HAS_CODE;
	return SHUT_ALL;
}
