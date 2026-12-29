// Notes what a program writes to a file called "things", to its log and to the files in "things-contents", in the order in which it does it, so that lua/everything_tests/store/run.lua can
// put together what a power cut would have left. Loaded before the C library (LD_PRELOAD), of which it needs no headers.
// TRACE: the file for it. Each entry is "<kind> <file> <offset> <length>\n" and as many bytes. Kinds: w written, t cut to the offset,
// s waited for the disk, c a mark of the program itself. Files: 1 the database, 2 its log.
// Of large contents, with 0 for the file, and names before the bytes, each with a zero byte after it: W written at the offset, S waited
// for the file, R renamed (two names), U deleted, D waited for the directory, M the directory was made, P waited for the one that it's in.
typedef unsigned long size_t;
typedef long ssize_t;
typedef long off_t;

extern char *getenv(const char *);
extern int open(const char *, int, ...);
extern int snprintf(char *, size_t, const char *, ...);
extern char *strrchr(const char *, int);
extern int strcmp(const char *, const char *);
extern ssize_t readlink(const char *, char *, size_t);
extern off_t lseek(int, off_t, int);
extern void *dlsym(void *, const char *);

#define NEXT(name) ((typeof(&name))dlsym((void *)-1L, #name))

extern char *strstr(const char *, const char *);
extern size_t strlen(const char *);
extern int mkdir(const char *, unsigned);
extern int rename(const char *, const char *);
extern int unlink(const char *);
extern ssize_t write(int, const void *, size_t);
extern ssize_t pwrite(int, const void *, size_t, off_t);
extern int ftruncate(int, off_t);

// Into `path`, "" if there is none.
static void path_of(int fd, char *path, size_t size) {
	char link[40];
	snprintf(link, sizeof link, "/proc/self/fd/%d", fd);
	ssize_t length = readlink(link, path, size - 1);
	path[length > 0 ? length : 0] = 0;
}

static int which(int fd) {
	char path[512], *name;
	path_of(fd, path, sizeof path);
	name = strrchr(path, '/');
	return !name ? 0 : !strcmp(name, "/things") ? 1 : !strcmp(name, "/things-wal") ? 2 : 0;
}

#define CONTENTS "/things-contents"

// The name of a file in the directory of contents, "" for the directory itself, or 0.
static const char *content(const char *path) {
	const char *found = strstr(path, CONTENTS);
	if (!found)
		return 0;
	found += sizeof CONTENTS - 1;
	return *found == '/' ? found + 1 : *found ? 0 : found;
}

static void note_named(char kind, long offset, const char *name, const char *other, const void *bytes, long length);

static void note(char kind, int file, long offset, const void *bytes, long length) {
	static int trace = -1;
	char head[80];
	if (trace < 0)
		trace = open(getenv("TRACE"), 01 | 0100 | 02000, 0600); // O_WRONLY | O_CREAT | O_APPEND
	int size = snprintf(head, sizeof head, "%c %d %ld %ld\n", kind, file, offset, length);
	NEXT(write)(trace, head, size);
	if (length)
		NEXT(write)(trace, bytes, length);
}

static void note_named(char kind, long offset, const char *name, const char *other, const void *bytes, long length) {
	static char all[1 << 20];
	long size = 0;
	for (const char *from = name; from; from = from == name ? other : 0) {
		long count = strlen(from) + 1;
		for (long i = 0; i < count; i++)
			all[size++] = from[i];
	}
	for (long i = 0; i < length; i++)
		all[size++] = ((const char *)bytes)[i];
	note(kind, 0, offset, all, size);
}

ssize_t write(int fd, const void *bytes, size_t length) {
	char path[512];
	const char *name;
	int file = which(fd);
	if (file)
		note('w', file, lseek(fd, 0, 1), bytes, length);
	path_of(fd, path, sizeof path);
	name = content(path);
	if (name && *name)
		note_named('W', lseek(fd, 0, 1), name, 0, bytes, length);
	return NEXT(write)(fd, bytes, length);
}

ssize_t pwrite(int fd, const void *bytes, size_t length, off_t offset) {
	int file = which(fd);
	if (file)
		note('w', file, offset, bytes, length);
	return NEXT(pwrite)(fd, bytes, length, offset);
}

int ftruncate(int fd, off_t length) {
	int file = which(fd);
	if (file)
		note('t', file, length, 0, 0);
	return NEXT(ftruncate)(fd, length);
}

// It doesn't wait: nobody cuts the power here.
int fsync(int fd) {
	char path[512];
	const char *name;
	int file = which(fd);
	path_of(fd, path, sizeof path);
	name = content(path);
	if (name)
		note_named(*name ? 'S' : 'D', 0, name, 0, 0, 0);
	else if (!strcmp(path, getenv("RECORDED")))
		note_named('P', 0, "", 0, 0, 0);
	if (file)
		note('s', file, 0, 0, 0);
	return 0;
}

int fdatasync(int fd) {
	return fsync(fd);
}

int mkdir(const char *path, unsigned mode) {
	const char *name = content(path);
	if (name && !*name)
		note_named('M', 0, name, 0, 0, 0);
	return NEXT(mkdir)(path, mode);
}

int rename(const char *from, const char *to) {
	const char *name = content(to);
	if (name)
		note_named('R', 0, content(from), name, 0, 0);
	return NEXT(rename)(from, to);
}

int unlink(const char *path) {
	const char *name = content(path);
	if (name)
		note_named('U', 0, name, 0, 0, 0);
	return NEXT(unlink)(path);
}

void mark(long kind, long number) {
	note('c', (int)kind, number, 0, 0);
}
