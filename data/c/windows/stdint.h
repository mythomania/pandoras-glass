// As stddef.h: the types that `long`, with 4 bytes here, isn't one of.
#ifndef OWN_STDINT_H
#define OWN_STDINT_H
typedef signed char int8_t;
typedef unsigned char uint8_t;
typedef short int16_t;
typedef unsigned short uint16_t;
typedef int int32_t;
typedef unsigned int uint32_t;
typedef long long int64_t;
typedef unsigned long long uint64_t;
typedef long long intptr_t;
typedef unsigned long long uintptr_t;
#define INT64_C(number) number##LL
#define UINT64_C(number) number##ULL
#endif
