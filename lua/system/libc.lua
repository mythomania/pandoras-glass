-- The C library functions the modules in system/ call, declared in one
-- place: this is all of the operating system the library can reach, besides
-- the shared libraries zlib and HarfBuzz.
--
-- Struct layouts and constants in system/ are Linux's, for musl and glibc,
-- on x86_64 and aarch64 (which share them).
--
--   libc(ffi) -> ffi.C with the functions declared
local DECLARATIONS = [[
	struct sys_sockaddr_un { unsigned short family; char path[108]; };
	struct sys_iovec { void *base; size_t len; };
	struct sys_msghdr {
		void *name; unsigned int namelen; struct sys_iovec *iov; size_t iovlen;
		void *control; size_t controllen; int flags;
	};
	struct sys_cmsghdr { size_t len; int level; int type; };
	struct sys_pollfd { int fd; short events; short revents; };
	struct sys_timespec { long sec; long nsec; };
	struct sys_dirent {
		uint64_t ino; int64_t off; unsigned short reclen; unsigned char type; char name[256];
	};
	struct sys_dir;

	void *memmove(void *dst, const void *src, size_t n);
	char *strerror(int errnum);

	int clock_gettime(int clock, struct sys_timespec *ts);
	unsigned int getuid(void);
	int getpid(void);
	int kill(int pid, int sig);

	int socket(int domain, int type, int protocol);
	int connect(int fd, const void *addr, unsigned int len);
	long sendmsg(int fd, const struct sys_msghdr *msg, int flags);
	long recvmsg(int fd, struct sys_msghdr *msg, int flags);
	int poll(struct sys_pollfd *fds, unsigned long n, int timeout);

	int open(const char *path, int flags, ...);
	int close(int fd);
	long read(int fd, void *buf, size_t n);
	long write(int fd, const void *buf, size_t n);
	int64_t lseek(int fd, int64_t offset, int whence);
	int fcntl(int fd, int cmd, ...);
	int pipe2(int fds[2], int flags);
	int memfd_create(const char *name, unsigned int flags);
	int ftruncate(int fd, int64_t length);
	void *mmap(void *addr, size_t length, int prot, int flags, int fd, int64_t offset);
	int munmap(void *addr, size_t length);

	int stat(const char *path, void *buf);
	int access(const char *path, int mode);
	char *realpath(const char *path, char *resolved);
	long readlink(const char *path, char *buf, size_t n);
	char *getcwd(char *buf, size_t n);
	int mkdir(const char *path, unsigned int mode);
	int rename(const char *from, const char *to);
	int unlink(const char *path);
	struct sys_dir *opendir(const char *path);
	struct sys_dirent *readdir(struct sys_dir *d);
	int closedir(struct sys_dir *d);
	void free(void *p);

	int sigemptyset(void *set);
	int sigaddset(void *set, int sig);
	int sigprocmask(int how, const void *set, void *old);
	int sigpending(void *set);
	int sigismember(const void *set, int sig);
	int sigtimedwait(const void *set, void *info, const struct sys_timespec *timeout);
]]

return function(ffi)
	-- Declarations are global to the process and can't be repeated.
	if not pcall(ffi.typeof, "struct sys_pollfd") then ffi.cdef(DECLARATIONS) end
	return ffi.C
end
