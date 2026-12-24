#!/bin/sh
# Builds the library that tests/bind/attack.lua attacks, for musl, without its headers:
#
#   tests/bind/victim.sh <file.so> [x86_64 or aarch64] [flag...]
#
# Needs clang and lld, or what CLANG and LLD name.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=$1
shift
arch=$(uname -m)
[ $# -gt 0 ] && { arch=$1; shift; }
"${CLANG:-clang}" "--target=$arch-linux-musl" -O2 -fPIC -ffreestanding -nostdinc -c "$here/victim.c" -o "$out.o" "$@"
"${LLD:-ld.lld}" -shared -soname=victim.so -o "$out" "$out.o"
rm "$out.o"
