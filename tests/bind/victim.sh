#!/bin/sh
# Builds the library that tests/bind/attack.lua and cases.lua attack, without any C library:
#
#   tests/bind/victim.sh <file.so> [flag...]
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=$1
shift
"${CC:-cc}" -O2 -fPIC -ffreestanding -nostdinc -fno-stack-protector -w -shared -nostdlib -Wl,-soname=victim.so "$@" "$here/victim.c" -o "$out"
