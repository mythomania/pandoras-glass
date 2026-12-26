// What the headers of our libraries need of the C library on Windows with 64 bits. The compiler that builds them has its own.
#ifndef OWN_STDDEF_H
#define OWN_STDDEF_H
typedef __SIZE_TYPE__ size_t;
typedef __PTRDIFF_TYPE__ ptrdiff_t;
#define NULL ((void *)0)
#define offsetof(type, member) __builtin_offsetof(type, member)
#endif
