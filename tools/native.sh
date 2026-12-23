#!/bin/sh
# Builds the native libraries of native/ from the pinned sources in
# tools/sources.txt.
#
#   tools/native.sh <out-dir> [target [library...]]
#
# target defaults to the platform this script runs on.
#
#   linux-x86_64, linux-aarch64: on musl (Alpine): the bundled LuaJIT is a
#     musl binary, and its loader is the one that dlopens these libraries.
#     Built on the other architecture, they are cross-compiled with clang
#     against an Alpine sysroot that apk installs into the work directory.
#     Needs: build-base, curl; for a cross build also clang, lld,
#     llvm.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
. "$here/sources.sh"

out=$1
shift
host=$(uname -s)-$(uname -m)
case "$host" in
	Linux-x86_64) host=linux-x86_64 ;;
	Linux-aarch64 | Linux-arm64) host=linux-aarch64 ;;
esac
target=${1:-$host}
[ $# -gt 0 ] && shift
libs=${*:-zlib harfbuzz}

mkdir -p "$out"
out=$(cd "$out" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
jobs=$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2)

case "$target" in
	linux-x86_64 | linux-aarch64)
		if [ "$target" = "$host" ]; then
			cc=cc cxx="c++ -static-libgcc -static-libstdc++" strip=strip
		else
			case "$host" in
				linux-*) ;;
				*) echo "native.sh: $target libraries must be built on Linux" >&2; exit 1 ;;
			esac
			arch=${target#linux-}
			sysroot="$work/sysroot"
			mkdir -p "$sysroot/etc/apk/keys"
			cp /usr/share/apk/keys/"$arch"/* "$sysroot/etc/apk/keys/"
			apk add --quiet --no-cache --root "$sysroot" --arch "$arch" --initdb --no-scripts \
				--repositories-file /etc/apk/repositories musl-dev gcc g++
			clang="--target=$arch-alpine-linux-musl --sysroot=$sysroot -fuse-ld=lld -static-libgcc"
			cc="clang $clang" cxx="clang++ $clang -static-libstdc++" strip=llvm-strip
		fi
		;;
	*)
		echo "native.sh: unsupported target $target" >&2
		exit 1
		;;
esac

# shared [-c++] <name> <args...>: soname = file name.
shared() {
	compiler=$cc
	[ "$1" = -c++ ] && { compiler=$cxx; shift; }
	name=$1
	shift
	$compiler -shared -fPIC -O2 -Wl,-soname,"$name" -o "$out/$name" "$@"
}

build_zlib() {
	src=$(fetch zlib "$work")
	cd "$src"
	shared libz.so -include unistd.h adler32.c compress.c crc32.c deflate.c gzclose.c gzlib.c gzread.c \
		gzwrite.c infback.c inffast.c inflate.c inftrees.c trees.c uncompr.c zutil.c
}

# The single-file libharfbuzz (harfbuzz-world.cc) with its built-in
# OpenType and Unicode functions and the subsetter (hb-subset.h; unused
# here). Exports exactly the public C API (HB_EXTERN). The C++ runtime is
# linked statically.
build_harfbuzz() {
	src=$(fetch harfbuzz "$work")
	cd "$src"
	shared -c++ libharfbuzz.so -fno-exceptions -fno-rtti -fno-threadsafe-statics -DNDEBUG -DHB_HAS_SUBSET \
		-DHAVE_PTHREAD -fvisibility=hidden -fvisibility-inlines-hidden \
		"-DHB_EXTERN=__attribute__((visibility(\"default\"))) extern" -Wl,-z,defs src/harfbuzz-world.cc
}

for lib in $libs; do
	echo "building $lib" >&2
	( "build_$lib" )
done
for f in "$out"/*.so; do $strip -S "$f"; done
