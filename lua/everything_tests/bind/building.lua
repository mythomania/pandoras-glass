-- What the programs here that start others have in common. dofile(root .. "/lua/everything_tests/bind/building.lua")(root, own) -> programs, building
--   own: the program itself, from the root. Unless it runs apart from the person's folders, screen and network, it starts itself again so (lua/everything_tests/apart.lua)
--   programs: lua/programs.lua
--   building: compiler: `cc`, or what CC names. Those of the development shell (flake.nix) have what this needs
--     victim(out, more?): builds the library that attack.lua and cases.lua attack, without any C library
--     bind(words) -> the words that run lua/everything_tests/bind/run.lua with these, in this repository or in the one of `root`
--     asan_luajit(words) -> the words, and `set` of what programs.run takes, for the repository's LuaJIT for glibc with the AddressSanitizer of the compiler loaded before all
--       else: what a library that was built with -fsanitize=address does with memory is looked at, and all that is allocated and freed
return function(given, own)
	local programs = dofile(given .. "/lua/programs.lua")(given, dofile(given .. "/lua/sandbox.lua").modules(given .. "/lua/"))
	local root = programs.root
	if not programs.get("TESTS_APART") then programs.replace(programs.luajit({ root .. "/lua/everything_tests/apart.lua", unpack(programs.luajit({ root .. "/" .. own, unpack(arg) })) })) end
	local M = { compiler = programs.get("CC") or "cc" }
	function M.victim(out, more)
		programs.must({ M.compiler, "-O2", "-fPIC", "-ffreestanding", "-nostdinc", "-fno-stack-protector", "-w", "-shared", "-nostdlib", "-Wl,-soname=victim.so", more or "-DVICTIM",
			root .. "/data/tests/bind/victim.c", "-o", out })
	end
	function M.bind(words, other) return programs.luajit({ (other or root) .. "/lua/everything_tests/bind/run.lua", unpack(words) }) end
	local loader, luajit = "ld-linux-x86-64.so.2", "luajit-gnu-bin"
	if programs.arch == "arm64" then loader, luajit = "ld-linux-aarch64.so.1", "luajit-gnu-aarch64-bin" end
	local function file_of(name) return (programs.must({ M.compiler, "-print-file-name=" .. name }, { output = "text" }):gsub("\n$", "")) end
	function M.asan_luajit(words)
		local libc = assert(programs.files.realpath(file_of("libc.so.6")))
		return { libc:match("^(.*)/") .. "/" .. loader, root .. "/bin/" .. luajit, unpack(words) },
			{ LD_PRELOAD = file_of("libasan.so"), ASAN_OPTIONS = "detect_leaks=0:detect_stack_use_after_return=0" }
	end
	return programs, M
end
