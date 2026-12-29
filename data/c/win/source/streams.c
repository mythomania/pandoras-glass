// Waiting, connections, pipes and what happens in folders. win.h says what each does.
//
// Everything that Windows does meanwhile is said in one port (https://learn.microsoft.com/en-us/windows/win32/fileio/i-o-completion-ports), which win_wait asks. So any
// number of things can be waited for at once. All state here is changed by the thread that calls win_wait; others only say in the port that something is done.
#include "own.h"
#include "streams.h"
#include <stdio.h>
#include <winternl.h>

HANDLE own_port;

HANDLE own_get_port(void)
{
	if (!own_port) {
		// LuaJIT lets go of its libraries before the process ends, and the threads that wake this port are still in this one then.
		HMODULE self;
		GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_PIN | GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS, (LPCWSTR)&own_port, &self);
		own_port = CreateIoCompletionPort(INVALID_HANDLE_VALUE, NULL, 0, 1);
	}
	return own_port;
}

void own_wake(own_doing *doing)
{
	PostQueuedCompletionStatus(own_port, 0, 0, doing ? &doing->overlapped : NULL);
}

void own_give_up(HANDLE handle, own_doing *doing)
{
	if (doing->is_given_up)
		return;
	doing->is_given_up = true;
	if (!doing->is_pending)
		doing->free(doing);
	else if (handle)
		CancelIoEx(handle, &doing->overlapped);
}

GIVEN int win_wait(int most_ms)
{
	OVERLAPPED_ENTRY list[64];
	ULONG count = 0;
	if (!own_get_port())
		return own_failure();
	if (!GetQueuedCompletionStatusEx(own_port, list, 64, &count, most_ms < 0 ? INFINITE : (DWORD)most_ms, FALSE))
		return GetLastError() == WAIT_TIMEOUT ? 0 : own_failure();
	for (ULONG at = 0; at < count; at++) {
		if (!list[at].lpOverlapped)
			continue;
		own_doing *doing = CONTAINING_RECORD(list[at].lpOverlapped, own_doing, overlapped);
		doing->is_pending = false;
		doing->count = list[at].dwNumberOfBytesTransferred;
		doing->code = RtlNtStatusToDosError((NTSTATUS)doing->overlapped.Internal);
		if (doing->is_given_up)
			doing->free(doing);
	}
	return 1;
}

// Streams -----------------------------------------------------------------------------------------

enum { ROOM = 65536 };

// Three things can go on for one, and it's freed once none does.
struct win_stream {
	own_doing reading, writing, connecting;
	int users;
	HANDLE handle;
	bool is_socket, can_read, can_write, is_connected, was_reading, was_writing, wants_finish, is_finished, is_ended;
	DWORD read_code, write_code;
	size_t have, at, length;
	char *host;
	int port;
	unsigned char in[ROOM], out[ROOM];
};

static void close_handle(win_stream *stream)
{
	if (stream->handle && stream->is_socket)
		closesocket((SOCKET)stream->handle);
	else if (stream->handle)
		CloseHandle(stream->handle);
	stream->handle = NULL;
}

static void let_go(win_stream *stream)
{
	if (--stream->users)
		return;
	close_handle(stream);
	free(stream->host);
	free(stream);
}
static void free_reading(own_doing *doing) { let_go(CONTAINING_RECORD(doing, win_stream, reading)); }
static void free_writing(own_doing *doing) { let_go(CONTAINING_RECORD(doing, win_stream, writing)); }
static void free_connecting(own_doing *doing) { let_go(CONTAINING_RECORD(doing, win_stream, connecting)); }

static win_stream *new_stream(HANDLE handle, bool is_socket, bool can_read, bool can_write)
{
	win_stream *stream = malloc(sizeof *stream);
	if (!stream || !own_get_port())
		return free(stream), own_nothing(ERROR_NOT_ENOUGH_MEMORY);
	memset(stream, 0, offsetof(win_stream, in));
	stream->reading.free = free_reading, stream->writing.free = free_writing, stream->connecting.free = free_connecting;
	stream->users = 3;
	stream->handle = handle, stream->is_socket = is_socket, stream->can_read = can_read, stream->can_write = can_write;
	return stream;
}

static void start_reading(win_stream *stream)
{
	if (!stream->can_read || !stream->is_connected || stream->reading.is_pending || stream->have > stream->at || stream->is_ended || stream->read_code)
		return;
	stream->have = stream->at = 0;
	memset(&stream->reading.overlapped, 0, sizeof stream->reading.overlapped);
	// The port hears of it also when it's done at once.
	if (ReadFile(stream->handle, stream->in, ROOM, NULL, &stream->reading.overlapped) || GetLastError() == ERROR_IO_PENDING) {
		stream->reading.is_pending = stream->was_reading = true;
		return;
	}
	DWORD code = GetLastError();
	if (code == ERROR_BROKEN_PIPE || code == ERROR_HANDLE_EOF)
		stream->is_ended = true;
	else
		stream->read_code = code;
}

static void finish(win_stream *stream)
{
	if (!stream->wants_finish || stream->is_finished || stream->writing.is_pending || !stream->is_connected)
		return;
	stream->is_finished = true;
	if (stream->is_socket)
		shutdown((SOCKET)stream->handle, SD_SEND);
	else if (!stream->can_read)
		// What was written stays there for the other side.
		close_handle(stream);
}

// What the port has said since it was looked at last.
static void look(win_stream *stream)
{
	if (!stream->is_connected && !stream->connecting.is_pending && !stream->read_code) {
		if (stream->handle && CreateIoCompletionPort(stream->handle, own_port, 0, 0))
			stream->is_connected = true;
		else
			stream->read_code = stream->write_code = stream->connecting.count ? stream->connecting.count : ERROR_CONNECTION_REFUSED;
	}
	if (stream->was_reading && !stream->reading.is_pending) {
		stream->was_reading = false;
		if (stream->reading.code == ERROR_BROKEN_PIPE || stream->reading.code == ERROR_HANDLE_EOF || (!stream->reading.code && !stream->reading.count && stream->is_socket))
			stream->is_ended = true;
		else if (stream->reading.code)
			stream->read_code = stream->reading.code;
		else
			stream->have = stream->reading.count;
	}
	if (stream->was_writing && !stream->writing.is_pending) {
		stream->was_writing = false;
		stream->length = 0;
		if (stream->writing.code)
			stream->write_code = stream->writing.code;
	}
	finish(stream);
	start_reading(stream);
}

static int as_failure(DWORD code)
{
	return code == 1 ? -(int)ERROR_GEN_FAILURE : -(int)code;
}

win_stream *own_pipe(HANDLE handle, bool can_read)
{
	win_stream *stream = new_stream(handle, false, can_read, !can_read);
	if (stream)
		look(stream);
	return stream;
}

win_stream *own_pipe_both_ways(HANDLE handle)
{
	win_stream *stream = new_stream(handle, false, true, true);
	if (stream)
		look(stream);
	return stream;
}

GIVEN int win_stream_read(win_stream *stream, unsigned char *room, size_t size)
{
	look(stream);
	size_t count = stream->have - stream->at;
	if (count) {
		if (count > size)
			count = size;
		memcpy(room, stream->in + stream->at, count);
		stream->at += count;
		start_reading(stream);
		return (int)count;
	}
	return stream->is_ended ? 0 : stream->read_code ? as_failure(stream->read_code) : WIN_NOT_YET;
}

GIVEN int win_stream_write(win_stream *stream, const unsigned char *bytes, size_t length)
{
	look(stream);
	if (stream->write_code)
		return as_failure(stream->write_code);
	if (!stream->can_write || stream->wants_finish)
		return -(int)ERROR_NO_DATA;
	if (!stream->is_connected || stream->writing.is_pending || !length)
		return WIN_NOT_YET;
	stream->length = length < ROOM ? length : ROOM;
	memcpy(stream->out, bytes, stream->length);
	memset(&stream->writing.overlapped, 0, sizeof stream->writing.overlapped);
	if (!WriteFile(stream->handle, stream->out, (DWORD)stream->length, NULL, &stream->writing.overlapped) && GetLastError() != ERROR_IO_PENDING) {
		stream->length = 0;
		stream->write_code = GetLastError();
		return as_failure(stream->write_code);
	}
	stream->writing.is_pending = stream->was_writing = true;
	return (int)stream->length;
}

GIVEN int win_stream_is_ready(win_stream *stream)
{
	look(stream);
	return (stream->have > stream->at || stream->is_ended || stream->read_code ? 1 : 0) | (stream->write_code || (stream->is_connected && !stream->writing.is_pending) ? 2 : 0);
}

GIVEN int win_stream_waiting(win_stream *stream)
{
	look(stream);
	return (int)stream->length;
}

GIVEN int win_stream_finish(win_stream *stream)
{
	stream->wants_finish = true;
	look(stream);
	return stream->write_code ? as_failure(stream->write_code) : 0;
}

GIVEN void win_stream_close(win_stream *stream)
{
	HANDLE handle = stream->handle;
	// The last of them frees it.
	own_give_up(NULL, &stream->connecting);
	own_give_up(handle, &stream->reading);
	// What was written still arrives.
	own_give_up(NULL, &stream->writing);
}

// Connections -------------------------------------------------------------------------------------

static bool start_sockets(void)
{
	static bool is_started;
	WSADATA about;
	if (!is_started)
		is_started = !WSAStartup(MAKEWORD(2, 2), &about);
	return is_started;
}

static SOCKET new_socket(int family)
{
	SOCKET made = WSASocketW(family, SOCK_STREAM, IPPROTO_TCP, NULL, 0, WSA_FLAG_OVERLAPPED | WSA_FLAG_NO_HANDLE_INHERIT);
	BOOL yes = TRUE;
	if (made != INVALID_SOCKET)
		setsockopt(made, IPPROTO_TCP, TCP_NODELAY, (const char *)&yes, sizeof yes);
	return made;
}

// On a thread of Windows' own, as asking for a name waits. Until the port has it, nobody else looks at `handle` and `count`.
static void CALLBACK connect_there(PTP_CALLBACK_INSTANCE instance, void *given)
{
	(void)instance;
	win_stream *stream = given;
	ADDRINFOW wanted = { .ai_family = AF_UNSPEC, .ai_socktype = SOCK_STREAM, .ai_protocol = IPPROTO_TCP }, *found = NULL;
	wchar_t *host = own_wide(stream->host, -1), port[8];
	swprintf(port, 8, L"%d", stream->port);
	DWORD code = host ? (DWORD)GetAddrInfoW(host, port, &wanted, &found) : ERROR_INVALID_PARAMETER;
	free(host);
	SOCKET made = INVALID_SOCKET;
	for (const ADDRINFOW *one = found; one && made == INVALID_SOCKET && !stream->connecting.is_given_up; one = one->ai_next) {
		made = new_socket(one->ai_family);
		if (made != INVALID_SOCKET && connect(made, one->ai_addr, (int)one->ai_addrlen)) {
			code = (DWORD)WSAGetLastError();
			closesocket(made);
			made = INVALID_SOCKET;
		}
	}
	if (found)
		FreeAddrInfoW(found);
	stream->handle = made == INVALID_SOCKET ? NULL : (HANDLE)made;
	PostQueuedCompletionStatus(own_port, made == INVALID_SOCKET ? (code ? code : WSAHOST_NOT_FOUND) : 0, 0, &stream->connecting.overlapped);
}

GIVEN win_stream *win_connect(const char *host, int port)
{
	if (!start_sockets())
		return own_nothing(WSANOTINITIALISED);
	win_stream *stream = new_stream(NULL, true, true, true);
	if (!stream)
		return NULL;
	stream->host = _strdup(host);
	stream->port = port;
	stream->connecting.is_pending = true;
	if (stream->host && TrySubmitThreadpoolCallback(connect_there, stream, NULL))
		return stream;
	free(stream->host);
	free(stream);
	return own_nothing(ERROR_NOT_ENOUGH_MEMORY);
}

GIVEN int win_is_connected(win_stream *stream)
{
	look(stream);
	return stream->is_connected ? 1 : stream->read_code ? as_failure(stream->read_code) : 0;
}

// 127.0.0.1 and ::1
typedef struct {
	own_doing doing;
	win_listener *listener;
	SOCKET socket, next;
	int family;
	unsigned char room[2 * (sizeof(SOCKADDR_STORAGE) + 16)];
} door;
struct win_listener {
	int users, port;
	door doors[2];
};

static void free_door(own_doing *doing)
{
	door *own = CONTAINING_RECORD(doing, door, doing);
	if (own->next != INVALID_SOCKET)
		closesocket(own->next);
	if (!--own->listener->users)
		free(own->listener);
}

static void open_door(door *own)
{
	DWORD count;
	if (own->socket == INVALID_SOCKET || own->doing.is_pending || own->next != INVALID_SOCKET)
		return;
	own->next = new_socket(own->family);
	memset(&own->doing.overlapped, 0, sizeof own->doing.overlapped);
	if (own->next != INVALID_SOCKET && (AcceptEx(own->socket, own->next, own->room, 0, sizeof(SOCKADDR_STORAGE) + 16, sizeof(SOCKADDR_STORAGE) + 16, &count, &own->doing.overlapped)
			|| WSAGetLastError() == ERROR_IO_PENDING)) {
		own->doing.is_pending = true;
	} else if (own->next != INVALID_SOCKET) {
		closesocket(own->next);
		own->next = INVALID_SOCKET;
	}
}

GIVEN win_listener *win_listen(int port)
{
	if (!start_sockets() || !own_get_port())
		return own_nothing(WSANOTINITIALISED);
	win_listener *listener = calloc(1, sizeof *listener);
	if (!listener)
		return own_nothing(ERROR_NOT_ENOUGH_MEMORY);
	listener->users = 2;
	listener->port = port;
	DWORD code = 0;
	for (int at = 0; at < 2; at++) {
		door *own = &listener->doors[at];
		SOCKADDR_IN six_no = { .sin_family = AF_INET, .sin_port = htons((u_short)listener->port), .sin_addr.s_addr = htonl(INADDR_LOOPBACK) };
		SOCKADDR_IN6 six = { .sin6_family = AF_INET6, .sin6_port = htons((u_short)listener->port), .sin6_addr = IN6ADDR_LOOPBACK_INIT };
		const SOCKADDR *address = at ? (const SOCKADDR *)&six : (const SOCKADDR *)&six_no;
		int length = at ? sizeof six : sizeof six_no;
		BOOL yes = TRUE;
		own->doing.free = free_door;
		own->listener = listener, own->next = INVALID_SOCKET, own->family = at ? AF_INET6 : AF_INET;
		own->socket = new_socket(own->family);
		if (own->socket == INVALID_SOCKET)
			continue;
		// Otherwise another program could take the same port and get what is meant for this one.
		setsockopt(own->socket, SOL_SOCKET, SO_EXCLUSIVEADDRUSE, (const char *)&yes, sizeof yes);
		if (bind(own->socket, address, length) || listen(own->socket, SOMAXCONN) || !CreateIoCompletionPort((HANDLE)own->socket, own_port, 0, 0)) {
			// A computer can be without IPv6, but not without the first.
			if (!at)
				code = (DWORD)WSAGetLastError();
			closesocket(own->socket);
			own->socket = INVALID_SOCKET;
			if (!at)
				break;
			continue;
		}
		if (!at)
			listener->port = getsockname(own->socket, (SOCKADDR *)&six_no, &length) ? port : ntohs(six_no.sin_port);
		open_door(own);
	}
	if (listener->doors[0].socket == INVALID_SOCKET) {
		free(listener);
		return own_nothing(code ? code : WSAEADDRINUSE);
	}
	return listener;
}

GIVEN int win_listener_port(win_listener *listener)
{
	return listener->port;
}

GIVEN win_stream *win_accept(win_listener *listener)
{
	win_stream *stream = NULL;
	for (int at = 0; at < 2 && !stream; at++) {
		door *own = &listener->doors[at];
		if (own->doing.is_pending || own->next == INVALID_SOCKET)
			continue;
		SOCKET came = own->next;
		own->next = INVALID_SOCKET;
		if (!own->doing.code) {
			setsockopt(came, SOL_SOCKET, SO_UPDATE_ACCEPT_CONTEXT, (const char *)&own->socket, sizeof own->socket);
			stream = new_stream((HANDLE)came, true, true, true);
		}
		if (stream)
			look(stream);
		else
			closesocket(came);
		open_door(own);
	}
	SetLastError(stream ? 0 : ERROR_NO_DATA);
	return stream;
}

GIVEN void win_listener_close(win_listener *listener)
{
	for (int at = 0, count = 2; at < count; at++) {
		door *own = &listener->doors[at];
		SOCKET socket = own->socket;
		own->socket = INVALID_SOCKET;
		own_give_up(socket == INVALID_SOCKET ? NULL : (HANDLE)socket, &own->doing);
		if (socket != INVALID_SOCKET)
			closesocket(socket);
	}
}

// Folders ------------------------------------------------------------------------------------------

struct win_watch {
	own_doing doing;
	HANDLE folder;
	bool is_deep, was_reading, is_full;
	char *names;
	size_t length;
	DWORD room[16384];
};

static void free_watch(own_doing *doing)
{
	win_watch *watch = CONTAINING_RECORD(doing, win_watch, doing);
	CloseHandle(watch->folder);
	free(watch->names);
	free(watch);
}

static bool watch_on(win_watch *watch)
{
	memset(&watch->doing.overlapped, 0, sizeof watch->doing.overlapped);
	watch->doing.is_pending = watch->was_reading = ReadDirectoryChangesW(watch->folder, watch->room, sizeof watch->room, watch->is_deep,
		FILE_NOTIFY_CHANGE_FILE_NAME | FILE_NOTIFY_CHANGE_DIR_NAME | FILE_NOTIFY_CHANGE_SIZE | FILE_NOTIFY_CHANGE_LAST_WRITE | FILE_NOTIFY_CHANGE_ATTRIBUTES, NULL,
		&watch->doing.overlapped, NULL);
	return watch->was_reading;
}

GIVEN win_watch *win_watch_folder(const char *path, int is_deep)
{
	wchar_t *wide = own_path(path);
	win_watch *watch = wide ? calloc(1, sizeof *watch) : NULL;
	if (!watch) {
		free(wide);
		return NULL;
	}
	watch->doing.free = free_watch;
	watch->is_deep = is_deep != 0;
	watch->folder = CreateFileW(wide, FILE_LIST_DIRECTORY, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, OPEN_EXISTING,
		FILE_FLAG_BACKUP_SEMANTICS | FILE_FLAG_OVERLAPPED, NULL);
	DWORD code = GetLastError();
	free(wide);
	if (watch->folder == INVALID_HANDLE_VALUE) {
		free(watch);
		return own_nothing(code);
	}
	if (!CreateIoCompletionPort(watch->folder, own_get_port(), 0, 0) || !watch_on(watch)) {
		code = GetLastError();
		free_watch(&watch->doing);
		return own_nothing(code);
	}
	return watch;
}

static void add_names(win_watch *watch)
{
	const unsigned char *at = (const unsigned char *)watch->room;
	for (;;) {
		const FILE_NOTIFY_INFORMATION *one = (const FILE_NOTIFY_INFORMATION *)at;
		char *name = own_text(one->FileName, (int)(one->FileNameLength / sizeof(WCHAR)));
		size_t length = name ? strlen(name) + 1 : 0;
		char *more = name ? realloc(watch->names, watch->length + length) : NULL;
		if (more) {
			for (char *letter = name; *letter; letter++)
				if (*letter == '\\')
					*letter = '/';
			memcpy(more + watch->length, name, length);
			watch->names = more;
			watch->length += length;
		} else {
			watch->is_full = true;
		}
		free(name);
		if (!one->NextEntryOffset)
			break;
		at += one->NextEntryOffset;
	}
}

GIVEN int win_watch_next(win_watch *watch, unsigned char *room, size_t size)
{
	if (watch->was_reading && !watch->doing.is_pending) {
		watch->was_reading = false;
		// More than there was room for is told as nothing at all.
		if (watch->doing.code || !watch->doing.count)
			watch->is_full = true;
		else
			add_names(watch);
		// A folder that is gone can't be watched any more, and that it's gone was told.
		if (!watch->doing.code)
			watch_on(watch);
	}
	if (watch->is_full || watch->length > size) {
		watch->is_full = false;
		watch->length = 0;
		if (size)
			room[0] = 0;
		return size ? 1 : 0;
	}
	size_t length = watch->length;
	if (length)
		memcpy(room, watch->names, length);
	watch->length = 0;
	return (int)length;
}

GIVEN void win_watch_close(win_watch *watch)
{
	own_give_up(watch->folder, &watch->doing);
}
