-- Builds bin/'s LuaJIT from the pin in data/built_from_source/sources.txt.
--
--   bin/luajit lua/built_from_source/luajit.lua OUT-FOLDER [TARGET]
--
-- TARGET is the platform that this runs on if it isn't given. Beside the executable, each writes lua/jit/: the Lua files that belong to LuaJIT, unchanged,
-- for its options -jdump, -jv, -jp and -b. bin/luajit and bin/luajit-gnu tell it where they are; luajit.exe looks there itself. All targets share them:
-- jit.vmdef, which the build generates, is the same for each (if not, lua/built_from_source/vendored.lua verify fails).
--
--   linux-x86_64, linux-aarch64: on Alpine. Writes luajit-bin or luajit-aarch64-bin and the musl loader it is linked against (ld-musl-<arch>.so.1).
--     The executable stays dynamic because ffi.load needs dlopen, but needs no library besides that loader (which is also libc); started through the
--     shipped loader, it runs on any distro. Built on the other architecture, it is cross-compiled against an Alpine sysroot that apk installs into the
--     work folder.
--     Needs: build-base, curl; for a cross build also clang, lld, llvm.
--   linux-gnu-x86_64, linux-gnu-aarch64: writes luajit-gnu-bin or luajit-gnu-aarch64-bin, for programs that load a library built for glibc, such as a
--     graphics driver. It is started through the loader of the machine's own glibc, which has to be 2.19 or newer: it is linked against that version's
--     packages of Debian 8 (data/built_from_source/sources.txt), of which only libgcc's unwinder ends up in it.
--     Needs, on any Linux: a C compiler for programs that run there (cc, or what HOST_CC names), make, ar, tar, curl, clang, lld, llvm, or what CLANG, LLD
--     (ld.lld), LLVM_AR and LLVM_STRIP and LLVM_READELF name.
--     bin/luajit-gnu-bin was built with clang 21.1.8 and lld 22.0.0; clang 21.1.2 gives a few other bytes.
--   windows-x86_64: writes luajit.exe, which needs nothing but what Windows has, and pdog.exe, which starts the program without a console window.
--     Its manifest (lua/windows/packaged) makes paths UTF-8 and long, and has each screen's density told.
--     Needs, on any Linux: a C compiler for programs that run there (cc, or what HOST_CC names), make, curl, and a cross compiler of MinGW-w64, whose name
--     begins with what CROSS says.
local ROOT = arg[0]:match("^(.*)/lua/built_from_source/[^/]*$") or "."
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local programs = dofile(ROOT .. "/lua/script_host.lua")(ROOT, modules)
local sources = modules.load_file(ROOT .. "/lua/built_from_source/pinned_downloads.lua")()(programs)
local platforms = modules.load_file(ROOT .. "/lua/built_from_source/build_platforms.lua")()(programs)
local files, get, must = programs.files, programs.find_environment_variable, programs.run_or_fail
local here = programs.root .. "/data/built_from_source"

-- The libraries that a program asks for
local function needed(readelf, program)
	local all = {}
	for name in must({ readelf, "-d", program }, { output = "text" }):gmatch("%(NEEDED%)[^\n]*%[([^\n]*)%]") do all[#all + 1] = name end
	return all
end
local function loader_in(folder)
	local all = programs.list_names(folder, "^ld%-musl%-.*%.so%.1$")
	if #all ~= 1 then programs.fail(folder .. " has " .. #all .. " loaders of musl") end
	return folder .. "/" .. all[1]
end
-- What a link leads to, too
local function put(from, to)
	programs.replace_file(to, programs.read_file(from))
	assert(files.set_permissions(to, 493)) -- 0755
end
-- Without the disassemblers for processors that bin/ has no LuaJIT for
local function put_modules(source, out)
	programs.make_dirs(out .. "/lua/jit")
	for name in ("bc bcsave dis_arm64 dis_x64 dis_x86 dump p v vmdef zone"):gmatch("%S+") do
		local to = out .. "/lua/jit/" .. name .. ".lua"
		programs.replace_file(to, programs.read_file(source .. "/jit/" .. name .. ".lua"))
		assert(files.set_permissions(to, 420)) -- 0644
	end
end

local function build(out, target, work)
	local jobs = "-j" .. programs.count_available_processors()
	local source = sources.fetch("luajit", work) .. "/src"
	local function make(...) must({ "make", "-C", source, jobs, "amalg", ... }) end
	local gnu = target:match("^linux%-gnu%-(.*)$")
	local arch = gnu or target:match("^linux%-(.*)$")
	if gnu == "x86_64" or gnu == "aarch64" then
		local name = gnu == "x86_64" and "luajit-gnu-bin" or "luajit-gnu-" .. gnu .. "-bin"
		local sysroot = work .. "/sysroot"
		programs.make_dirs(sysroot)
		for _, package in ipairs({ "libc6", "libc6-dev", "libgcc-dev", "linux-libc-dev" }) do
			local folder = work .. "/" .. package
			programs.make_dirs(folder)
			must({ "ar", "x", sources.download(package .. "-" .. gnu, folder) }, { working_directory = folder })
			for _, data in ipairs(programs.list_names(folder, "^data%.tar%.")) do must({ "tar", "-xf", folder .. "/" .. data, "-C", sysroot }) end
		end
		-- The packages link to libraries by absolute paths.
		local function lead_inside(folder)
			for _, entry in ipairs(assert(files.list_directory(folder))) do
				local path = folder .. "/" .. entry.name
				if entry.file_type == "dir" then lead_inside(path)
				elseif entry.file_type == "link" then
					local to = assert(files.read_link(path))
					if to:sub(1, 1) == "/" then
						assert(files.remove_file_or_link(path))
						assert(files.create_link_without_sync(sysroot .. to, path))
					end
				end
			end
		end
		lead_inside(sysroot .. "/usr/lib")
		local cc = (get("CLANG") or "clang") .. " -fPIC --target=" .. gnu .. "-linux-gnu --sysroot=" .. sysroot .. " --gcc-toolchain=" .. sysroot .. "/usr"
		local linker = get("LLD") or "ld.lld"
		make("BUILDMODE=static", "HOST_CC=" .. (get("HOST_CC") or "cc"), "CROSS=", "STATIC_CC=" .. cc, "DYNAMIC_CC=" .. cc,
			"TARGET_LD=" .. cc .. " -pie --ld-path=" .. (programs.find_program(linker) or programs.fail("there is no " .. linker)), "TARGET_AR=" .. (get("LLVM_AR") or "llvm-ar") .. " rcus",
			"TARGET_STRIP=" .. (get("LLVM_STRIP") or "llvm-strip"), "TARGET_LDFLAGS=-static-libgcc", "TARGET_SYS=Linux")
		for _, library in ipairs(needed(get("LLVM_READELF") or "llvm-readelf", source .. "/luajit")) do
			if library ~= "libc.so.6" and library ~= "libm.so.6" and library ~= "libdl.so.2" and not library:find("^ld%-linux%-") then programs.fail(name .. " needs " .. library) end
		end
		put(source .. "/luajit", out .. "/" .. name)
	elseif target == "linux-x86_64" or target == "linux-aarch64" then
		local name = arch == "x86_64" and "luajit-bin" or "luajit-" .. arch .. "-bin"
		local loader, readelf
		if target == platforms.host() then
			make("TARGET_LDFLAGS=-static-libgcc")
			loader, readelf = loader_in("/lib"), "readelf"
		else
			local sysroot = platforms.sysroot(arch, work, { "musl-dev", "gcc" })
			local cc = "clang --target=" .. arch .. "-alpine-linux-musl --sysroot=" .. sysroot
			make("HOST_CC=cc", "CROSS=", "STATIC_CC=" .. cc, "DYNAMIC_CC=" .. cc .. " -fPIC", "TARGET_LD=" .. cc .. " -fuse-ld=lld",
				"TARGET_AR=llvm-ar rcus", "TARGET_STRIP=llvm-strip", "TARGET_LDFLAGS=-static-libgcc")
			loader, readelf = loader_in(sysroot .. "/lib"), "llvm-readelf"
		end
		local all = table.concat(needed(readelf, source .. "/luajit"), " ")
		if all ~= "libc.musl-" .. arch .. ".so.1" then programs.fail(name .. " needs " .. all) end
		put(source .. "/luajit", out .. "/" .. name)
		put(loader, out .. "/" .. loader:match("[^/]*$"))
	elseif target == "windows-x86_64" then
		local cross = get("CROSS") or "x86_64-w64-mingw32-"
		local manifest = '1 24 "' .. here .. '/windows/luajit.manifest"\n'
		programs.replace_file(work .. "/manifest.rc", manifest)
		must({ cross .. "windres", work .. "/manifest.rc", work .. "/manifest.o" })
		programs.replace_file(work .. "/pdog.rc", manifest .. '1 ICON "' .. here .. '/windows/pdog.ico"\n')
		must({ cross .. "windres", work .. "/pdog.rc", work .. "/pdog.o" })
		make("BUILDMODE=static", "HOST_CC=" .. (get("HOST_CC") or "cc"), "CROSS=" .. cross, "TARGET_SYS=Windows", "TARGET_LDFLAGS=-nodefaultlibs",
			"TARGET_XLIBS=" .. work .. "/manifest.o -Wl,--start-group -lmingw32 -lgcc -lmingwex -lmsvcrt -lkernel32 -Wl,--end-group")
		put(source .. "/luajit.exe", out .. "/luajit.exe")
		must({ cross .. "gcc", "-O2", "-Wall", "-s", "-mwindows", "-nodefaultlibs", "-I" .. source, "-o", out .. "/pdog.exe", here .. "/windows/pdog.c", work .. "/pdog.o", source .. "/libluajit.a",
			"-Wl,--start-group", "-lmingw32", "-lgcc", "-lmingwex", "-lmsvcrt", "-lkernel32", "-luser32", "-lshell32", "-lgdi32", "-ldwmapi", "-ladvapi32", "-Wl,--end-group" })
	else
		programs.fail("unsupported target " .. target)
	end
	put_modules(source, out)
end

programs.run_main_and_exit("luajit.lua", function()
	if not arg[1] then programs.fail("bin/luajit lua/built_from_source/luajit.lua OUT-FOLDER [TARGET]") end
	local out = platforms.folder(arg[1])
	programs.with_temporary_folder(function(work) build(out, arg[2] or platforms.host(), work) end)
end)
