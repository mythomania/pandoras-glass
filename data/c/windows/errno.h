// The numbers of msvcrt.dll that FFmpeg's functions give (negated): https://learn.microsoft.com/en-us/cpp/c-runtime-library/errno-constants
#ifndef OWN_ERRNO_H
#define OWN_ERRNO_H
#define EPERM 1
#define ENOENT 2
#define EINTR 4
#define EIO 5
#define EBADF 9
#define EAGAIN 11
#define ENOMEM 12
#define EACCES 13
#define EINVAL 22
#define EFBIG 27
#define ENOSPC 28
#define ESPIPE 29
#define EPIPE 32
#define EDOM 33
#define ERANGE 34
#define ENOSYS 40
#endif
