// Notes what a program writes to a file called "things" and to its log, in the order in which it does it, so that tests/store/run.lua can
// put together what a power cut would have left. Loaded before the C library (LD_PRELOAD), of which it needs no headers.
// TRACE: the file for it. Each entry is "<kind> <file> <offset> <length>\n" and as many bytes. Kinds: w written, t cut to the offset,
// s waited for the disk, c a mark of the program itself. Files: 1 the database, 2 its log.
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

extern ssize_t write(int, const void *, size_t);
extern ssize_t pwrite(int, const void *, size_t, off_t);
extern int ftruncate(int, off_t);

static int which(int fd) {
	char link[40], path[512], *name;
	snprintf(link, sizeof link, "/proc/self/fd/%d", fd);
	ssize_t length = readlink(link, path, sizeof path - 1);
	if (length <= 0)
		return 0;
	path[length] = 0;
	name = strrchr(path, '/');
	return !name ? 0 : !strcmp(name, "/things") ? 1 : !strcmp(name, "/things-wal") ? 2 : 0;
}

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

ssize_t write(int fd, const void *bytes, size_t length) {
	int file = which(fd);
	if (file)
		note('w', file, lseek(fd, 0, 1), bytes, length);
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
	int file = which(fd);
	if (file)
		note('s', file, 0, 0, 0);
	return 0;
}

int fdatasync(int fd) {
	return fsync(fd);
}

void mark(long kind, long number) {
	note('c', (int)kind, number, 0, 0);
}
