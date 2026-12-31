-- One of the longer tests of lua/bind that starts others or needs a compiler, for lua/pdog_tests/all.lua:
--
--   bin/luajit lua/pdog_tests/bind/one.lua victims <folder>: builds victim.so and reuse.so there, which the others take from it
--   bin/luajit lua/pdog_tests/bind/one.lua attack <folder> <first seed> <last seed>
--   bin/luajit lua/pdog_tests/bind/one.lua cases <folder>
--   bin/luajit lua/pdog_tests/bind/one.lua layouts <library>: what the header reader says of a library's headers, against the compiler
--   bin/luajit lua/pdog_tests/bind/one.lua any <library> <first seed> <last seed>
--   bin/luajit lua/pdog_tests/bind/one.lua random <first seed> <last seed> [root]: looks for wrong rules in lua/bind/call_plan_builder.lua, with libraries and programs that nobody wrote: see random.lua.
--     Prints each seed that something is wrong with, and what. root: another copy of the repository, to test that
local ROOT = arg[0]:match("^(.*)/lua/pdog_tests/[^/]*/[^/]*$") or "."
local programs, building = dofile(ROOT .. "/lua/pdog_tests/bind/building.lua")(ROOT, "lua/pdog_tests/bind/one.lua")
local root, files = programs.root, programs.files
local architecture = programs.arch == "arm64" and "aarch64" or "x86_64"

-- What a program that failed printed is all that is said.
local function run(words, how)
	how = how or {}
	how.output, how.stderr = "text", "output"
	local code, text = programs.run(words, how)
	return code == 0, text
end
local function must(words)
	local ok, text = run(words)
	if not ok then programs.fail(text) end
	return text
end
local function last_line(text) return (text:gsub("\n+$", ""):match("[^\n]*$")) end

local TESTS = {}

function TESTS.victims(folder)
	building.victim(folder .. "/victim.so")
	building.victim(folder .. "/reuse.so", "-DREUSE")
end

function TESTS.attack(folder, first, last)
	local text
	for seed = first, last do
		for _, words in ipairs({ { "victim.so", seed, "20000" }, { "reuse.so", seed, "20000" }, { "reuse.so", seed, "200", "gc" } }) do
			text = must(building.bind({ "attack", folder .. "/" .. words[1], ("%d"):format(words[2]), unpack(words, 3) }))
		end
	end
	print(last_line(text))
end

function TESTS.cases(folder)
	for _, name in ipairs({ "victim.so", "reuse.so" }) do print(last_line(must(building.bind({ "cases", folder .. "/" .. name })))) end
end

-- A `restrict` inside of an array, a function that is declared as in old C, and the compiler's own version
local KNOWN = { lio_listio = true, makecontext = true, __GNUC__ = true }
-- They need the kernel's headers.
local WITHOUT = { ["sys/kd.h"] = true, ["sys/soundcard.h"] = true, ["sys/vt.h"] = true }
function TESTS.layouts(library)
	programs.with_temporary_folder(function(folder)
		local file, headers = folder .. "/headers.c", {}
		if library == "libc" then
			for _, within in ipairs({ "", "sys/", "net/", "netinet/", "arpa/" }) do
				for _, name in ipairs(programs.list_names(root .. "/data/c/libc/" .. within, "%.h$")) do headers[#headers + 1] = not WITHOUT[within .. name] and within .. name or nil end
			end
		end
		print(last_line(must(building.bind({ "layouts", library, architecture, file, unpack(headers) }))))
		-- To gcc, a function that never returns or has no effects is of another type than one that does, so these two words go. The header reader takes `long long` for
		-- `long`, which is the same here, and so does this.
		local words = { building.compiler, "-std=gnu11", "-w", "-nostdinc", "-fno-builtin", "-D__noreturn__=", "-D__const__=", "-D_Noreturn=", library == "libc" and "-D_GNU_SOURCE=1" or "-DNOT_LIBC" }
		for _, within in ipairs({ "", "/" .. library, "/libc/" .. architecture, "/libc" }) do
			words[#words + 1], words[#words + 2] = "-isystem", root .. "/data/c" .. within
		end
		words[#words + 1], words[#words + 2], words[#words + 3] = "-E", "-P", file
		local text = programs.run_or_fail(words, { output = "text" })
		programs.replace_file(folder .. "/plain.c", (text:gsub("long long", "long"):gsub("__attribute__%(%(const%)%)", "")))
		local _, said = run({ building.compiler, "-std=gnu11", "-w", "-fno-builtin", "-fpreprocessed", "-fsyntax-only", "-fmax-errors=0", folder .. "/plain.c" })
		local wrong = {}
		for line in said:gmatch("[^\n]*error: [^\n]*") do
			if not KNOWN[line:match('failed: "([^"]*)"') or ""] then wrong[#wrong + 1] = line end
		end
		if #wrong > 0 then programs.fail(table.concat(wrong, "\n")) end
	end)
end

function TESTS.any(library, first, last)
	-- Some calls write files, by names from here.
	programs.with_temporary_folder(function(folder)
		for seed = first, last do
			local log = folder .. "/log"
			local ok, text = run(building.bind({ "any", library, ("%d"):format(seed), "3000", log }), { working_directory = folder })
			-- Known: with some numbers that are allowed one by one, a step or a mass gets too large for a float.
			if not ok and not text:find("ASSERTION: b[23]IsValidVec[23]%( [vw]A? %),") and not text:find("ASSERTION: det >= 0.0f,", 1, true) then
				programs.fail(("seed %d, the last call was\n%s\n%s"):format(seed, last_line(programs.read_file(log)), text))
			end
		end
	end)
end

local function random_one(folder, seed, other)
	local all = { must(building.bind({ "random", "write", seed, folder })) }
	for _, name in ipairs({ "one", "two" }) do
		must({ building.compiler, "-w", "-g", "-O1", "-fPIC", "-shared", "-fsanitize=address", folder .. "/" .. name .. ".c", "-o", folder .. "/" .. name .. ".so" })
	end
	local words, set = building.asan_luajit({ other .. "/lua/pdog_tests/bind/run.lua", "random", "run", seed, folder })
	local code, text = programs.run(words, { environment_changes = set, timeout_seconds = 60, output = "text", stderr = "output" })
	return code, table.concat(all) .. text
end
function TESTS.random(first, last, other)
	local sums, libraries, is_good = { 0, 0, 0, 0, 0 }, 0, true
	for seed = first, last do
		programs.with_temporary_folder(function(folder)
			local code, text = random_one(folder, ("%d"):format(seed), other or root)
			if code ~= 0 then
				local why = text:match("[^\n]*ERROR: AddressSanitizer[^\n]*") or text:match("[^\n]*PANIC[^\n]*") or text:match("[^\n]*luajit: [^\n]*") or last_line(text)
				print(("FAIL  seed %d: %s (%d)"):format(seed, why:sub(1, 300), code))
				is_good = false
				return
			end
			libraries = libraries + 1
			local counts = { last_line(text):match("(%d+) of (%d+) functions callable, (%d+) of them called, (%d+) calls, (%d+) refused") }
			for index = 1, 5 do sums[index] = sums[index] + assert(tonumber(counts[index]), text) end
		end)
	end
	print(("%d programs: %d of %d functions callable, %d called, %d calls, %d refused"):format(libraries, unpack(sums)))
	return is_good
end

programs.run_main_and_exit("one.lua", function()
	local test = TESTS[arg[1]] or programs.fail("which test?")
	local arguments = {}
	-- Seeds are numbers here and texts in the words of a program.
	for index = 2, #arg do arguments[index - 1] = arg[index]:find("^%d+$") and tonumber(arg[index]) or arg[index] end
	if test(unpack(arguments)) == false then return 1 end
end)
