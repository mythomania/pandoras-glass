// What programs.c and locked.c share.
struct win_container {
	int users;
	wchar_t *name;
	PSID sid;
	SID_AND_ATTRIBUTES rights[2];
	unsigned char room[2][SECURITY_MAX_SID_SIZE];
	DWORD count;
	wchar_t **paths;
	int path_count;
	HANDLE note;
};

struct win_program {
	own_doing ending;
	int users;
	HANDLE process, job, wait;
	DWORD id;
	win_stream *streams[3];
	// Only of one that win_start_locked started.
	const unsigned char *place;
	size_t place_size;
};

// Has its name and its rights. Also makes a folder and entries in the registry: without them CreateProcess fails with ERROR_FILE_NOT_FOUND. Lets go of it if it fails.
win_container *own_new_container(win_container *container, const char *notes);
DWORD own_change_access(const wchar_t *path, PSID sid, ACCESS_MODE mode, DWORD rights);
// Ours can be waited for in the port, and theirs is like any other pipe. both_ways: theirs reads and writes.
bool own_new_pipe(bool is_input, bool is_for_us, bool both_ways, HANDLE *ours, HANDLE *theirs);
bool own_is_shut_in(HANDLE process);
const wchar_t *own_plain(const wchar_t *path);
// It hasn't run yet. What was to be in a container and isn't never does. Else it's in its job, and goes on. Returns a code of GetLastError, or 0.
DWORD own_let_run(win_program *program, PROCESS_INFORMATION *made, bool is_to_be_shut_in);
