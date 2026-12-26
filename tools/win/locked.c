// Processes of our own that read what strangers made: shut in further than programs of others can be, as they need nothing but what they are handed. win.h says what each
// does, and docs/windows.md why it's these.
#include "own.h"
#include "streams.h"
#include <aclapi.h>
#include <shlobj.h>
#include <userenv.h>
#include "programs.h"

// So that one right in the access list of this program's folder does for all of them, and each still is a container of its own.
static bool find_ours(unsigned char *room)
{
	BOOL (WINAPI *derive)(LPCWSTR, PSID **, DWORD *, PSID **, DWORD *) = (void *)GetProcAddress(GetModuleHandleW(L"kernelbase.dll"), "DeriveCapabilitySidsFromName");
	PSID *groups = NULL, *sids = NULL;
	DWORD group_count = 0, count = 0;
	if (!derive || !derive(L"everythingProgramFiles", &groups, &group_count, &sids, &count))
		return false;
	bool found = count == 1 && CopySid(SECURITY_MAX_SID_SIZE, room, sids[0]);
	for (DWORD at = 0; at < group_count; at++)
		LocalFree(groups[at]);
	for (DWORD at = 0; at < count; at++)
		LocalFree(sids[at]);
	LocalFree(groups);
	LocalFree(sids);
	return found;
}

GIVEN win_container *win_shut_tight(const char *name, const char *notes)
{
	win_container *container = calloc(1, sizeof *container);
	if (!container)
		return own_nothing(ERROR_NOT_ENOUGH_MEMORY);
	if (find_ours(container->room[0])) {
		container->rights[0] = (SID_AND_ATTRIBUTES){ container->room[0], SE_GROUP_ENABLED };
		container->count = 1;
	}
	container->name = own_wide(name, -1);
	return own_new_container(container, notes);
}

GIVEN int win_let_ours_read(const char *path)
{
	unsigned char ours[SECURITY_MAX_SID_SIZE];
	if (!find_ours(ours))
		return -(int)ERROR_NOT_SUPPORTED;
	wchar_t *wide = own_path(path);
	if (!wide)
		return own_failure();
	PACL list = NULL;
	PSECURITY_DESCRIPTOR about = NULL;
	DWORD code = GetNamedSecurityInfoW(wide, SE_FILE_OBJECT, DACL_SECURITY_INFORMATION, NULL, NULL, &list, NULL, &about);
	bool is_there = false;
	for (DWORD at = 0; !code && list && at < list->AceCount; at++) {
		ACCESS_ALLOWED_ACE *entry;
		if (GetAce(list, at, (void **)&entry) && entry->Header.AceType == ACCESS_ALLOWED_ACE_TYPE && EqualSid(&entry->SidStart, ours))
			is_there = true;
	}
	LocalFree(about);
	if (!code && !is_there)
		code = own_change_access(wide, ours, GRANT_ACCESS, GENERIC_READ | GENERIC_EXECUTE);
	free(wide);
	return -(int)code;
}

static HANDLE inherited(HANDLE handle, DWORD access)
{
	HANDLE own = NULL;
	DuplicateHandle(GetCurrentProcess(), handle, GetCurrentProcess(), &own, access, TRUE, access ? 0 : DUPLICATE_SAME_ACCESS);
	return own;
}

GIVEN win_program *win_start_locked(const char *path, const char *line, const char *directory, win_container *container, win_file *film, double most_bytes, double place_bytes)
{
	wchar_t *file = own_path(path), *words = own_wide(line, -1), *folder = own_path(directory), *data = NULL;
	win_program *program = calloc(1, sizeof *program);
	HANDLE talk = NULL, given[3] = { 0 }, memory = NULL;
	LPPROC_THREAD_ATTRIBUTE_LIST list = NULL;
	SIZE_T size = 0;
	PROCESS_INFORMATION made = { 0 };
	SECURITY_ATTRIBUTES handed = { sizeof handed, NULL, TRUE };
	DWORD code = ERROR_NOT_ENOUGH_MEMORY;
	wchar_t root[MAX_PATH] = { 0 }, variables[3 * MAX_PATH] = { 0 };
	bool has_list = false;
	if (!file || !words || !folder || !program || FAILED(SHGetKnownFolderPath(&FOLDERID_LocalAppData, 0, NULL, &data)))
		goto failed;

	// Its own place in the file, whoever else reads it.
	given[0] = film ? ReOpenFile(own_handle_of(film), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, 0) : CreateFileW(L"NUL", GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, &handed, OPEN_EXISTING, 0, NULL);
	if (given[0] == INVALID_HANDLE_VALUE || !SetHandleInformation(given[0], HANDLE_FLAG_INHERIT, HANDLE_FLAG_INHERIT)) {
		code = GetLastError();
		if (given[0] == INVALID_HANDLE_VALUE)
			given[0] = NULL;
		goto failed;
	}
	// Memory is only taken for what is written, and more than this can't be.
	unsigned long long most = (unsigned long long)place_bytes;
	memory = CreateFileMappingW(INVALID_HANDLE_VALUE, NULL, PAGE_READWRITE | SEC_RESERVE, (DWORD)(most >> 32), (DWORD)most, NULL);
	program->place = memory ? MapViewOfFile(memory, FILE_MAP_READ, 0, 0, 0) : NULL;
	program->place_size = (size_t)most;
	given[2] = program->place ? inherited(memory, SECTION_MAP_READ | SECTION_MAP_WRITE) : NULL;
	program->job = CreateJobObjectW(NULL, NULL);
	JOBOBJECT_EXTENDED_LIMIT_INFORMATION limits = { .BasicLimitInformation = { .LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE | JOB_OBJECT_LIMIT_DIE_ON_UNHANDLED_EXCEPTION
		| JOB_OBJECT_LIMIT_ACTIVE_PROCESS | JOB_OBJECT_LIMIT_PROCESS_MEMORY, .ActiveProcessLimit = 1 }, .ProcessMemoryLimit = (SIZE_T)most_bytes };
	JOBOBJECT_BASIC_UI_RESTRICTIONS seen = { JOB_OBJECT_UILIMIT_HANDLES | JOB_OBJECT_UILIMIT_READCLIPBOARD | JOB_OBJECT_UILIMIT_WRITECLIPBOARD | JOB_OBJECT_UILIMIT_SYSTEMPARAMETERS
		| JOB_OBJECT_UILIMIT_DISPLAYSETTINGS | JOB_OBJECT_UILIMIT_GLOBALATOMS | JOB_OBJECT_UILIMIT_DESKTOP | JOB_OBJECT_UILIMIT_EXITWINDOWS };
	if (!given[2] || !program->job || !SetInformationJobObject(program->job, JobObjectExtendedLimitInformation, &limits, sizeof limits)
			|| !SetInformationJobObject(program->job, JobObjectBasicUIRestrictions, &seen, sizeof seen) || !own_new_pipe(false, false, true, &talk, &given[1])) {
		code = GetLastError();
		goto failed;
	}

	SECURITY_CAPABILITIES rights = { .AppContainerSid = container->sid, .Capabilities = container->count ? container->rights : NULL, .CapabilityCount = container->count };
	// What is open to every container isn't to this one.
	DWORD packages = PROCESS_CREATION_ALL_APPLICATION_PACKAGES_OPT_OUT, children = PROCESS_CREATION_CHILD_PROCESS_RESTRICTED;
	DWORD64 policy = PROCESS_CREATION_MITIGATION_POLICY_WIN32K_SYSTEM_CALL_DISABLE_ALWAYS_ON | PROCESS_CREATION_MITIGATION_POLICY_EXTENSION_POINT_DISABLE_ALWAYS_ON
		| PROCESS_CREATION_MITIGATION_POLICY_FONT_DISABLE_ALWAYS_ON | PROCESS_CREATION_MITIGATION_POLICY_IMAGE_LOAD_NO_REMOTE_ALWAYS_ON | PROCESS_CREATION_MITIGATION_POLICY_IMAGE_LOAD_NO_LOW_LABEL_ALWAYS_ON;
	InitializeProcThreadAttributeList(NULL, 5, 0, &size);
	list = malloc(size);
	has_list = list && InitializeProcThreadAttributeList(list, 5, 0, &size);
	if (!has_list || !UpdateProcThreadAttribute(list, 0, PROC_THREAD_ATTRIBUTE_HANDLE_LIST, given, sizeof given, NULL, NULL)
			|| !UpdateProcThreadAttribute(list, 0, PROC_THREAD_ATTRIBUTE_SECURITY_CAPABILITIES, &rights, sizeof rights, NULL, NULL)
			|| !UpdateProcThreadAttribute(list, 0, PROC_THREAD_ATTRIBUTE_ALL_APPLICATION_PACKAGES_POLICY, &packages, sizeof packages, NULL, NULL)
			|| !UpdateProcThreadAttribute(list, 0, PROC_THREAD_ATTRIBUTE_CHILD_PROCESS_POLICY, &children, sizeof children, NULL, NULL)
			|| !UpdateProcThreadAttribute(list, 0, PROC_THREAD_ATTRIBUTE_MITIGATION_POLICY, &policy, sizeof policy, NULL, NULL)) {
		code = GetLastError();
		goto failed;
	}
	// tools/shut.c takes them from there: the standard ones are the only handles that a program finds without being told.
	STARTUPINFOEXW start = { .StartupInfo = { .cb = sizeof start, .dwFlags = STARTF_USESTDHANDLES, .hStdInput = given[0], .hStdOutput = given[1], .hStdError = given[2] }, .lpAttributeList = list };
	// Nothing of this program's own environment. Without LOCALAPPDATA Windows starts no container. Sorted, as CreateProcess wants it.
	GetWindowsDirectoryW(root, MAX_PATH);
	int length = swprintf(variables, 2 * MAX_PATH, L"LOCALAPPDATA=%ls", data);
	if (length > 0)
		swprintf(variables + length + 1, 2 * MAX_PATH - length, L"SystemRoot=%ls", root);
	// Without a console, which would be another program.
	if (!CreateProcessW(own_plain(file), words, NULL, NULL, TRUE, CREATE_SUSPENDED | DETACHED_PROCESS | CREATE_UNICODE_ENVIRONMENT | EXTENDED_STARTUPINFO_PRESENT, variables, own_plain(folder), &start.StartupInfo, &made)) {
		code = GetLastError();
		goto failed;
	}
	code = own_let_run(program, &made, true);
	if (code)
		goto failed;
	program->streams[0] = own_pipe_both_ways(talk);
	for (int at = 0; at < 3; at++)
		CloseHandle(given[at]);
	CloseHandle(memory);
	DeleteProcThreadAttributeList(list);
	free(list), free(file), free(words), free(folder), CoTaskMemFree(data);
	return program;
failed:
	for (int at = 0; at < 3; at++)
		if (given[at])
			CloseHandle(given[at]);
	if (talk)
		CloseHandle(talk);
	if (memory)
		CloseHandle(memory);
	if (has_list)
		DeleteProcThreadAttributeList(list);
	if (program && program->place)
		UnmapViewOfFile(program->place);
	if (program && program->process)
		CloseHandle(program->process);
	if (program && program->job)
		CloseHandle(program->job);
	free(list), free(file), free(words), free(folder), CoTaskMemFree(data), free(program);
	return own_nothing(code);
}

GIVEN int win_place_read(win_program *program, long long at, unsigned char *room, size_t size)
{
	SIZE_T count = 0;
	if (!program->place || at < 0 || (unsigned long long)at > program->place_size || size > program->place_size - (size_t)at)
		return -(int)ERROR_INVALID_PARAMETER;
	// Where nothing was written there is no memory, and touching it would end this program. This fails instead.
	return ReadProcessMemory(GetCurrentProcess(), program->place + at, room, size, &count) && count == size ? 0 : own_failure();
}

GIVEN int win_program_spent(win_program *program, double *about)
{
	JOBOBJECT_BASIC_AND_IO_ACCOUNTING_INFORMATION found;
	if (!QueryInformationJobObject(program->job, JobObjectBasicAndIoAccountingInformation, &found, sizeof found, NULL))
		return own_failure();
	about[0] = (double)(found.BasicInfo.TotalUserTime.QuadPart + found.BasicInfo.TotalKernelTime.QuadPart) / 10000;
	about[1] = (double)found.IoInfo.ReadTransferCount;
	return 0;
}
