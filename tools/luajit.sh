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
#   linux-gnu-x86_64, linux-gnu-aarch64: writes luajit-gnu-bin or
#     luajit-gnu-aarch64-bin, for programs that load a library built for
#     glibc, such as a graphics driver. It is started through the loader of
#     the machine's own glibc, which has to be 2.19 or newer: it is linked
#     against that version's packages of Debian 8 (tools/sources.txt), of
#     which only libgcc's unwinder ends up in it.
#     Needs, on any system: a C compiler for programs that run there (cc, or
#     what HOST_CC names), make, curl, clang, lld, llvm, or what CLANG, LLD
#     (ld.lld), LLVM_AR and LLVM_STRIP and LLVM_READELF name.
#     bin/luajit-gnu-bin was built with clang 21.1.8 and lld 22.0.0; clang
#     21.1.2 gives a few other bytes.
#   windows-x86_64: writes luajit.exe, which needs nothing but what Windows has, and
#     everything.exe, which starts the program without a console window.
#     Its manifest (tools/windows) makes paths UTF-8 and long, and has each
#     screen's density told.
#     Needs, on any system: a C compiler for programs that run there (cc, or
#     what HOST_CC names), make, curl, and a cross compiler of MinGW-w64, whose
#     name begins with what CROSS says.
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
	linux-gnu-x86_64 | linux-gnu-aarch64)
		arch=${target#linux-gnu-}
		[ "$arch" = x86_64 ] && name=luajit-gnu-bin || name=luajit-gnu-$arch-bin
		sysroot="$work/sysroot"
		mkdir "$sysroot"
		for package in libc6 libc6-dev libgcc-dev linux-libc-dev; do
			mkdir "$work/$package"
			file=$(download "$package-$arch" "$work/$package")
			(cd "$work/$package" && ar x "$file" && tar -xf data.tar.* -C "$sysroot")
		done
		# The packages link to libraries by absolute paths.
		find "$sysroot/usr/lib" -type l | while read -r link; do
			to=$(readlink "$link")
			case "$to" in /*) ln -sf "$sysroot$to" "$link" ;; esac
		done
		cc="${CLANG:-clang} -fPIC --target=$arch-linux-gnu --sysroot=$sysroot --gcc-toolchain=$sysroot/usr"
		make -C "$src/src" -j"$jobs" amalg BUILDMODE=static HOST_CC="${HOST_CC:-cc}" CROSS= STATIC_CC="$cc" DYNAMIC_CC="$cc" \
			TARGET_LD="$cc -pie --ld-path=$(command -v "${LLD:-ld.lld}")" TARGET_AR="${LLVM_AR:-llvm-ar} rcus" \
			TARGET_STRIP="${LLVM_STRIP:-llvm-strip}" TARGET_LDFLAGS=-static-libgcc TARGET_SYS=Linux
		needed=$("${LLVM_READELF:-llvm-readelf}" -d "$src/src/luajit" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')
		for library in $needed; do
			case "$library" in
				libc.so.6 | libm.so.6 | libdl.so.2 | ld-linux-*) ;;
				*) echo "luajit.sh: $name needs $library" >&2; exit 1 ;;
			esac
		done
		cp "$src/src/luajit" "$out/$name"
		;;
	windows-x86_64)
		cross=${CROSS:-x86_64-w64-mingw32-}
		echo "1 24 \"$here/windows/luajit.manifest\"" >"$work/manifest.rc"
		"${cross}windres" "$work/manifest.rc" "$work/manifest.o"
		{ cat "$work/manifest.rc"; echo "1 ICON \"$here/windows/everything.ico\""; } >"$work/everything.rc"
		"${cross}windres" "$work/everything.rc" "$work/everything.o"
		make -C "$src/src" -j"$jobs" amalg BUILDMODE=static HOST_CC="${HOST_CC:-cc}" CROSS="$cross" TARGET_SYS=Windows TARGET_LDFLAGS=-nodefaultlibs \
			TARGET_XLIBS="$work/manifest.o -Wl,--start-group -lmingw32 -lgcc -lmingwex -lmsvcrt -lkernel32 -Wl,--end-group"
		cp "$src/src/luajit.exe" "$out/luajit.exe"
		"${cross}gcc" -O2 -Wall -s -mwindows -nodefaultlibs -I"$src/src" -o "$out/everything.exe" "$here/windows/everything.c" "$work/everything.o" "$src/src/libluajit.a" \
			-Wl,--start-group -lmingw32 -lgcc -lmingwex -lmsvcrt -lkernel32 -luser32 -lshell32 -lgdi32 -ldwmapi -ladvapi32 -Wl,--end-group
		;;
	*)
		echo "luajit.sh: unsupported target $target" >&2
		exit 1
		;;
esac
