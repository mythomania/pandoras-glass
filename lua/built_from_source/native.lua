-- Builds the native libraries of native/ from the pinned sources in data/built_from_source/sources.txt.
--
--   bin/luajit lua/built_from_source/native.lua OUT-FOLDER [TARGET [LIBRARY...]]
--
-- TARGET is the platform that this runs on if it isn't given.
--
--   linux-x86_64, linux-aarch64: on musl (Alpine): the bundled LuaJIT is a musl binary, and its loader is the one that dlopens these libraries. Built on the
--     other architecture, they are cross-compiled with clang against an Alpine sysroot that apk installs into the work folder.
--     Needs: build-base, curl; for a cross build also clang, lld, llvm. ffmpeg and ffmpeg_small also need meson, nasm, patch and pkgconf.
--   windows-x86_64: with a cross compiler of MinGW-w64 on any Linux, whose name begins with what CROSS says. Only the libraries that Lua uses there: win,
--     shut, harfbuzz, ffmpeg, sqlite and tls. They need nothing but what Windows has. ffmpeg needs the same as above. ffmpeg_small can be built, too, but
--     isn't used there yet.
--
-- JOBS: how many programs make starts at once, for ffmpeg and ffmpeg_small.
local ROOT = arg[0]:match("^(.*)/lua/built_from_source/[^/]*$") or "."
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local programs = dofile(ROOT .. "/lua/script_host.lua")(ROOT, modules)
local sources = modules.load_file(ROOT .. "/lua/built_from_source/pinned_downloads.lua")()(programs)
local platforms = modules.load_file(ROOT .. "/lua/built_from_source/build_platforms.lua")()(programs)
local must, read, write, make_dirs, remove_all = programs.run_or_fail, programs.read_file, programs.replace_file, programs.make_dirs, programs.remove_all
local headers = programs.root .. "/data/c"

local host = platforms.host()
local target = arg[2] or host
local is_windows = target:find("^windows%-") ~= nil
-- What compiles and links, each a list of words; what strips and archives. work: the folder for all that is only there meanwhile
local cc, cxx, strip, cross, out, work
local jobs = programs.find_environment_variable("JOBS") or ("%d"):format(programs.count_available_processors())

-- One list of what these are: words, or lists of them.
local function joined(...)
	local all = {}
	for _, one in ipairs({ ... }) do
		if type(one) == "table" then for _, word in ipairs(one) do all[#all + 1] = word end else all[#all + 1] = one end
	end
	return all
end
local function words(text)
	local all = {}
	for word in text:gmatch("%S+") do all[#all + 1] = word end
	return all
end
-- The paths of the files in a folder whose names fit, sorted by bytes
local function paths(folder, pattern)
	local all = programs.list_names(folder, pattern)
	for index, name in ipairs(all) do all[index] = folder .. "/" .. name end
	if #all == 0 then programs.fail("nothing in " .. folder .. " fits " .. pattern) end
	return all
end
-- What a build says goes to the standard error, as what this prints is for whoever starts it.
local function loud(folder) return { working_directory = folder, output = "error" } end

-- Makes a library whose soname is its file name. compiler: cc or cxx
local function shared(compiler, name, at, ...)
	local all = joined(...)
	if is_windows then
		-- Without the names of what isn't exported, and with the C library of Windows alone.
		local kept = {}
		for _, word in ipairs(all) do
			if word:find("^%-DHB_EXTERN=") then kept[#kept + 1] = "-DHB_EXTERN=__declspec(dllexport) extern"
			elseif word:find("^%-DSQLITE_API=") then kept[#kept + 1] = "-DSQLITE_API=__declspec(dllexport)"
			elseif not (word == "-lm" or word == "-DHAVE_PTHREAD" or word:find("^%-Wl,%-z,") or word:find("^%-fvisibility")) then kept[#kept + 1] = word end
		end
		local file = out .. "/" .. name:gsub("^lib", ""):gsub("%.so$", "") .. ".dll"
		must(joined(compiler, "-shared", "-O2", "-o", file, kept, "-nodefaultlibs", "-Wl,--start-group", "-lmingw32", "-lgcc", "-lmingwex", "-lmsvcrt", "-ladvapi32", "-luser32",
			"-lkernel32", "-lbcrypt", "-lws2_32", "-lcrypt32", "-Wl,--end-group"), { working_directory = at })
		return
	end
	must(joined(compiler, "-shared", "-fPIC", "-O2", "-Wl,-soname," .. name, "-o", out .. "/" .. name, all), { working_directory = at })
end

local build = {}

function build.zlib()
	shared(cc, "libz.so", sources.fetch("zlib", work), "-include", "unistd.h", words([[adler32.c compress.c crc32.c deflate.c gzclose.c gzlib.c gzread.c
		gzwrite.c infback.c inffast.c inflate.c inftrees.c trees.c uncompr.c zutil.c]]))
end

-- The single-file libharfbuzz (harfbuzz-world.cc) with its built-in OpenType and Unicode functions and the subsetter (hb-subset.h; unused here). Exports
-- exactly the public C API (HB_EXTERN). The C++ runtime is linked statically.
function build.harfbuzz()
	shared(cxx, "libharfbuzz.so", sources.fetch("harfbuzz", work), "-fno-exceptions", "-fno-rtti", "-fno-threadsafe-statics", "-DNDEBUG", "-DHB_HAS_SUBSET",
		"-DHAVE_PTHREAD", "-fvisibility=hidden", "-fvisibility-inlines-hidden",
		'-DHB_EXTERN=__attribute__((visibility("default"))) extern', "-Wl,-z,defs", "src/harfbuzz-world.cc")
end

-- Box3D (box3d). Without -ffp-contract=off, compilers for aarch64 join multiplications and additions, and the same simulation gives something else there than
-- on x86_64: "Cross-platform determinism is achieved on 64-bit platforms by using compiler flags", docs/simulation.md of both. Their assertions stay in, as
-- each access to one of their arrays has one (b2Array_Get in src/container.h): what a wrong claim lets through ends the program, instead of writing into what
-- lies next to the array.
local function build_box(name, letter)
	local source = sources.fetch(name, work)
	local files = programs.list_names(source .. "/src", "%.c$")
	for index, file in ipairs(files) do files[index] = "src/" .. file end
	shared(cc, "lib" .. name .. ".so", source, "-std=gnu17", "-ffp-contract=off", "-fvisibility=hidden", "-DNDEBUG", "-DB" .. letter .. "_ENABLE_ASSERT",
		"-D" .. name:upper() .. '_EXPORT=__attribute__((visibility("default")))', "-Iinclude", "-Isrc", "-Wl,-z,defs", files, "-lm")
end
function build.box3d() build_box("box3d", "3") end

-- FFmpeg with dav1d and zlib in it, as one library: its own ones need each other, and only public functions of all of them are exported. It has no devices, no
-- network and nothing that writes, and it can open nothing by a name: descriptor 0 is the only file for it (fd_open in libavformat/file.c). Of the filters,
-- only the calculation of bwdif is there, for comb.c. ffmpeg.patch says itself what it changes. Without --enable-gpl and --enable-nonfree, so the LGPL applies.
--
-- There are two. ffmpeg has everything that reads and decodes, for films. ffmpeg_small has what pictures and songs need and is a quarter as large.
-- docs/media.md says which one is used for what.
--
-- exported: patterns of names. flags: for the compiler, a text. dav1d_options, options: lists, the second for FFmpeg
local function make_ffmpeg(library, exported, flags, dav1d_options, options)
	local arch = target:match("%-(.*)$")
	local zlib, dav1d, ffmpeg = sources.fetch("zlib", work), sources.fetch("dav1d", work), sources.fetch("ffmpeg", work)
	local prefix = work .. "/prefix"
	remove_all(prefix)
	make_dirs(prefix .. "/include")
	make_dirs(prefix .. "/lib")
	must(joined(cc, "-c", "-fPIC", "-O2", words("adler32.c crc32.c inffast.c inflate.c inftrees.c compress.c deflate.c trees.c uncompr.c zutil.c")), { working_directory = zlib })
	local ar, cross_options = "ar", {}
	if is_windows then
		ar = cross .. "ar"
		cross_options = { "--enable-cross-compile", "--target-os=mingw32", "--cross-prefix=" .. cross, "--enable-w32threads" }
		-- As shared does it. A compiler's own choice can need a library for threads that Windows doesn't have.
		options = joined(options, "--extra-ldflags=-nodefaultlibs",
			"--extra-libs=-Wl,--start-group -lmingw32 -lgcc -lmingwex -lmsvcrt -ladvapi32 -luser32 -lkernel32 -lbcrypt -Wl,--end-group")
		write(work .. "/cross", ("[binaries]\nc = '%s'\nar = '%s'\nstrip = '%s'\n[host_machine]\nsystem = 'windows'\ncpu_family = '%s'\ncpu = '%s'\nendian = 'little'\n")
			:format(cc[1], ar, strip, arch, arch))
	elseif target ~= host then
		ar = "llvm-ar"
		cross_options = { "--enable-cross-compile", "--target-os=linux", "--nm=llvm-nm", "--ranlib=llvm-ranlib" }
		-- meson tries what the compiler can do with warnings as errors, and then unused flags for the linker are one.
		local only_compiler = {}
		for _, word in ipairs(cc) do
			if word:find("^%-fuse%-ld") then break end
			only_compiler[#only_compiler + 1] = "'" .. word .. "'"
		end
		write(work .. "/cross", ("[binaries]\nc = [%s]\nar = 'llvm-ar'\nstrip = 'llvm-strip'\n[built-in options]\nc_link_args = ['-fuse-ld=lld', '-static-libgcc']\n[host_machine]\nsystem = 'linux'\ncpu_family = '%s'\ncpu = '%s'\nendian = 'little'\n")
			:format(table.concat(only_compiler, ", "), arch, arch))
	end
	local objects = programs.list_names(zlib, "%.o$")
	for index, name in ipairs(objects) do objects[index] = "./" .. name end
	must(joined(ar, "rcs", prefix .. "/lib/libz.a", objects), { working_directory = zlib })
	for _, name in ipairs({ "zlib.h", "zconf.h" }) do programs.copy_all(zlib .. "/" .. name, prefix .. "/include/" .. name) end
	remove_all(dav1d .. "/build")
	must(joined("meson", "setup", "build", "--prefix=" .. prefix, "--libdir=lib", "--buildtype=release", "--default-library=static", "-Denable_tools=false", "-Denable_tests=false",
		dav1d_options, #cross_options > 0 and "--cross-file=" .. work .. "/cross" or {}), loud(dav1d))
	must({ "ninja", "-j", jobs, "-C", "build", "install" }, loud(dav1d))
	must({ "patch", "-p1" }, { working_directory = ffmpeg, output = "error", input = read(headers .. "/ffmpeg/source/ffmpeg.patch") })
	must(joined("./configure", "--cc=" .. table.concat(cc, " "), "--ar=" .. ar, "--arch=" .. arch, cross_options,
		"--pkg-config=pkg-config", "--extra-cflags=-I" .. prefix .. "/include" .. flags, "--extra-ldflags=-L" .. prefix .. "/lib",
		"--disable-autodetect", "--disable-programs", "--disable-doc", "--disable-debug", "--enable-pic", "--disable-avdevice", options),
		{ working_directory = ffmpeg, output = "error", environment_changes = { PKG_CONFIG_LIBDIR = prefix .. "/lib/pkgconfig" } })
	-- FFmpeg keeps its options in the library, and with them the name of this temporary folder. Without it, the same compiler makes the same bytes each time.
	write(ffmpeg .. "/config.h", (read(ffmpeg .. "/config.h"):gsub(work:gsub("%p", "%%%0"), ".")))
	must({ "make", "-j", jobs }, loud(ffmpeg))
	exported = joined(exported, "comb_*")
	write(work .. "/public", "{ global: " .. table.concat(exported, "; ") .. "; local: *; };\n")
	local ends
	if is_windows then
		-- The linker takes no such list for Windows, but one of all names, with those that aren't functions marked.
		must(joined(cc, "-c", "-O2", "-I.", "-I" .. headers .. "/ffmpeg", "-o", work .. "/comb.o", headers .. "/ffmpeg/source/comb.c"), { working_directory = ffmpeg })
		local archives = {}
		for _, folder in ipairs(programs.list_names(ffmpeg, "^lib")) do
			if programs.files.find_file_type(ffmpeg .. "/" .. folder) == "dir" then
				for _, name in ipairs(programs.list_names(ffmpeg .. "/" .. folder, "^lib.*%.a$")) do archives[#archives + 1] = folder .. "/" .. name end
			end
		end
		local function is_exported(name)
			for _, pattern in ipairs(exported) do if name:find("^" .. pattern:gsub("%*", "[%%w_]*") .. "$") then return true end end
			return false
		end
		-- What it doesn't know in an archive is no reason to stop.
		local _, listed = programs.run(joined(cross .. "nm", "-g", "--defined-only", work .. "/comb.o", archives), { working_directory = ffmpeg, output = "text", stderr = { work .. "/nm" } })
		local seen, names = {}, {}
		for kind, name in listed:gmatch("%f[^\n%z]%x+ ([TDRB]) ([%w_]+)%f[\r\n%z]") do
			local line = name .. (kind == "T" and "" or " DATA")
			if is_exported(name) and not seen[line] then seen[line], names[#names + 1] = true, line end
		end
		table.sort(names)
		write(work .. "/public.def", "EXPORTS\n" .. table.concat(names, "\n") .. "\n")
		ends = { work .. "/public.def" }
	else
		ends = { "-Wl,-Bsymbolic", "-Wl,-z,defs", "-Wl,--version-script=" .. work .. "/public" }
	end
	-- -s: the names of what isn't exported are 2 MB.
	shared(cc, "lib" .. library .. ".so", ffmpeg, "-Wl,-s", ends, "-Wl,--gc-sections", "-I.", "-I" .. headers .. "/ffmpeg", headers .. "/ffmpeg/source/comb.c",
		"-Wl,--whole-archive", "libavformat/libavformat.a", "libavcodec/libavcodec.a", "libswscale/libswscale.a",
		"libswresample/libswresample.a", "libavutil/libavutil.a", "-Wl,--no-whole-archive", "libavfilter/libavfilter.a",
		prefix .. "/lib/libdav1d.a", prefix .. "/lib/libz.a", "-lm")
	for _, folder in ipairs({ ffmpeg, dav1d, zlib }) do remove_all(folder) end
end

function build.ffmpeg()
	make_ffmpeg("ffmpeg", words("av_* avcodec_* avformat_* avio_* avsubtitle_* avutil_* sws_* swscale_* swr_* swresample_*"), "", {}, words([[
		--disable-filters --enable-filter=bwdif --disable-network --disable-encoders --disable-muxers --disable-hwaccels
		--disable-protocols --enable-protocol=fd --enable-libdav1d --enable-zlib]]))
end

-- The linker leaves out what nothing leads to, so it exports only what lua/c/ffmpeg.lua calls. That binding is for both libraries: whatever is added to it has
-- to be in this list, too.
local SMALL_EXPORTS = words([[av_free av_freep av_channel_layout_default av_dict_* av_find_best_stream av_frame_* av_get_pix_fmt_name
	av_image_copy_to_buffer av_image_fill_color av_image_get_buffer_size av_log_set_level av_max_alloc av_packet_*
	av_pix_fmt_desc_get av_read_frame av_strerror av_version_info avcodec_* avformat_close_input avformat_find_stream_info
	avformat_open_input avformat_seek_file avsubtitle_free swr_* sws_alloc_context sws_free_context sws_scale_frame]])
-- HEIC and AVIF are HEVC and AV1 in MP4. mov, matroska and asf are here for songs, too.
local SMALL = {
	-- Pictures, then songs
	{ "decoder", [[mjpeg png apng gif webp webp_anim tiff bmp hevc libdav1d fits jpeg2000 jpegls targa psd qoi dds exr hdr pcx pam pbm pgm
		pgmyuv ppm pfm phm sgi sunrast xbm xpm xwd dpx pictor photocd wbmp
		mp3float mp2float aac aac_latm flac opus vorbis alac wavpack ape ac3 eac3 wmav1 wmav2 pcm_s16le pcm_s16be pcm_s24le pcm_s24be
		pcm_s32le pcm_s32be pcm_f32le pcm_f64le pcm_u8 pcm_s8 pcm_alaw pcm_mulaw adpcm_ms adpcm_ima_wav]] },
	{ "demuxer", [[jpeg_mpf image_jpeg_pipe image_png_pipe apng gif image_gif_pipe image_webp_pipe webp_anim image_tiff_pipe image_bmp_pipe
		ico mov fits image2 image_j2k_pipe image_jpegls_pipe image_psd_pipe image_qoi_pipe image_dds_pipe image_exr_pipe image_hdr_pipe
		image_pcx_pipe image_pam_pipe image_pbm_pipe image_pgm_pipe image_pgmyuv_pipe image_ppm_pipe image_pfm_pipe image_phm_pipe
		image_sgi_pipe image_sunrast_pipe image_xbm_pipe image_xpm_pipe image_xwd_pipe image_dpx_pipe image_pictor_pipe image_photocd_pipe
		mp3 flac ogg wav w64 aiff aac matroska asf ape wv ac3 eac3 caf]] },
	{ "parser", "mjpeg png gif webp bmp hevc av1 jpeg2000 qoi pnm xbm xwd hdr dpx aac aac_latm mpegaudio flac opus vorbis ac3" },
}
function build.ffmpeg_small()
	local options = words([[--disable-everything --disable-network --disable-unstable --enable-small --enable-swresample --enable-avfilter
		--enable-filter=bwdif --enable-protocol=fd --enable-libdav1d --enable-zlib]])
	for _, one in ipairs(SMALL) do
		for _, name in ipairs(words(one[2])) do options[#options + 1] = "--enable-" .. one[1] .. "=" .. name end
	end
	make_ffmpeg("ffmpeg_small", SMALL_EXPORTS, " -fno-asynchronous-unwind-tables -fno-unwind-tables -ffunction-sections -fdata-sections", { "-Dlogging=false" }, options)
end

-- Mbed TLS behind tls.c, whose functions are all that is exported. Without MBEDTLS_NO_UDBL_DIVISION it needs a function of the compiler's own library.
-- tls_config.h says what is left out of it.
function build.tls()
	local source = sources.fetch("mbedtls", work)
	shared(cc, "libtls.so", nil, "-I" .. source .. "/include", "-I" .. source .. "/library", "-I" .. headers .. "/tls", "-I" .. source .. "/3rdparty/everest/include", "-I" .. source .. "/3rdparty/p256-m",
		"-fvisibility=hidden", "-DMBEDTLS_NO_UDBL_DIVISION", '-DMBEDTLS_USER_CONFIG_FILE="' .. headers .. '/tls/source/tls_config.h"', "-Wl,-z,defs", paths(source .. "/library", "%.c$"),
		source .. "/3rdparty/p256-m/p256-m_driver_entrypoints.c", source .. "/3rdparty/p256-m/p256-m/p256-m.c", headers .. "/tls/source/tls.c")
end

-- SQLite as it is, with its public functions, which Lua calls. data/c/sqlite/sqlite3.h is the header of the same version. One process has one thread for it. A
-- write-ahead log is only stored as a whole when asked (WAL_SYNCHRONOUS=1); what that promises is in docs/store.md. The files are for this user only.
function build.sqlite()
	shared(cc, "libsqlite.so", sources.fetch("sqlite", work), "-fvisibility=hidden", '-DSQLITE_API=__attribute__((visibility("default")))', "-DNDEBUG", "-DSQLITE_ENABLE_FTS5",
		"-DSQLITE_THREADSAFE=0", "-DSQLITE_DEFAULT_WAL_SYNCHRONOUS=1", "-DSQLITE_DEFAULT_FILE_PERMISSIONS=0600", "-DSQLITE_DEFAULT_MEMSTATUS=0", "-DSQLITE_DQS=0",
		"-DSQLITE_TRUSTED_SCHEMA=0", "-DSQLITE_OMIT_LOAD_EXTENSION", "-DSQLITE_OMIT_DEPRECATED", "-DSQLITE_OMIT_SHARED_CACHE", "-Wl,-z,defs", "sqlite3.c", "-lm")
end

-- Starts `command` with `most` of the files at a time, as many at once as JOBS says.
local function compile_all(command, most, all, at)
	local list = {}
	for first = 1, #all, most do list[#list + 1] = { command = joined(command, { unpack(all, first, math.min(first + most - 1, #all)) }), options = { working_directory = at } } end
	if not programs.run_all(list, tonumber(jobs)) then programs.fail(command[1] .. " failed") end
end

-- libwebp (with its muxer, which writes animations and metadata) and libavif (with libaom), which write WebP and AVIF (docs/converting.md, "Image, audio and video encoders"). They
-- aren't built unless they're asked for by name, as they're too large to come with the program: lua/built_from_source/image_encoder_build.lua builds them on the person's computer.
--
-- Builds are reproducible: stripped, and without the build folder in __FILE__ or in what libaom says of how it was built.
local function image_codec_compiler_flags()
	return { "-O2", "-fPIC", "-fvisibility=hidden", "-ffunction-sections", "-fdata-sections", "-DNDEBUG", "-ffile-prefix-map=" .. work .. "=." }
end

-- Links a library that exports only the symbols that match `exported`.
local function link_image_codec_library(name, exported, ...)
	write(work .. "/public", "{ global: " .. exported .. "; local: *; };\n")
	-- -s: as for FFmpeg.
	shared(cc, name, nil, "-Wl,-s", "-Wl,--gc-sections", "-Wl,-Bsymbolic", "-Wl,-z,defs", "-Wl,--version-script=" .. work .. "/public", ...)
end

function build.webp()
	if target ~= "linux-x86_64" or host ~= target then programs.fail("webp can only be built on and for linux-x86_64 so far") end
	local libwebp = sources.fetch("libwebp", work)
	local flags, webp = image_codec_compiler_flags(), work .. "/webp"
	make_dirs(webp)
	-- What needs more than every x86_64 processor has is in files of its own, and is only called where the processor has it.
	local usual = {}
	for _, folder in ipairs({ "sharpyuv", "src/dec", "src/dsp", "src/enc", "src/mux", "src/utils" }) do
		for _, path in ipairs(paths(libwebp .. "/" .. folder, "%.c$")) do
			if not path:find("_sse41%.c$") and not path:find("_avx2%.c$") then usual[#usual + 1] = path end
		end
	end
	compile_all(joined(cc, "-c", flags, "-I" .. libwebp, "-DWEBP_HAVE_SSE41", "-DWEBP_HAVE_AVX2", '-DWEBP_EXTERN=__attribute__((visibility("default"))) extern'), 8, usual, webp)
	must(joined(cc, "-c", flags, "-msse4.1", "-I" .. libwebp, paths(libwebp .. "/src/dsp", "_sse41%.c$")), { working_directory = webp })
	must(joined(cc, "-c", flags, "-mavx2", "-I" .. libwebp, paths(libwebp .. "/src/dsp", "_avx2%.c$")), { working_directory = webp })
	link_image_codec_library("libwebp.so", "WebP*", paths(webp, "%.o$"), "-lm")
	for _, folder in ipairs({ libwebp, webp }) do remove_all(folder) end
end

-- Of libaom there is only the encoder, for 8 bits. Nothing in it starts a thread. Needs cmake, nasm and perl, too.
function build.avif()
	if target ~= "linux-x86_64" or host ~= target then programs.fail("avif can only be built on and for linux-x86_64 so far") end
	local libaom, libavif = sources.fetch("libaom", work), sources.fetch("libavif", work)
	local flags, aom, avif, yuv = image_codec_compiler_flags(), work .. "/aom", work .. "/avif", work .. "/yuv"
	for _, folder in ipairs({ aom, avif, yuv }) do make_dirs(folder) end
	-- In the environment, as libaom keeps the options that cmake is given in the library.
	must({ "cmake", libaom, "-DCMAKE_BUILD_TYPE=Release",
		"-DCONFIG_PIC=1", "-DENABLE_NASM=1", "-DCONFIG_AV1_DECODER=0", "-DCONFIG_AV1_HIGHBITDEPTH=0", "-DCONFIG_MULTITHREAD=0", "-DCONFIG_WEBM_IO=0",
		"-DCONFIG_LIBYUV=0", "-DCONFIG_DENOISE=0", "-DENABLE_DOCS=0", "-DENABLE_EXAMPLES=0", "-DENABLE_TESTS=0", "-DENABLE_TOOLS=0" },
		{ working_directory = aom, output = "error", environment_changes = { CFLAGS = "-fvisibility=hidden -ffunction-sections -fdata-sections -ffile-prefix-map=" .. work .. "=." } })
	must({ "make", "-j", jobs, "aom" }, loud(aom))
	local without_codecs = {}
	for _, path in ipairs(paths(libavif .. "/src", "%.c$")) do
		local name = path:match("[^/]*$")
		if name == "codec_aom.c" or not name:find("^codec_") then without_codecs[#without_codecs + 1] = path end
	end
	compile_all(joined(cc, "-c", flags, "-I" .. libavif .. "/include", "-I" .. libavif, "-I" .. libavif .. "/third_party/libyuv/include",
		"-I" .. libaom, "-I" .. aom, "-DAVIF_CODEC_AOM=1", "-DAVIF_CODEC_AOM_ENCODE=1", "-DAVIF_DLL", "-DAVIF_BUILDING_SHARED_LIBS"), 4, without_codecs, avif)
	-- The part of libyuv that libavif has in it, for scaling, which it refers to.
	must(joined(cc, "-c", flags, "-I" .. libavif .. "/third_party/libyuv/include", paths(libavif .. "/third_party/libyuv/source", "%.c$")), { working_directory = yuv })
	link_image_codec_library("libavif.so", "avif*", paths(avif, "%.o$"), paths(yuv, "%.o$"), aom .. "/libaom.a", "-lm")
	for _, folder in ipairs({ libaom, libavif, aom, avif, yuv }) do remove_all(folder) end
end

-- Tree-sitter behind colors.c, whose functions are all that is exported, and what unpacks grammars.
function build.colors()
	local source = sources.fetch("tree-sitter", work)
	local tree = { "-I" .. source .. "/lib/include", "-I" .. source .. "/lib/src", "-I" .. headers .. "/colors" }
	if is_windows then
		-- Its expressions are POSIX', which Windows' C library doesn't have, so musl's are in it. It takes one byte for one letter, as musl does it in Lua's locale.
		local musl, regex = sources.fetch("musl", work), work .. "/regex"
		make_dirs(regex)
		for _, name in ipairs(programs.list_names(musl .. "/src/regex", "%.[ch]$")) do programs.copy_all(musl .. "/src/regex/" .. name, regex .. "/" .. name) end
		local head = {}
		for line in read(musl .. "/include/regex.h"):gmatch("[^\n]*\n") do
			if not line:find("#include <features.h>", 1, true) then head[#head + 1] = line:gsub("#include <bits.alltypes%.h>", "#include <stddef.h>\ntypedef ptrdiff_t regoff_t;") end
		end
		write(regex .. "/regex.h", table.concat(head))
		write(regex .. "/around.h", [[
#include <stddef.h>
#define hidden
#define CHARCLASS_NAME_MAX 14
#define RE_DUP_MAX 255
static inline int one_letter(wchar_t *to, const char *from, size_t most) {
	if (!most) return -1;
	if (to) *to = (unsigned char)*from;
	return *from != 0;
}
#define mbtowc one_letter
]])
		for _, name in ipairs({ "regcomp.c", "regexec.c", "tre-mem.c" }) do write(regex .. "/" .. name, '#include <stdlib.h>\n#include "around.h"\n' .. read(regex .. "/" .. name)) end
		shared(cc, "libcolors.so", nil, "-std=gnu11", tree, "-I" .. regex, "-DTREE_SITTER_HIDE_SYMBOLS", "-DNDEBUG",
			source .. "/lib/src/lib.c", headers .. "/colors/source/colors.c", regex .. "/regcomp.c", regex .. "/regexec.c", regex .. "/tre-mem.c")
		return
	end
	local zlib, unpacking = sources.fetch("zlib", work), {}
	for index, name in ipairs(words("adler32.c crc32.c inflate.c inffast.c inftrees.c zutil.c")) do unpacking[index] = zlib .. "/" .. name end
	shared(cc, "libcolors.so", nil, "-std=gnu11", "-idirafter", headers .. "/linux/" .. target:match("^linux%-(.*)$"), "-idirafter", headers .. "/linux", tree, "-I" .. zlib, "-fvisibility=hidden",
		"-DTREE_SITTER_HIDE_SYMBOLS", "-DNDEBUG", "-Wl,-z,defs", source .. "/lib/src/lib.c", headers .. "/colors/source/colors.c", unpacking)
end

-- Grammars, each a library of its own in languages/, packed, for libcolors.so to load: what they consist of is mostly numbers that repeat, so all take 13 MB
-- instead of 150. parser.c is generated, and with most there is a scanner.c that somebody wrote. What is said about each language, with these names, is in
-- lua/writing/languages.lua, and its queries are in data/languages.
--
-- Most come from arborium (https://github.com/bearcove/arborium), which looks after a collection of them. Not from there: Rust, as its is twice as large and
-- says nothing about its license; Markdown, as it has no grammar for what is within a line; and Jinja2.
--
-- Builds are reproducible: stripped, as symbols contain names of temporary files; without the build folder in __FILE__; and gzip -n.
local function build_language(language, folder, ...)
	local more = { ... }
	for _, scanner in ipairs({ folder .. "/scanner.c", folder .. "/../scanner.c" }) do
		if programs.files.find_file_type(scanner) == "file" then more[#more + 1] = scanner end
	end
	local includes = { "-I" .. folder, "-I" .. folder .. "/..", "-I" .. folder .. "/../include", "-I" .. folder .. "/tree_sitter", "-ffile-prefix-map=" .. work .. "=." }
	local into, name = out .. "/languages", language .. (is_windows and ".dll" or ".so")
	if is_windows then
		shared(cc, "languages/" .. language .. ".so", nil, "-std=gnu11", includes, "-Wl,--no-insert-timestamp", folder .. "/parser.c", more)
	else
		shared(cc, "languages/" .. language .. ".so", nil, "-std=c11", "-D_DEFAULT_SOURCE", includes, "-Wl,-z,defs", folder .. "/parser.c", more)
	end
	must({ strip, "-s", into .. "/" .. name })
	if is_windows then programs.append_to_file(into .. "/checksums.txt", programs.sha256_hex_from_file(into .. "/" .. name) .. "  " .. name .. "\n") end
	must({ "gzip", "-9nc" }, { input = read(into .. "/" .. name), output = { into .. "/" .. name .. ".gz" } })
	remove_all(into .. "/" .. name)
end
function build.languages()
	make_dirs(out .. "/languages")
	-- Windows loads no library from memory, so there they're unpacked first, and compared with this: lua/writing/grammar_unpacker.lua
	remove_all(out .. "/languages/checksums.txt")
	for _, name in ipairs(sources.names("^arborium%-(.*)$")) do
		local source = sources.fetch("arborium-" .. name, work)
		build_language(name, source .. "/grammar/src")
		remove_all(source)
	end
	build_language("rust", sources.fetch("tree-sitter-rust", work) .. "/src")
	local markdown = sources.fetch("tree-sitter-markdown", work)
	build_language("markdown", markdown .. "/tree-sitter-markdown/src")
	build_language("markdown_inline", markdown .. "/tree-sitter-markdown-inline/src")
	local jinja2 = work .. "/jinja2/src"
	make_dirs(jinja2)
	for _, name in ipairs({ "jinja2-parser", "jinja2-scanner" }) do
		local file = sources.download(name, work)
		programs.copy_all(file, jinja2 .. "/" .. file:match("[^/]*$"))
	end
	build_language("jinja2", jinja2, "-I" .. markdown .. "/tree-sitter-markdown/src")
end

-- What Lua needs of Windows, data/c/win/source.
function build.win()
	shared(cc, "libwin.so", nil, "-std=gnu17", "-I" .. headers .. "/win", paths(headers .. "/win/source", "%.c$"), words([[-lmswsock -lshell32 -lshlwapi -lole32 -loleaut32 -luuid -luserenv -lgdi32 -limm32
		-ldwmapi -lntdll]]))
end

-- The inside of a process that is shut in on Windows. Nothing here may need user32.dll, which such a process can't load.
function build.shut()
	shared(cc, "libshut.so", nil, "-std=gnu17", "-I" .. headers .. "/shut", headers .. "/shut/source/shut.c")
end

programs.run_main_and_exit("native.lua", function()
	if not arg[1] then programs.fail("bin/luajit lua/built_from_source/native.lua OUT-FOLDER [TARGET [LIBRARY...]]") end
	local libraries = { unpack(arg, 3) }
	-- Its languages only if they are asked for, as they aren't in the repository: docs/windows.md
	if #libraries == 0 then libraries = words(is_windows and "win shut harfbuzz ffmpeg sqlite tls colors" or "zlib harfbuzz box3d ffmpeg ffmpeg_small sqlite tls colors languages") end
	for _, library in ipairs(libraries) do if not build[library] then programs.fail("there is no library " .. library) end end
	out = platforms.folder(arg[1])
	programs.with_temporary_folder(function(folder)
		work = folder
		if target == host and host:find("^linux%-") then
			cc, cxx, strip = { "cc" }, { "c++", "-static-libgcc", "-static-libstdc++" }, "strip"
		elseif target == "linux-x86_64" or target == "linux-aarch64" then
			local arch = target:match("^linux%-(.*)$")
			local flags = { "--target=" .. arch .. "-alpine-linux-musl", "--sysroot=" .. platforms.sysroot(arch, work, { "musl-dev", "gcc", "g++" }), "-fuse-ld=lld", "-static-libgcc" }
			cc, cxx, strip = joined("clang", flags), joined("clang++", flags, "-static-libstdc++"), "llvm-strip"
		elseif target == "windows-x86_64" then
			cross = programs.find_environment_variable("CROSS") or "x86_64-w64-mingw32-"
			cc, cxx, strip = { cross .. "gcc" }, { cross .. "g++" }, cross .. "strip"
		else
			programs.fail("unsupported target " .. target)
		end
		for _, library in ipairs(libraries) do
			io.stderr:write("building ", library, "\n")
			build[library]()
		end
		for _, ending in ipairs({ "%.so$", "%.dll$" }) do
			for _, name in ipairs(programs.list_names(out, ending)) do must(joined(strip, ending == "%.so$" and "-S" or {}, out .. "/" .. name)) end
		end
	end)
end)
