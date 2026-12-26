// Programs, and what shuts them in. win.h says what each does.
#include "own.h"
#include "streams.h"
#include <aclapi.h>
#include <sddl.h>
#include <stdio.h>
#include <userenv.h>
#include "programs.h"

// Containers --------------------------------------------------------------------------------------

// https://learn.microsoft.com/en-us/windows/win32/secauthz/appcontainer-isolation
// What is written down about each container, as a crash leaves it on the computer: the paths in whose access lists it is, UTF-16, a zero after each. The file has the name of the container, and nobody else can open it while its program runs.
static bool begin_note(win_container *container, const char *notes)
{
	if (!*notes || !container->name)
		return true;
	wchar_t *folder = own_path(notes), *path = NULL;
	size_t size = folder ? wcslen(folder) + wcslen(container->name) + 2 : 0;
	if (folder && (path = malloc(size * sizeof *path)))
		swprintf(path, size, L"%ls\\%ls", folder, container->name);
	free(folder);
	HANDLE note = path ? CreateFileW(path, GENERIC_WRITE | DELETE, 0, NULL, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, NULL) : INVALID_HANDLE_VALUE;
	DWORD code = GetLastError();
	free(path);
	if (note != INVALID_HANDLE_VALUE)
		container->note = note;
	SetLastError(code);
	return container->note != NULL;
}

static void end_note(HANDLE note)
{
	FILE_DISPOSITION_INFO gone = { TRUE };
	SetFileInformationByHandle(note, FileDispositionInfo, &gone, sizeof gone);
	CloseHandle(note);
}

static bool is_name(const wchar_t *name)
{
	size_t length = wcslen(name);
	if (wcsncmp(name, L"everything.", 11) || length < 43)
		return false;
	const wchar_t *random = name + length - 32;
	return wcsspn(random, L"0123456789abcdef") == 32 && (random == name + 11 || (length == 49 && !wcsncmp(name + 11, L"reads.", 6)));
}

GIVEN int win_clear_shut(const char *path)
{
	wchar_t *wide = own_path(path);
	if (!wide)
		return own_failure();
	const wchar_t *name = wcsrchr(wide, L'\\') ? wcsrchr(wide, L'\\') + 1 : wide;
	PSID sid = NULL;
	wchar_t *paths = NULL;
	DWORD size = 0, got = 0, code = is_name(name) ? 0 : ERROR_INVALID_NAME;
	HANDLE note = code ? INVALID_HANDLE_VALUE : CreateFileW(wide, GENERIC_READ | DELETE, 0, NULL, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, NULL);
	if (!code && note == INVALID_HANDLE_VALUE)
		code = GetLastError();
	if (!code) {
		size = GetFileSize(note, NULL);
		if (size > 1 << 20 || !(paths = calloc(size / sizeof *paths + 1, sizeof *paths)) || !ReadFile(note, paths, size / sizeof *paths * sizeof *paths, &got, NULL))
			code = ERROR_INVALID_DATA;
	}
	if (!code && FAILED(DeriveAppContainerSidFromAppContainerName(name, &sid)))
		code = ERROR_NOT_SUPPORTED;
	if (!code) {
		// The last one may be cut off, and then it was never given.
		for (wchar_t *at = paths, *end = paths + got / sizeof *paths; at < end && at + wcslen(at) < end; at += wcslen(at) + 1)
			own_change_access(at, sid, REVOKE_ACCESS, 0);
		if (FAILED(DeleteAppContainerProfile(name)))
			code = ERROR_CANNOT_MAKE;
		else
			end_note(note);
	}
	if (code && note != INVALID_HANDLE_VALUE)
		CloseHandle(note);
	if (sid)
		FreeSid(sid);
	free(paths);
	free(wide);
	return -(int)code;
}

GIVEN win_container *win_shut(const char *name, int has_network, const char *notes)
{
	win_container *container = calloc(1, sizeof *container);
	if (!container)
		return own_nothing(ERROR_NOT_ENOUGH_MEMORY);
	container->name = own_wide(name, -1);
	WELL_KNOWN_SID_TYPE wanted[2] = { WinCapabilityInternetClientSid, WinCapabilityPrivateNetworkClientServerSid };
	for (int at = 0; has_network && at < 2; at++) {
		DWORD size = SECURITY_MAX_SID_SIZE;
		if (CreateWellKnownSid(wanted[at], NULL, container->room[at], &size)) {
			container->rights[container->count].Sid = container->room[at];
			container->rights[container->count++].Attributes = SE_GROUP_ENABLED;
		}
	}
	return own_new_container(container, notes);
}

win_container *own_new_container(win_container *container, const char *notes)
{
	if (!begin_note(container, notes)) {
		DWORD code = GetLastError();
		free(container->name);
		free(container);
		return own_nothing(code);
	}
	HRESULT result = container->name ? CreateAppContainerProfile(container->name, container->name, container->name, container->count ? container->rights : NULL, container->count, &container->sid)
		: E_INVALIDARG;
	if (FAILED(result) || !container->sid) {
		if (container->note)
			end_note(container->note);
		free(container->name);
		free(container);
		return own_nothing(FAILED(result) && HRESULT_FACILITY(result) == FACILITY_WIN32 ? (DWORD)HRESULT_CODE(result) : ERROR_NOT_SUPPORTED);
	}
	return container;
}

DWORD own_change_access(const wchar_t *path, PSID sid, ACCESS_MODE mode, DWORD rights)
{
	PACL old = NULL, new = NULL;
	PSECURITY_DESCRIPTOR about = NULL;
	EXPLICIT_ACCESSW entry = { .grfAccessPermissions = rights, .grfAccessMode = mode, .grfInheritance = SUB_CONTAINERS_AND_OBJECTS_INHERIT,
		.Trustee = { .TrusteeForm = TRUSTEE_IS_SID, .TrusteeType = TRUSTEE_IS_GROUP, .ptstrName = (LPWSTR)sid } };
	DWORD code = GetNamedSecurityInfoW(path, SE_FILE_OBJECT, DACL_SECURITY_INFORMATION, NULL, NULL, &old, NULL, &about);
	if (!code)
		code = SetEntriesInAclW(1, &entry, old, &new);
	if (!code)
		code = SetNamedSecurityInfoW((LPWSTR)path, SE_FILE_OBJECT, DACL_SECURITY_INFORMATION, NULL, NULL, new, NULL);
	LocalFree(new);
	LocalFree(about);
	return code;
}

GIVEN int win_let_at(win_container *container, const char *path, int can_write)
{
	wchar_t *wide = own_path(path);
	if (!wide)
		return own_failure();
	wchar_t **more = realloc(container->paths, (size_t)(container->path_count + 1) * sizeof *more);
	if (!more) {
		free(wide);
		return -(int)ERROR_NOT_ENOUGH_MEMORY;
	}
	container->paths = more;
	DWORD length = (DWORD)((wcslen(wide) + 1) * sizeof *wide), written;
	// Before it's given, or a crash in between would leave it there for good.
	if (container->note && (!WriteFile(container->note, wide, length, &written, NULL) || !FlushFileBuffers(container->note))) {
		DWORD failed = GetLastError();
		free(wide);
		return -(int)failed;
	}
	DWORD code = own_change_access(wide, container->sid, GRANT_ACCESS, can_write ? GENERIC_READ | GENERIC_WRITE | GENERIC_EXECUTE | DELETE : GENERIC_READ | GENERIC_EXECUTE);
	if (code) {
		free(wide);
		return -(int)code;
	}
	container->paths[container->path_count++] = wide;
	return 0;
}

GIVEN void win_unshut(win_container *container)
{
	for (int at = 0; at < container->path_count; at++) {
		own_change_access(container->paths[at], container->sid, REVOKE_ACCESS, 0);
		free(container->paths[at]);
	}
	free(container->paths);
	DeleteAppContainerProfile(container->name);
	if (container->note)
		end_note(container->note);
	FreeSid(container->sid);
	free(container->name);
	free(container);
}

// Programs ----------------------------------------------------------------------------------------

static void let_go(win_program *program)
{
	if (--program->users)
		return;
	CloseHandle(program->process);
	CloseHandle(program->job);
	if (program->place)
		UnmapViewOfFile(program->place);
	free(program);
}
static void free_ending(own_doing *doing) { let_go(CONTAINING_RECORD(doing, win_program, ending)); }

static void CALLBACK has_ended(void *given, BOOLEAN timed_out)
{
	(void)timed_out;
	own_wake(given);
}

// A pipe of CreatePipe can't be waited for in the port.
bool own_new_pipe(bool is_input, bool is_for_us, bool both_ways, HANDLE *ours, HANDLE *theirs)
{
	static LONG count;
	wchar_t name[80];
	unsigned long long secret = 0;
	win_random((unsigned char *)&secret, sizeof secret);
	swprintf(name, 80, L"\\\\.\\pipe\\win-%lu-%ld-%016llx", GetCurrentProcessId(), InterlockedIncrement(&count), secret);
	SECURITY_ATTRIBUTES inherited = { sizeof inherited, NULL, TRUE };
	*ours = CreateNamedPipeW(name, (both_ways ? PIPE_ACCESS_DUPLEX : is_input ? PIPE_ACCESS_OUTBOUND : PIPE_ACCESS_INBOUND) | FILE_FLAG_OVERLAPPED | FILE_FLAG_FIRST_PIPE_INSTANCE,
		PIPE_TYPE_BYTE | PIPE_REJECT_REMOTE_CLIENTS, 1, 65536, 65536, 0, NULL);
	if (*ours == INVALID_HANDLE_VALUE) {
		*ours = NULL;
		return false;
	}
	*theirs = CreateFileW(name, both_ways ? GENERIC_READ | GENERIC_WRITE : is_input ? GENERIC_READ : GENERIC_WRITE | FILE_READ_ATTRIBUTES, 0, &inherited, OPEN_EXISTING, is_for_us ? FILE_FLAG_OVERLAPPED : 0, NULL);
	if (*theirs != INVALID_HANDLE_VALUE)
		return true;
	*theirs = NULL;
	return false;
}

bool own_is_shut_in(HANDLE process)
{
	HANDLE token;
	DWORD is_in = 0, size;
	if (!OpenProcessToken(process, TOKEN_QUERY, &token))
		return false;
	bool knows = GetTokenInformation(token, TokenIsAppContainer, &is_in, sizeof is_in, &size);
	CloseHandle(token);
	return knows && is_in;
}

// Many programs, and CreateProcess for the folder, can't do with \\?\. So it's only left where the path would be too long without.
const wchar_t *own_plain(const wchar_t *path)
{
	return !wcsncmp(path, L"\\\\?\\", 4) && wcsncmp(path + 4, L"UNC", 3) && wcslen(path) < MAX_PATH ? path + 4 : path;
}

DWORD own_let_run(win_program *program, PROCESS_INFORMATION *made, bool is_to_be_shut_in)
{
	program->process = made->hProcess;
	program->id = made->dwProcessId;
	bool is_as_asked = !is_to_be_shut_in || own_is_shut_in(made->hProcess);
	DWORD code = is_as_asked ? 0 : ERROR_ACCESS_DISABLED_BY_POLICY;
	if (!code && !AssignProcessToJobObject(program->job, made->hProcess))
		code = GetLastError();
	if (code) {
		TerminateProcess(made->hProcess, 1);
	} else {
		program->users = 1;
		program->ending.free = free_ending;
		program->ending.is_pending = true;
		own_get_port();
		RegisterWaitForSingleObject(&program->wait, made->hProcess, has_ended, &program->ending, INFINITE, WT_EXECUTEONLYONCE);
		ResumeThread(made->hThread);
	}
	CloseHandle(made->hThread);
	return code;
}

GIVEN win_program *win_start(const char *path, const char *line, const char *directory, const unsigned char *environment, size_t length, win_container *container, double most_bytes, int pipes)
{
	wchar_t *file = own_path(path), *words = own_wide(line, -1), *folder = own_path(directory);
	wchar_t *variables = length ? own_wide((const char *)environment, (int)length) : NULL;
	win_program *program = calloc(1, sizeof *program);
	HANDLE ours[3] = { 0 }, theirs[3] = { 0 }, given[4], nowhere = NULL;
	char room[256];
	SIZE_T size = sizeof room;
	LPPROC_THREAD_ATTRIBUTE_LIST list = (LPPROC_THREAD_ATTRIBUTE_LIST)room;
	PROCESS_INFORMATION made = { 0 };
	SECURITY_ATTRIBUTES inherited = { sizeof inherited, NULL, TRUE };
	DWORD code = ERROR_NOT_ENOUGH_MEMORY, count = 3;
	bool has_list = false;
	if (!file || !words || !folder || (length && !variables) || !program) {
		code = GetLastError();
		goto failed;
	}
	program->job = CreateJobObjectW(NULL, NULL);
	JOBOBJECT_EXTENDED_LIMIT_INFORMATION limits = { .BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE | JOB_OBJECT_LIMIT_DIE_ON_UNHANDLED_EXCEPTION };
	if (most_bytes > 0) {
		limits.BasicLimitInformation.LimitFlags |= JOB_OBJECT_LIMIT_JOB_MEMORY;
		limits.JobMemoryLimit = (SIZE_T)most_bytes;
	}
	// An AppContainer alone can still list the windows of others.
	JOBOBJECT_BASIC_UI_RESTRICTIONS seen = { JOB_OBJECT_UILIMIT_HANDLES | JOB_OBJECT_UILIMIT_READCLIPBOARD | JOB_OBJECT_UILIMIT_WRITECLIPBOARD | JOB_OBJECT_UILIMIT_SYSTEMPARAMETERS
		| JOB_OBJECT_UILIMIT_DISPLAYSETTINGS | JOB_OBJECT_UILIMIT_GLOBALATOMS | JOB_OBJECT_UILIMIT_DESKTOP | JOB_OBJECT_UILIMIT_EXITWINDOWS };
	if (!program->job || !SetInformationJobObject(program->job, JobObjectExtendedLimitInformation, &limits, sizeof limits)
			|| (container && !SetInformationJobObject(program->job, JobObjectBasicUIRestrictions, &seen, sizeof seen))
			|| !own_new_pipe(true, pipes == WIN_PIPES_FOR_US, false, &ours[0], &theirs[0]) || !own_new_pipe(false, pipes == WIN_PIPES_FOR_US, false, &ours[1], &theirs[1]) || !own_new_pipe(false, false, false, &ours[2], &theirs[2])) {
		code = GetLastError();
		goto failed;
	}
	STARTUPINFOEXW start = { .StartupInfo = { .cb = sizeof start, .dwFlags = STARTF_USESTDHANDLES, .hStdInput = theirs[0], .hStdOutput = theirs[1], .hStdError = theirs[2] } };
	memcpy(given, theirs, sizeof theirs);
	// How C's own library hands descriptors on, also those above 2: their number, a byte about each, and their handles.
	unsigned char descriptors[sizeof(int) + 5 + 5 * sizeof(HANDLE)] = { 5 };
	if (pipes == WIN_PIPES_3_AND_4) {
		nowhere = CreateFileW(L"NUL", GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, &inherited, OPEN_EXISTING, 0, NULL);
		if (nowhere == INVALID_HANDLE_VALUE) {
			nowhere = NULL;
			code = GetLastError();
			goto failed;
		}
		given[count++] = nowhere;
		HANDLE all[5] = { nowhere, nowhere, theirs[2], theirs[0], theirs[1] };
		enum { IS_OPEN = 1, IS_PIPE = 8, IS_DEVICE = 64 };
		const unsigned char kinds[5] = { IS_OPEN | IS_DEVICE, IS_OPEN | IS_DEVICE, IS_OPEN | IS_PIPE, IS_OPEN | IS_PIPE, IS_OPEN | IS_PIPE };
		memcpy(descriptors + sizeof(int), kinds, 5);
		memcpy(descriptors + sizeof(int) + 5, all, sizeof all);
		start.StartupInfo.hStdInput = start.StartupInfo.hStdOutput = nowhere;
		start.StartupInfo.cbReserved2 = sizeof descriptors;
		start.StartupInfo.lpReserved2 = descriptors;
	}
	SECURITY_CAPABILITIES rights = { 0 };
	if (container)
		rights = (SECURITY_CAPABILITIES){ .AppContainerSid = container->sid, .Capabilities = container->count ? container->rights : NULL, .CapabilityCount = container->count };
	// Only these are inherited, whatever else this process has open.
	has_list = InitializeProcThreadAttributeList(list, 2, 0, &size);
	if (!has_list || !UpdateProcThreadAttribute(list, 0, PROC_THREAD_ATTRIBUTE_HANDLE_LIST, given, count * sizeof *given, NULL, NULL)
			|| (container && !UpdateProcThreadAttribute(list, 0, PROC_THREAD_ATTRIBUTE_SECURITY_CAPABILITIES, &rights, sizeof rights, NULL, NULL))) {
		code = GetLastError();
		goto failed;
	}
	start.lpAttributeList = list;
	if (!CreateProcessW(own_plain(file), words, NULL, NULL, TRUE, CREATE_SUSPENDED | CREATE_NO_WINDOW | CREATE_UNICODE_ENVIRONMENT | EXTENDED_STARTUPINFO_PRESENT, variables,
			own_plain(folder), &start.StartupInfo, &made)) {
		code = GetLastError();
		goto failed;
	}
	code = own_let_run(program, &made, container != NULL);
	if (code)
		goto failed;
	for (int at = 0; at < 3; at++) {
		program->streams[at] = own_pipe(ours[at], at > 0);
		CloseHandle(theirs[at]);
	}
	if (nowhere)
		CloseHandle(nowhere);
	DeleteProcThreadAttributeList(list);
	free(file), free(words), free(folder), free(variables);
	return program;
failed:
	for (int at = 0; at < 3; at++) {
		if (ours[at])
			CloseHandle(ours[at]);
		if (theirs[at])
			CloseHandle(theirs[at]);
	}
	if (nowhere)
		CloseHandle(nowhere);
	if (has_list)
		DeleteProcThreadAttributeList(list);
	if (program && program->process)
		CloseHandle(program->process);
	if (program && program->job)
		CloseHandle(program->job);
	free(file), free(words), free(folder), free(variables), free(program);
	return own_nothing(code);
}

GIVEN win_stream *win_program_stream(win_program *program, int which)
{
	win_stream *stream = which >= 0 && which < 3 ? program->streams[which] : NULL;
	if (!stream)
		return own_nothing(ERROR_INVALID_PARAMETER);
	program->streams[which] = NULL;
	return stream;
}

GIVEN win_stream *win_parent(int which)
{
	HANDLE handle = GetStdHandle(which ? STD_OUTPUT_HANDLE : STD_INPUT_HANDLE);
	if (!handle || handle == INVALID_HANDLE_VALUE || GetFileType(handle) != FILE_TYPE_PIPE)
		return own_nothing(ERROR_INVALID_HANDLE);
	return own_pipe(handle, !which);
}

GIVEN int win_program_id(win_program *program)
{
	return (int)program->id;
}

GIVEN long long win_program_result(win_program *program)
{
	DWORD code;
	if (program->ending.is_pending || !GetExitCodeProcess(program->process, &code))
		return -1;
	return code;
}

static BOOL CALLBACK ask_window(HWND window, LPARAM given)
{
	DWORD *about = (DWORD *)given, id;
	GetWindowThreadProcessId(window, &id);
	if (id == about[0] && IsWindowVisible(window) && PostMessageW(window, WM_CLOSE, 0, 0))
		about[1]++;
	return TRUE;
}

GIVEN int win_ask_to_end(win_program *program)
{
	DWORD about[2] = { program->id, 0 };
	EnumWindows(ask_window, (LPARAM)about);
	return about[1] > 0;
}

GIVEN void win_end(win_program *program)
{
	TerminateJobObject(program->job, 1);
}

GIVEN void win_program_close(win_program *program)
{
	for (int at = 0; at < 3; at++)
		if (program->streams[at])
			win_stream_close(program->streams[at]);
	TerminateJobObject(program->job, 1);
	// Waits until has_ended isn't running any more. If it never came, nothing will say so in the port.
	if (program->wait)
		UnregisterWaitEx(program->wait, INVALID_HANDLE_VALUE);
	program->wait = NULL;
	own_give_up(NULL, &program->ending);
}
