#!/bin/sh
# Builds bin/'s LuaJIT from the pin in tools/sources.txt.
#
#   tools/luajit.sh <out-dir> [target]
#
# target defaults to the platform this script runs on.
#
#   linux-x86_64, linux-aarch64: on Alpine. Writes luajit-bin or
#     luajit-aarch64-bin and the musl loader it is linked against
#     (ld-musl-<arch>.so.1). The executable stays dynamic because ffi.load
#     needs dlopen, but needs no library besides that loader (which is also
#     libc); started through the shipped loader, it runs on any distro.
#     Built on the other architecture, it is cross-compiled against an Alpine
#     sysroot that apk installs into the work directory.
#     Needs: build-base, curl; for a cross build also clang, lld, llvm.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
. "$here/sources.sh"

out=$1
host=$(uname -s)-$(uname -m)
case "$host" in
	Linux-x86_64) host=linux-x86_64 ;;
	Linux-aarch64 | Linux-arm64) host=linux-aarch64 ;;
esac
target=${2:-$host}

mkdir -p "$out"
out=$(cd "$out" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
jobs=$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2)

src=$(fetch luajit "$work")

case "$target" in
	linux-x86_64 | linux-aarch64)
		arch=${target#linux-}
		[ "$arch" = x86_64 ] && name=luajit-bin || name=luajit-$arch-bin
		if [ "$target" = "$host" ]; then
			make -C "$src/src" -j"$jobs" amalg TARGET_LDFLAGS=-static-libgcc
			loader=$(ls /lib/ld-musl-*.so.1)
			readelf=readelf
		else
			sysroot="$work/sysroot"
			mkdir -p "$sysroot/etc/apk/keys"
			cp /usr/share/apk/keys/"$arch"/* "$sysroot/etc/apk/keys/"
			apk add --quiet --no-cache --root "$sysroot" --arch "$arch" --initdb --no-scripts \
				--repositories-file /etc/apk/repositories musl-dev gcc
			cc="clang --target=$arch-alpine-linux-musl --sysroot=$sysroot"
			make -C "$src/src" -j"$jobs" amalg HOST_CC=cc CROSS= \
				STATIC_CC="$cc" DYNAMIC_CC="$cc -fPIC" TARGET_LD="$cc -fuse-ld=lld" \
				TARGET_AR="llvm-ar rcus" TARGET_STRIP=llvm-strip TARGET_LDFLAGS=-static-libgcc
			loader=$(ls "$sysroot"/lib/ld-musl-*.so.1)
			readelf=llvm-readelf
		fi
		needed=$("$readelf" -d "$src/src/luajit" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')
		if [ "$needed" != "libc.musl-$arch.so.1" ]; then
			echo "luajit.sh: $name needs" $needed >&2
			exit 1
		fi
		cp "$src/src/luajit" "$out/$name"
		cp -L "$loader" "$out/"
		;;
	*)
		echo "luajit.sh: unsupported target $target" >&2
		exit 1
		;;
esac
