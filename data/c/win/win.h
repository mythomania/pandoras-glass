// Windows, as much of it as Lua needs and can't have from Windows itself: what calls a program back, what goes on using memory after a call has returned, and
// what is in UTF-16. It decides nothing. docs/windows.md
//
// Texts are UTF-8, in which also half of a pair of UTF-16 can stand alone, as in names of files. A path is that of lua/path.lua: "/C:/Users/me", or "/UNC/server/share"; one with a name that Windows can't have fails with
// ERROR_INVALID_NAME. What fails gives -(the code of GetLastError), or NULL, and then GetLastError has it. Nothing here waits, except where it says so.
// All of it belongs to one thread, the one that called first. Windows have a thread of their own in here.
#include <stddef.h>

typedef struct win_file win_file;
typedef struct win_list win_list;
typedef struct win_stream win_stream;
typedef struct win_listener win_listener;
typedef struct win_watch win_watch;
typedef struct win_container win_container;
typedef struct win_program win_program;
typedef struct win_window win_window;

// "win-1". Another number as soon as anything here changes.
const char *win_version(void);
// Writes what such a code means in words, as much of it as fits. Returns its length.
int win_message(int code, unsigned char *room, size_t size);

// Time and this process ---------------------------------------------------------------------------

// Milliseconds from an unknown beginning, and seconds since 1970.
double win_now_ms(void);
double win_unix_time(void);
// Bytes that nobody can guess.
int win_random(unsigned char *room, size_t size);
int win_process_id(void);
// Whether there is such a process: 1 or 0.
int win_is_alive(int process);
// Writes a text about this process or the computer, as much of it as fits. Returns its length. what: WIN_DIRECTORY and so on.
int win_about(int what, unsigned char *room, size_t size);
#define WIN_DIRECTORY 0 // the working directory
#define WIN_PROGRAM 1 // the file that this process runs
#define WIN_LOCAL_DATA 2 // where programs keep what is theirs on this computer (FOLDERID_LocalAppData)
#define WIN_HOME 3 // FOLDERID_Profile
#define WIN_FONTS 4 // FOLDERID_Fonts
#define WIN_LANGUAGE 5 // such as "de-DE"
#define WIN_TEMPORARY 6
#define WIN_CERTIFICATES 8 // whom this user trusts to say who a server is, in PEM
#define WIN_ZONE 7 // how clocks change here, as POSIX writes it, with "<" and ">" around names
// Takes a name for this user. 1: nobody had it, 0: somebody has. It's free again when this process ends. Whoever takes it after that wakes this process: win_was_called.
int win_only_one(const char *name);
// Whether somebody has called for the one that is there, since this was asked last.
int win_was_called(void);

// Files -------------------------------------------------------------------------------------------

win_file *win_open(const char *path, int how);
#define WIN_READ 0
#define WIN_CREATE 1 // to read and write; fails if there is something
// What a program has written about a file: a stream of its own beside the content (NTFS). name: "" for a list of all, which is only read: names, each with a zero after it.
win_file *win_open_note(const char *path, const char *name, int how);
void win_close(win_file *file);
long long win_size(win_file *file);
// Returns how many bytes, fewer only at the end.
int win_read(win_file *file, unsigned char *room, size_t size);
int win_write(win_file *file, const unsigned char *bytes, size_t length);
int win_seek(win_file *file, long long at);
// Waits until the disk has it.
int win_sync(win_file *file);
// about: WIN_ABOUT numbers: kind (WIN_FILE and so on), whether it can be written, size, when it changed (seconds since 1970, and nanoseconds), the number of its disk, its own number
// (the low 32 bits and the high ones), how many names it has. follows: whether a link leads on
int win_look(const char *path, int follows, double *about);
#define WIN_ABOUT 9
#define WIN_FILE 0
#define WIN_FOLDER 1
#define WIN_LINK 2
#define WIN_OTHER 3
// What is in a folder; in "/", the drives.
win_list *win_list_open(const char *path);
void win_list_close(win_list *list);
// Writes whole entries, as many as fit: a byte with the kind, the name and a zero. Returns how many bytes, 0 after the last.
int win_list_next(win_list *list, unsigned char *room, size_t size);
// Does something with one or two names, and waits for the disk. from: "" where there's only one
int win_do(int what, const char *from, const char *to);
#define WIN_MAKE_FOLDER 0
#define WIN_REMOVE_FOLDER 1
#define WIN_REMOVE 2
#define WIN_RENAME 3 // what is called `to` is gone then
#define WIN_RENAME_TO_FREE 4
#define WIN_ADD_NAME 5
#define WIN_LINK_TO 6 // from: as a path of Windows, absolute or not
#define WIN_REMOVE_NOTE 7 // from: the name of the note
#define WIN_FREEZE 8 // nobody can write it until WIN_THAW
#define WIN_THAW 9
#define WIN_MAKE_OWN_FOLDER 10 // only this user, and who administers the computer, can look into it
// Writes where a link leads, as it's written, or where a path really is. Returns the length, which is larger than size if it doesn't fit.
int win_read_link(const char *path, unsigned char *room, size_t size);
int win_real_path(const char *path, unsigned char *room, size_t size);
// A path as people here write it, and the other way around, from the working directory.
int win_shown(const char *path, unsigned char *room, size_t size);
int win_written(const char *text, unsigned char *room, size_t size);

// Waiting -----------------------------------------------------------------------------------------

// Waits until something happened to anything below, at most so long (-1: without an end). Returns whether something did.
int win_wait(int most_ms);

// A connection, or a pipe to a program. What was taken from it or given to it goes on by itself.
#define WIN_NOT_YET (-1) // nothing has come, or there is no room; win_wait says when to ask again. No code of Windows is 1 here
// Returns how many bytes, 0 at the end, or WIN_NOT_YET.
int win_stream_read(win_stream *stream, unsigned char *room, size_t size);
// Returns how many bytes it has taken, at least 1, or WIN_NOT_YET.
int win_stream_write(win_stream *stream, const unsigned char *bytes, size_t length);
// Whether win_stream_read or win_stream_write has another answer than WIN_NOT_YET: 1 to read, 2 to write, 3 both. How many bytes the other side hasn't taken yet.
int win_stream_is_ready(win_stream *stream);
int win_stream_waiting(win_stream *stream);
// The other side hears that this was all, once it has it.
int win_stream_finish(win_stream *stream);
void win_stream_close(win_stream *stream);

// Connects to a name or an address. Until that is done, or has failed, there's nothing to read or write.
win_stream *win_connect(const char *host, int port);
// Whether it is connected: 1, or 0 for not yet.
int win_is_connected(win_stream *stream);
// Takes connections from this computer alone. port 0: any that is free. NULL if it can't.
win_listener *win_listen(int port);
int win_listener_port(win_listener *listener);
win_stream *win_accept(win_listener *listener);
void win_listener_close(win_listener *listener);

// What happens in a folder, or, with is_deep, anywhere below it.
win_watch *win_watch_folder(const char *path, int is_deep);
// Writes the names of what changed, with "/" between them and a zero after each. Returns how many bytes, 0 if nothing did. If too much happened at once, it's a zero alone.
int win_watch_next(win_watch *watch, unsigned char *room, size_t size);
void win_watch_close(win_watch *watch);

// Programs ----------------------------------------------------------------------------------------

// What shuts programs in: an AppContainer, which gets at no file, no other program and no network but what it's given. name: a new one for each
win_container *win_shut(const char *name, int has_network);
// Lets it at a file or a folder, which is noted in the access list of that and taken away by win_unshut.
int win_let_at(win_container *container, const char *path, int can_write);
void win_unshut(win_container *container);

// Starts a program with standard input, output and error output as pipes. line: its whole command line. environment: "NAME=value" and a zero for each, or nothing for that of this process.
// container: or NULL. most_bytes: how much memory all of it may have, 0 for any. It and all that it starts end with win_end, or with this process.
// Fails with ERROR_ACCESS_DISABLED_BY_POLICY if it was to be shut in and Windows started it without that: then it has run nothing.
win_program *win_start(const char *path, const char *line, const char *directory, const unsigned char *environment, size_t length, win_container *container, double most_bytes, int pipes);
#define WIN_USUAL_PIPES 0
#define WIN_PIPES_3_AND_4 1 // its input and output are the descriptors 3 and 4 of C, and its standard ones lead nowhere
#define WIN_PIPES_FOR_US 2 // for win_parent, in a program of ours
// In a program that was started so: 0 its input, 1 its output.
win_stream *win_parent(int which);
// which: 0 its input, 1 its output, 2 its error output. Each can be taken once. NULL if it was
win_stream *win_program_stream(win_program *program, int which);
int win_program_id(win_program *program);
// What it returned, or -1 as long as it runs.
long long win_program_result(win_program *program);
// Asks what it shows to close: whether anything was asked.
int win_ask_to_end(win_program *program);
void win_end(win_program *program);
void win_program_close(win_program *program);
