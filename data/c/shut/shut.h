// What a process that windows.sandboxed_process has shut in needs of Windows: its film, the memory that it shares with whoever started it, and their messages. Nothing in here
// needs windows, a file by its name or anything else that such a process can't have. docs/windows.md
//
// What fails gives -(the code of GetLastError).
#include <stddef.h>

// "shut-1". Another number as soon as anything here changes.
const char *shut_version(void);
// Of the file that it was given, from byte `at`. Returns how many bytes, 0 at its end.
int shut_film_read(long long at, unsigned char *room, size_t size);
// Who reads it without saying where, such as FFmpeg, begins at its first byte again.
int shut_film_rewind(void);
// Waits until something was said, and returns how many bytes it is, or 0 once nobody is there any more.
int shut_hear(unsigned char *room, size_t size);
// Returns how many bytes were taken.
int shut_say(const unsigned char *bytes, size_t length);
// Puts bytes where the other side can read them. Fails if that is more than was agreed.
int shut_place(long long at, const unsigned char *bytes, size_t length);
double shut_now_ms(void);
// Gives up the last that it could do until here: memory that can be executed, and libraries that aren't loaded yet. Then says whether all is as it has to be, or which SHUT_ is missing.
int shut_lock(void);
#define SHUT_ALL 0
#define SHUT_NO_CONTAINER 1 // it isn't in an AppContainer
#define SHUT_HAS_NETWORK 2 // it has a right that containers don't have by themselves, such as to the network
#define SHUT_NO_JOB 3 // it isn't in a job that ends it and limits its memory
#define SHUT_HAS_CODE 4 // it could make code
#define SHUT_HAS_WINDOWS 5 // it could use what belongs to windows (win32k)
#define SHUT_HAS_CHILDREN 6 // it could start programs
