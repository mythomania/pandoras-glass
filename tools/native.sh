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
#     llvm. ffmpeg and ffmpeg_small also need meson, nasm, patch and pkgconf.
#   windows-x86_64: with a cross compiler of MinGW-w64 on any system, whose name
#     begins with what CROSS says. Only the libraries that Lua uses there: win,
#     shut, harfbuzz, ffmpeg, rows and tls. They need nothing but what Windows has.
#     ffmpeg needs the same as above. ffmpeg_small can be built, too, but isn't used
#     there yet.
#
# JOBS: how many programs make starts at once, for ffmpeg and ffmpeg_small.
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
	# Its languages only if they are asked for, as they aren't in the repository: docs/windows.md
	windows-*) all="win shut harfbuzz ffmpeg rows tls colors" ;;
	*) all="zlib harfbuzz box3d ffmpeg ffmpeg_small rows tls colors languages" ;;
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
				-DSQLITE_API=*) set -- "$@" "-DSQLITE_API=__declspec(dllexport)" ;;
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

# Box3D (box3d). Without -ffp-contract=off, compilers for aarch64 join multiplications and additions, and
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

build_box3d() {
	build_box box3d 3
}

# FFmpeg with dav1d and zlib in it, as one library: its own ones need each other, and only public functions of all of them
# are exported. It has no devices, no network and nothing that writes, and it can open nothing by a name: descriptor 0 is the
# only file for it (fd_open in libavformat/file.c). Of the filters, only the calculation of bwdif is there, for comb.c. ffmpeg.patch says itself what it changes. Without --enable-gpl and --enable-nonfree, so the LGPL applies.
#
# There are two. ffmpeg has everything that reads and decodes, for films. ffmpeg_small has what pictures and songs need and is a
# quarter as large. docs/media.md says which one is used for what.
#
# make_ffmpeg <name> <exported> <flags for the compiler> <options for dav1d> <options for FFmpeg...>
make_ffmpeg() {
	library=$1 exported=$2 flags=$3 dav1d_options=$4
	shift 4
	arch=${target#*-}
	for name in zlib dav1d ffmpeg; do eval "$name=\$(fetch $name \"\$work\")"; done
	prefix=$work/prefix
	rm -rf "$prefix"
	mkdir -p "$prefix/include" "$prefix/lib"
	cd "$zlib"
	$cc -c -fPIC -O2 adler32.c crc32.c inffast.c inflate.c inftrees.c compress.c deflate.c trees.c uncompr.c zutil.c
	ar=ar cross_options=
	case "$target" in
		"$host") ;;
		windows-*)
			ar=${cross}ar
			cross_options="--enable-cross-compile --target-os=mingw32 --cross-prefix=$cross --enable-w32threads"
			# As shared does it. A compiler's own choice can need a library for threads that Windows doesn't have.
			set -- "$@" --extra-ldflags=-nodefaultlibs \
				--extra-libs="-Wl,--start-group -lmingw32 -lgcc -lmingwex -lmsvcrt -ladvapi32 -luser32 -lkernel32 -lbcrypt -Wl,--end-group"
			{
				printf "[binaries]\nc = '%s'\nar = '%s'\nstrip = '%s'\n" "$cc" "$ar" "$strip"
				printf "[host_machine]\nsystem = 'windows'\ncpu_family = '%s'\ncpu = '%s'\nendian = 'little'\n" "$arch" "$arch"
			} >"$work/cross"
			;;
		*)
			ar=llvm-ar
			cross_options="--enable-cross-compile --target-os=linux --nm=llvm-nm --ranlib=llvm-ranlib"
			{
				# meson tries what the compiler can do with warnings as errors, and then unused flags for the linker are one.
				printf "[binaries]\nc = ['%s']\nar = 'llvm-ar'\nstrip = 'llvm-strip'\n" \
					"$(echo "$cc" | sed "s/ -fuse-ld.*//; s/ /', '/g")"
				printf "[built-in options]\nc_link_args = ['-fuse-ld=lld', '-static-libgcc']\n"
				printf "[host_machine]\nsystem = 'linux'\ncpu_family = '%s'\ncpu = '%s'\nendian = 'little'\n" "$arch" "$arch"
			} >"$work/cross"
			;;
	esac
	$ar rcs "$prefix/lib/libz.a" ./*.o
	cp zlib.h zconf.h "$prefix/include"
	cd "$dav1d"
	rm -rf build
	meson setup build --prefix="$prefix" --libdir=lib --buildtype=release --default-library=static \
		-Denable_tools=false -Denable_tests=false $dav1d_options ${cross_options:+--cross-file="$work/cross"} >&2
	ninja -j "$jobs" -C build install >&2
	cd "$ffmpeg"
	patch -p1 <"$here/ffmpeg.patch" >&2
	PKG_CONFIG_LIBDIR=$prefix/lib/pkgconfig ./configure --cc="$cc" --ar=$ar --arch="$arch" $cross_options \
		--pkg-config=pkg-config --extra-cflags="-I$prefix/include$flags" --extra-ldflags="-L$prefix/lib" \
		--disable-autodetect --disable-programs --disable-doc --disable-debug --enable-pic --disable-avdevice "$@" >&2
	# FFmpeg keeps its options in the library, and with them the name of this temporary directory. Without it, the same compiler
	# makes the same bytes each time.
	sed -i "s,$work,.,g" config.h
	make -j "$jobs" >&2
	exported="$exported comb_*;"
	echo "{ global: $exported local: *; };" >"$work/public"
	case "$target" in
		windows-*)
			# The linker takes no such list for Windows, but one of all names, with those that aren't functions marked.
			names=$(echo "$exported" | tr -d ' \t\n' | sed 's/;$//; s/;/|/g; s/\*/[a-zA-Z0-9_]*/g')
			$cc -c -O2 -I. -I"$here/../data/c/ffmpeg" -o "$work/comb.o" "$here/comb.c"
			{
				echo EXPORTS
				${cross}nm -g --defined-only "$work/comb.o" lib*/lib*.a 2>/dev/null | sed -nE "s/^[0-9a-f]+ ([TDRB]) ($names)\$/\2 \1/p" |
					sed 's/ T$//; s/ [DRB]$/ DATA/' | sort -u
			} >"$work/public.def"
			set -- "$work/public.def"
			;;
		*) set -- -Wl,-Bsymbolic -Wl,-z,defs -Wl,--version-script="$work/public" ;;
	esac
	# -s: the names of what isn't exported are 2 MB.
	shared "lib$library.so" -Wl,-s "$@" -Wl,--gc-sections \
		-I. -I"$here/../data/c/ffmpeg" "$here/comb.c" \
		-Wl,--whole-archive libavformat/libavformat.a libavcodec/libavcodec.a libswscale/libswscale.a \
		libswresample/libswresample.a libavutil/libavutil.a -Wl,--no-whole-archive libavfilter/libavfilter.a \
		"$prefix/lib/libdav1d.a" "$prefix/lib/libz.a" -lm
	rm -r "$ffmpeg" "$dav1d" "$zlib"
}

build_ffmpeg() {
	make_ffmpeg ffmpeg "av_*; avcodec_*; avformat_*; avio_*; avsubtitle_*; avutil_*; sws_*; swscale_*; swr_*; swresample_*;" "" "" \
		--disable-filters --enable-filter=bwdif --disable-network --disable-encoders --disable-muxers --disable-hwaccels \
		--disable-protocols --enable-protocol=fd --enable-libdav1d --enable-zlib
}

# The linker leaves out what nothing leads to, so it exports only what lua/c/ffmpeg.lua calls. That binding is for both libraries:
# whatever is added to it has to be in this list, too.
SMALL_EXPORTS="av_free; av_freep; av_channel_layout_default; av_dict_*; av_find_best_stream; av_frame_*; av_get_pix_fmt_name;
	av_image_copy_to_buffer; av_image_fill_color; av_image_get_buffer_size; av_log_set_level; av_max_alloc; av_packet_*;
	av_pix_fmt_desc_get; av_read_frame; av_strerror; av_version_info; avcodec_*; avformat_close_input; avformat_find_stream_info;
	avformat_open_input; avformat_seek_file; avsubtitle_free; swr_*; sws_alloc_context; sws_free_context; sws_scale_frame;"
# HEIC and AVIF are HEVC and AV1 in MP4. mov, matroska and asf are here for songs, too.
SMALL_PICTURES="mjpeg png apng gif webp webp_anim tiff bmp hevc libdav1d fits jpeg2000 jpegls targa psd qoi dds exr hdr pcx pam pbm pgm
	pgmyuv ppm pfm phm sgi sunrast xbm xpm xwd dpx pictor photocd wbmp"
SMALL_SONGS="mp3float mp2float aac aac_latm flac opus vorbis alac wavpack ape ac3 eac3 wmav1 wmav2 pcm_s16le pcm_s16be pcm_s24le pcm_s24be
	pcm_s32le pcm_s32be pcm_f32le pcm_f64le pcm_u8 pcm_s8 pcm_alaw pcm_mulaw adpcm_ms adpcm_ima_wav"
SMALL_PICTURE_FILES="jpeg_mpf image_jpeg_pipe image_png_pipe apng gif image_gif_pipe image_webp_pipe webp_anim image_tiff_pipe image_bmp_pipe
	ico mov fits image2 image_j2k_pipe image_jpegls_pipe image_psd_pipe image_qoi_pipe image_dds_pipe image_exr_pipe image_hdr_pipe
	image_pcx_pipe image_pam_pipe image_pbm_pipe image_pgm_pipe image_pgmyuv_pipe image_ppm_pipe image_pfm_pipe image_phm_pipe
	image_sgi_pipe image_sunrast_pipe image_xbm_pipe image_xpm_pipe image_xwd_pipe image_dpx_pipe image_pictor_pipe image_photocd_pipe"
SMALL_SONG_FILES="mp3 flac ogg wav w64 aiff aac matroska asf ape wv ac3 eac3 caf"
SMALL_PARSERS="mjpeg png gif webp bmp hevc av1 jpeg2000 qoi pnm xbm xwd hdr dpx aac aac_latm mpegaudio flac opus vorbis ac3"
build_ffmpeg_small() {
	set --
	for each in $SMALL_PICTURES $SMALL_SONGS; do set -- "$@" --enable-decoder="$each"; done
	for each in $SMALL_PICTURE_FILES $SMALL_SONG_FILES; do set -- "$@" --enable-demuxer="$each"; done
	for each in $SMALL_PARSERS; do set -- "$@" --enable-parser="$each"; done
	make_ffmpeg ffmpeg_small "$SMALL_EXPORTS" " -fno-asynchronous-unwind-tables -fno-unwind-tables -ffunction-sections -fdata-sections" \
		-Dlogging=false --disable-everything --disable-network --disable-unstable --enable-small --enable-swresample --enable-avfilter \
		--enable-filter=bwdif --enable-protocol=fd --enable-libdav1d --enable-zlib "$@"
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

# SQLite as it is, with its public functions. One process has one thread for it. A write-ahead log is only stored as a whole
# when asked (WAL_SYNCHRONOUS=1); what that promises is in docs/store.md. The files are for this user only.
build_sqlite() {
	src=$(fetch sqlite "$work")
	shared libsqlite.so -fvisibility=hidden "-DSQLITE_API=__attribute__((visibility(\"default\")))" -DNDEBUG -DSQLITE_ENABLE_FTS5 \
		-DSQLITE_THREADSAFE=0 -DSQLITE_DEFAULT_WAL_SYNCHRONOUS=1 -DSQLITE_DEFAULT_FILE_PERMISSIONS=0600 \
		-DSQLITE_DEFAULT_MEMSTATUS=0 -DSQLITE_DQS=0 -DSQLITE_TRUSTED_SCHEMA=0 -DSQLITE_OMIT_LOAD_EXTENSION \
		-DSQLITE_OMIT_DEPRECATED -DSQLITE_OMIT_SHARED_CACHE -Wl,-z,defs "$src/sqlite3.c" -lm
}

# libwebp, libavif and libaom behind write.c, whose functions are all that is exported: it writes WebP, AVIF and GIF
# (docs/converting.md, section 7). It isn't built unless it's asked for by name, as it's too large to come with the program:
# tools/pictures.sh builds it on the person's computer. Of libaom there is only the encoder, for 8 bits. Nothing in it starts a
# thread. Needs cmake, nasm and perl, too.
#
# Builds are reproducible: stripped, and without the build directory in __FILE__ or in what libaom says of how it was built.
build_write() {
	[ "$target" = linux-x86_64 ] && [ "$host" = "$target" ] || { echo "native.sh: write can only be built on and for linux-x86_64 so far" >&2; exit 1; }
	for name in libwebp libaom libavif; do eval "$name=\$(fetch $name \"\$work\")"; done
	# A download that fails doesn't end this by itself.
	[ -e "$libwebp/src/webp/encode.h" ] && [ -e "$libaom/CMakeLists.txt" ] && [ -e "$libavif/include/avif/avif.h" ] ||
		{ echo "native.sh: the sources of write couldn't be fetched" >&2; exit 1; }
	flags="-O2 -fPIC -fvisibility=hidden -ffunction-sections -fdata-sections -DNDEBUG -ffile-prefix-map=$work=."
	mkdir "$work/webp" "$work/aom" "$work/avif" "$work/yuv"
	cd "$work/webp"
	# What needs more than every x86_64 processor has is in files of its own, and is only called where the processor has it.
	ls "$libwebp"/src/dec/*.c "$libwebp"/src/dsp/*.c "$libwebp"/src/enc/*.c "$libwebp"/src/utils/*.c "$libwebp"/src/mux/*.c "$libwebp"/sharpyuv/*.c |
		grep -v -e _sse41.c -e _avx2.c | xargs -P "$jobs" -n 8 $cc -c $flags -I"$libwebp" -DWEBP_HAVE_SSE41 -DWEBP_HAVE_AVX2
	$cc -c $flags -msse4.1 -I"$libwebp" "$libwebp"/src/dsp/*_sse41.c
	$cc -c $flags -mavx2 -I"$libwebp" "$libwebp"/src/dsp/*_avx2.c
	cd "$work/aom"
	# In the environment, as libaom keeps the options that cmake is given in the library.
	CFLAGS="-fvisibility=hidden -ffunction-sections -fdata-sections -ffile-prefix-map=$work=." cmake "$libaom" -DCMAKE_BUILD_TYPE=Release \
		-DCONFIG_PIC=1 -DENABLE_NASM=1 -DCONFIG_AV1_DECODER=0 -DCONFIG_AV1_HIGHBITDEPTH=0 -DCONFIG_MULTITHREAD=0 -DCONFIG_WEBM_IO=0 \
		-DCONFIG_LIBYUV=0 -DCONFIG_DENOISE=0 -DENABLE_DOCS=0 -DENABLE_EXAMPLES=0 -DENABLE_TESTS=0 -DENABLE_TOOLS=0 >&2
	make -j "$jobs" aom >&2
	cd "$work/avif"
	set --
	for each in "$libavif"/src/*.c; do
		case "${each##*/}" in codec_aom.c) ;; codec_*) continue ;; esac
		set -- "$@" "$each"
	done
	printf '%s\n' "$@" | xargs -P "$jobs" -n 4 $cc -c $flags -I"$libavif/include" -I"$libavif" -I"$libavif/third_party/libyuv/include" \
		-I"$libaom" -I"$work/aom" -DAVIF_CODEC_AOM=1 -DAVIF_CODEC_AOM_ENCODE=1
	# The part of libyuv that libavif has in it, for scaling, which it refers to.
	cd "$work/yuv"
	$cc -c $flags -I"$libavif/third_party/libyuv/include" "$libavif"/third_party/libyuv/source/*.c
	echo "{ global: write_*; local: *; };" >"$work/public"
	# -s: as for FFmpeg.
	shared libwrite.so -Wl,-s -Wl,--gc-sections -Wl,-Bsymbolic -Wl,-z,defs -Wl,--version-script="$work/public" -fvisibility=hidden \
		-DWRITE_WEBP -DWRITE_AVIF -I"$here/../data/c/write" -I"$libwebp/src" -I"$libavif/include" "$here/write.c" \
		"$work"/webp/*.o "$work"/avif/*.o "$work"/yuv/*.o "$work/aom/libaom.a" -lm
	rm -r "$libwebp" "$libaom" "$libavif" "$work/webp" "$work/aom" "$work/avif" "$work/yuv"
}

# Tree-sitter behind colors.c, whose functions are all that is exported, and what unpacks grammars.
build_colors() {
	src=$(fetch tree-sitter "$work")
	case "$target" in windows-*)
		# Its expressions are POSIX', which Windows' C library doesn't have, so musl's are in it. It takes one byte for one letter, as musl does it in Lua's locale.
		musl=$(fetch musl "$work")
		mkdir "$work/regex"
		cp "$musl"/src/regex/*.[ch] "$work/regex/"
		sed -e '/#include <features.h>/d' -e 's/#include <bits.alltypes.h>/#include <stddef.h>\ntypedef ptrdiff_t regoff_t;/' "$musl/include/regex.h" >"$work/regex/regex.h"
		printf '#include <stddef.h>\n#define hidden\n#define CHARCLASS_NAME_MAX 14\n#define RE_DUP_MAX 255\nstatic inline int one_letter(wchar_t *to, const char *from, size_t most) {\n\tif (!most) return -1;\n\tif (to) *to = (unsigned char)*from;\n\treturn *from != 0;\n}\n#define mbtowc one_letter\n' >"$work/regex/around.h"
		for each in regcomp regexec tre-mem; do sed -i '1i #include <stdlib.h>\n#include "around.h"' "$work/regex/$each.c"; done
		shared libcolors.so -std=gnu11 -I"$src/lib/include" -I"$src/lib/src" -I"$here/../data/c/colors" -I"$work/regex" -DTREE_SITTER_HIDE_SYMBOLS -DNDEBUG \
			"$src/lib/src/lib.c" "$here/colors.c" "$work/regex/regcomp.c" "$work/regex/regexec.c" "$work/regex/tre-mem.c"
		return
		;;
	esac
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
	case "$target" in windows-*)
		shared "languages/$language.so" -std=gnu11 -I"$dir" -I"$dir/.." -I"$dir/../include" -I"$dir/tree_sitter" -ffile-prefix-map="$work=." -Wl,--no-insert-timestamp "$dir/parser.c" "$@"
		$strip -s "$out/languages/$language.dll"
		(cd "$out/languages" && sha256sum "$language.dll" >>checksums.txt && gzip -9n "$language.dll")
		return
		;;
	esac
	shared "languages/$language.so" -std=c11 -D_DEFAULT_SOURCE -I"$dir" -I"$dir/.." -I"$dir/../include" -I"$dir/tree_sitter" -ffile-prefix-map="$work=." -Wl,-z,defs "$dir/parser.c" "$@"
	$strip -s "$out/languages/$language.so"
	gzip -9n <"$out/languages/$language.so" >"$out/languages/$language.so.gz"
	rm "$out/languages/$language.so"
}
build_languages() {
	mkdir -p "$out/languages"
	# Windows loads no library from memory, so there they're unpacked first, and compared with this: lua/writing/unpacking.lua
	rm -f "$out/languages/checksums.txt"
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
