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
#     llvm. ffmpeg also needs meson, nasm, patch and pkgconf.
#   windows-x86_64: with a cross compiler of MinGW-w64 on any system, whose name
#     begins with what CROSS says. Only the libraries that Lua uses there: win,
#     shut, harfbuzz, ffmpeg, rows and tls. They need nothing but what Windows has. ffmpeg needs the same as above.
#
# JOBS: how many programs make starts at once, for ffmpeg.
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
case "$target" in
	windows-*) all="win shut harfbuzz ffmpeg rows tls" ;;
	*) all="zlib harfbuzz box2d box3d ffmpeg rows tls colors languages" ;;
esac
libs=${*:-$all}

mkdir -p "$out"
out=$(cd "$out" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
jobs=${JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2)}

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
	windows-x86_64)
		cross=${CROSS:-x86_64-w64-mingw32-}
		cc=${cross}gcc cxx=${cross}g++ strip=${cross}strip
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
	case "$target" in windows-*)
		name=${name#lib}
		# Without the names of what isn't exported, and with the C library of Windows alone.
		for given; do
			shift
			case "$given" in
				-lm | -Wl,-z,* | -DHAVE_PTHREAD | -fvisibility*) ;;
				-DHB_EXTERN=*) set -- "$@" "-DHB_EXTERN=__declspec(dllexport) extern" ;;
				*) set -- "$@" "$given" ;;
			esac
		done
		$compiler -shared -O2 -o "$out/${name%.so}.dll" "$@" -nodefaultlibs -Wl,--start-group -lmingw32 -lgcc -lmingwex -lmsvcrt -ladvapi32 -luser32 \
			-lkernel32 -lbcrypt -lws2_32 -lcrypt32 -Wl,--end-group
		return
		;;
	esac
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

# Box2D and Box3D (box2d, box3d). Without -ffp-contract=off, compilers for aarch64 join multiplications and additions, and
# the same simulation gives something else there than on x86_64: "Cross-platform determinism is achieved on 64-bit
# platforms by using compiler flags", docs/simulation.md of both. Their assertions stay in, as each access to one of their
# arrays has one (b2Array_Get in src/container.h): what a wrong claim lets through ends the program, instead of writing
# into what lies next to the array.
build_box() {
	name=$1 letter=$2
	src=$(fetch "$name" "$work")
	upper=$(echo "$name" | tr '[:lower:]' '[:upper:]')
	cd "$src"
	shared "lib$name.so" -std=gnu17 -ffp-contract=off -fvisibility=hidden -DNDEBUG "-DB${letter}_ENABLE_ASSERT" \
		"-D${upper}_EXPORT=__attribute__((visibility(\"default\")))" -Iinclude -Isrc -Wl,-z,defs src/*.c -lm
}

build_box2d() {
	build_box box2d 2
}

build_box3d() {
	build_box box3d 3
}

# FFmpeg with dav1d and zlib in it, as one library: its own ones need each other, and only the public functions of all of
# them are exported. What reads and decodes is all there, but no devices, network, or anything that writes, and it can open
# nothing by a name: descriptor 0 is the only file for it (fd_open in libavformat/file.c). Of the filters, only the
# calculation of bwdif is there, for comb.c. ffmpeg.patch says itself what it changes. Without --enable-gpl and
# --enable-nonfree, so the LGPL applies.
build_ffmpeg() {
	arch=${target#*-} system=${target%%-*}
	for name in zlib dav1d ffmpeg; do eval "$name=\$(fetch $name \"\$work\")"; done
	prefix=$work/prefix
	mkdir -p "$prefix/include" "$prefix/lib"
	cd "$zlib"
	$cc -c -fPIC -O2 adler32.c crc32.c inffast.c inflate.c inftrees.c compress.c deflate.c trees.c uncompr.c zutil.c
	ar=ar cross= ld= libs=
	if [ "$system" = windows ]; then
		ar=${CROSS:-x86_64-w64-mingw32-}ar
		cross="--enable-cross-compile --target-os=mingw32 --cross-prefix=${CROSS:-x86_64-w64-mingw32-} --enable-w32threads"
		# As shared does it. A compiler's own choice can need a library for threads that Windows doesn't have.
		ld=-nodefaultlibs libs="-Wl,--start-group -lmingw32 -lgcc -lmingwex -lmsvcrt -ladvapi32 -luser32 -lkernel32 -lbcrypt -Wl,--end-group"
		{
			printf "[binaries]\nc = '%s'\nar = '%s'\nstrip = '%s'\n" "$cc" "$ar" "$strip"
			printf "[host_machine]\nsystem = 'windows'\ncpu_family = '%s'\ncpu = '%s'\nendian = 'little'\n" "$arch" "$arch"
		} >"$work/cross"
	elif [ "$target" != "$host" ]; then
		ar=llvm-ar
		cross="--enable-cross-compile --target-os=linux --nm=llvm-nm --ranlib=llvm-ranlib"
		{
			# meson tries what the compiler can do with warnings as errors, and then unused flags for the linker are one.
			printf "[binaries]\nc = ['%s']\nar = 'llvm-ar'\nstrip = 'llvm-strip'\n" \
				"$(echo "$cc" | sed "s/ -fuse-ld.*//; s/ /', '/g")"
			printf "[built-in options]\nc_link_args = ['-fuse-ld=lld', '-static-libgcc']\n"
			printf "[host_machine]\nsystem = 'linux'\ncpu_family = '%s'\ncpu = '%s'\nendian = 'little'\n" "$arch" "$arch"
		} >"$work/cross"
	fi
	$ar rcs "$prefix/lib/libz.a" ./*.o
	cp zlib.h zconf.h "$prefix/include"
	cd "$dav1d"
	meson setup build --prefix="$prefix" --libdir=lib --buildtype=release --default-library=static \
		-Denable_tools=false -Denable_tests=false ${cross:+--cross-file="$work/cross"} >&2
	ninja -j "$jobs" -C build install >&2
	cd "$ffmpeg"
	patch -p1 <"$here/ffmpeg.patch" >&2
	PKG_CONFIG_LIBDIR=$prefix/lib/pkgconfig ./configure --cc="$cc" --ar=$ar --arch="$arch" $cross \
		--pkg-config=pkg-config --extra-cflags="-I$prefix/include" --extra-ldflags="-L$prefix/lib $ld" --extra-libs="$libs" \
		--disable-autodetect --disable-programs --disable-doc --disable-debug --enable-pic \
		--disable-avdevice --disable-filters --enable-filter=bwdif --disable-network --disable-encoders --disable-muxers --disable-hwaccels \
		--disable-protocols --enable-protocol=fd --enable-libdav1d --enable-zlib >&2
	make -j "$jobs" >&2
	echo "{ global: av_*; avcodec_*; avformat_*; avio_*; avsubtitle_*; avutil_*; sws_*; swscale_*; swr_*; swresample_*;
		comb_*;
		local: *; };" >"$work/public"
	exported="-Wl,-Bsymbolic -Wl,-z,defs -Wl,--version-script=$work/public"
	if [ "$system" = windows ]; then
		$cc -c -O2 -I. -I"$here/../data/c/ffmpeg" -o "$work/comb.o" "$here/comb.c"
		{ echo EXPORTS; ${CROSS:-x86_64-w64-mingw32-}nm -g --defined-only "$work/comb.o" lib*/lib*.a 2>/dev/null | sed -nE 's/^[0-9a-f]+ ([TDRB]) ((av|avcodec|avformat|avio|avsubtitle|avutil|sws|swscale|swr|swresample|comb)_[a-zA-Z0-9_]*)$/\2 \1/p' \
			| sed 's/ T$//; s/ [DRB]$/ DATA/' | sort -u; } >"$work/public.def"
		exported=$work/public.def
	fi
	# -s: the names of what isn't exported are 2 MB.
	shared libffmpeg.so -Wl,-s $exported -Wl,--gc-sections \
		-I. -I"$here/../data/c/ffmpeg" "$here/comb.c" \
		-Wl,--whole-archive libavformat/libavformat.a libavcodec/libavcodec.a libswscale/libswscale.a \
		libswresample/libswresample.a libavutil/libavutil.a -Wl,--no-whole-archive libavfilter/libavfilter.a \
		"$prefix/lib/libdav1d.a" "$prefix/lib/libz.a" -lm
}

# Mbed TLS behind tls.c, whose functions are all that is exported. Without MBEDTLS_NO_UDBL_DIVISION it needs a function of the
# compiler's own library. tls_config.h says what is left out of it.
build_tls() {
	src=$(fetch mbedtls "$work")
	shared libtls.so -I"$src/include" -I"$src/library" -I"$here/../data/c/tls" -I"$src/3rdparty/everest/include" -I"$src/3rdparty/p256-m" \
		-fvisibility=hidden -DMBEDTLS_NO_UDBL_DIVISION "-DMBEDTLS_USER_CONFIG_FILE=\"$here/tls_config.h\"" -Wl,-z,defs "$src"/library/*.c \
		"$src/3rdparty/p256-m/p256-m_driver_entrypoints.c" "$src/3rdparty/p256-m/p256-m/p256-m.c" "$here/tls.c"
}

# SQLite behind rows.c, whose functions are all that is exported. One process has one thread for it. A write-ahead log is
# only stored as a whole when asked (WAL_SYNCHRONOUS=1); what that promises is in docs/store.md. The files are for this
# user only.
build_rows() {
	src=$(fetch sqlite "$work")
	shared librows.so -I"$src" -I"$here/../data/c/rows" -fvisibility=hidden -DNDEBUG -DSQLITE_ENABLE_FTS5 \
		-DSQLITE_THREADSAFE=0 -DSQLITE_DEFAULT_WAL_SYNCHRONOUS=1 -DSQLITE_DEFAULT_FILE_PERMISSIONS=0600 \
		-DSQLITE_DEFAULT_MEMSTATUS=0 -DSQLITE_DQS=0 -DSQLITE_TRUSTED_SCHEMA=0 -DSQLITE_OMIT_LOAD_EXTENSION \
		-DSQLITE_OMIT_DEPRECATED -DSQLITE_OMIT_SHARED_CACHE -Wl,-z,defs "$src/sqlite3.c" "$here/rows.c" -lm
}

# Tree-sitter behind colors.c, whose functions are all that is exported, and what unpacks grammars.
build_colors() {
	src=$(fetch tree-sitter "$work")
	z=$(fetch zlib "$work")
	shared libcolors.so -std=gnu11 -idirafter "$here/../data/c/linux/${target#linux-}" -idirafter "$here/../data/c/linux" -I"$src/lib/include" -I"$src/lib/src" -I"$here/../data/c/colors" -I"$z" -fvisibility=hidden -DTREE_SITTER_HIDE_SYMBOLS -DNDEBUG \
		-Wl,-z,defs "$src/lib/src/lib.c" "$here/colors.c" "$z/adler32.c" "$z/crc32.c" "$z/inflate.c" "$z/inffast.c" "$z/inftrees.c" "$z/zutil.c"
}

# Grammars, each a library of its own in languages/, packed, for libcolors.so to load: what they consist of is mostly numbers that
# repeat, so all take 13 MB instead of 150. parser.c is generated, and with most there is a scanner.c that somebody wrote. What is said about each language, with these names, is
# in lua/writing/languages.lua, and its queries are in data/languages.
#
# Most come from arborium (https://github.com/bearcove/arborium), which looks after a collection of them. Not from there: Rust, as its is twice as large
# and says nothing about its license; Markdown, as it has no grammar for what is within a line; and Jinja2.
#
# Builds are reproducible: stripped, as symbols contain names of temporary files; without the build directory in __FILE__; and gzip -n.
build_language() {
	language=$1 dir=$2
	shift 2
	[ ! -f "$dir/scanner.c" ] || set -- "$@" "$dir/scanner.c"
	[ ! -f "$dir/../scanner.c" ] || set -- "$@" "$dir/../scanner.c"
	shared "languages/$language.so" -std=c11 -D_DEFAULT_SOURCE -I"$dir" -I"$dir/.." -I"$dir/../include" -I"$dir/tree_sitter" -ffile-prefix-map="$work=." -Wl,-z,defs "$dir/parser.c" "$@"
	$strip -s "$out/languages/$language.so"
	gzip -9n <"$out/languages/$language.so" >"$out/languages/$language.so.gz"
	rm "$out/languages/$language.so"
}
build_languages() {
	mkdir -p "$out/languages"
	for each in $(sed -n 's/^arborium-\([^ ]*\) .*/\1/p' "$here/sources.txt"); do
		src=$(fetch "arborium-$each" "$work")
		build_language "$each" "$src/grammar/src"
		rm -r "$src"
	done
	src=$(fetch tree-sitter-rust "$work")
	build_language rust "$src/src"
	src=$(fetch tree-sitter-markdown "$work")
	build_language markdown "$src/tree-sitter-markdown/src"
	build_language markdown_inline "$src/tree-sitter-markdown-inline/src"
	mkdir -p "$work/jinja2/src"
	cp "$(download jinja2-parser "$work")" "$(download jinja2-scanner "$work")" "$work/jinja2/src/"
	build_language jinja2 "$work/jinja2/src" -I"$src/tree-sitter-markdown/src"
}

# What Lua needs of Windows, tools/win.
build_win() {
	set -- "$here"/win/*.c
	shared libwin.so -std=gnu17 -I"$here/../data/c/win" "$@" -lmswsock -lshell32 -lshlwapi -lole32 -loleaut32 -luuid -luserenv -lgdi32 -limm32 \
		-ldwmapi -lntdll
}

# The inside of a process that is shut in on Windows. Nothing here may need user32.dll, which such a process can't load.
build_shut() {
	shared libshut.so -std=gnu17 -I"$here/../data/c/shut" "$here/shut.c"
}

for lib in $libs; do
	echo "building $lib" >&2
	( "build_$lib" )
done
for f in "$out"/*.so "$out"/*.dll; do
	[ ! -e "$f" ] || case "$f" in *.dll) $strip "$f" ;; *) $strip -S "$f" ;; esac
done
