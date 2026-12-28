-- start.lua <program> [argument]...: runs a program of this directory inside, with what it uses of the outside. The
-- program returns whether all went well. It is handed:
--   arguments: a list. directory: the path of this directory. input(): all of the standard input
--   read(path): the bytes of a file. print(text), print_error(text): one line. clock(): processor time, in seconds
--   library(name): what that module of lua/ returned, as `require` inside gives it
--   files(): what lua/text/source_edits.lua puts bytes into a file with
--   output(path, text, key?): a file that the program makes, which ends with a line end, added if it has none. Here it is printed after a line
--     "=== <path>". key: a text that is another one whenever the file's text is, if the program has one
--   random(seed): math.random, started from the seed. collectgarbage
--   load(path): a Lua file as a function, inside
--   load_text(text, name, globals): a Lua source as a function that finds only these globals; name: for messages
--   globals(): a new table of all that a file finds inside
--   compile(source, with_operands?) -> its bytecode without debug information, the same for the same code; or nil and the message
--     with_operands: then also, for each function in the order of the bytecode, a text with a letter for each of its instructions, which says
--     what its last operand is: "s" a string, "n" a number, "t" a table, "f" a function, "c" a C value, each the so-manieth constant of its
--     function, and "-" anything else. A capital letter: the operand is one byte, and the instruction has three operands
--   evaluate(text): the value of a Lua expression, in which no name exists
--   steps(body): calls it, and returns how many thousands of instructions of the interpreter that took: a measure of
--     time that doesn't depend on the machine or on what else it does
--   limited(steps, body): pcall(body), which ends with an error after so many thousand instructions
--   line(): the next line of the standard input, or nil. writer(path) -> write(text): adds a line to a file
--   start_workers(count, arguments) -> { send, receive, stop }, or nil where it can't: starts so many processes of this
--     program with these arguments, a named pipe and the number of each. send(index, line): to the standard input of
--     one. receive() -> index, text: the next line that one wrote to the pipe as "<its number> <text>"; text is "" once
--     it has ended; nil when all have. stop(): ends them and waits. What they print is dropped
--   sha256(text) -> 32 bytes. cache(others) -> see cache.lua. After that, no more files of this directory can be loaded, as what is
--     kept there depends on them. others?: { [path] = true }: files that were loaded and that it doesn't depend on
--   program_files() -> the paths of the files that decide what the program does with what it reads: the LuaJIT that runs it, and the sources that were
--     loaded so far, which is all of them once `cache` was called
--   As a function, it takes { program, arguments, directory, sandbox, outside }, and returns whether all went well: for another program that has loaded
--   sandbox.lua already. outside: more that the program is handed. There, `compile` is missing.
--   kept_in?: what cache.lua takes as `given`.
--   names: what exists inside, and `inside`: the same as found in a file; `luajit`: what this LuaJIT has. All as in
--     sandbox.lua's names()
-- Checking all types takes 0.7 GB with this, and a tenth more with the default of 200, which isn't faster.
local given = type((...)) == "table" and (...) or nil
collectgarbage("setpause", 160)
collectgarbage("setstepmul", 400)
-- The checker has far more code that runs often than fits into the default of 512 KB of machine code and 1000 traces. When either is
-- full, LuaJIT throws all of it away and begins again: that took a third of the time.
require("jit.opt").start("maxmcode=65536", "maxtrace=8000")

local directory = given and given.directory or (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/"

local function names_of(value, depth)
	if type(value) ~= "table" or depth == 0 then
		return true
	end
	local names = {}
	for name, field in pairs(value) do
		names[name] = names_of(field, depth - 1)
	end
	return names
end
local luajit = { globals = {}, modules = {} }
for name in pairs(package.preload) do
	luajit.modules[name] = true
end
for name, module in pairs({
	ffi = require("ffi"), ["jit.opt"] = require("jit.opt"), ["jit.profile"] = require("jit.profile"),
	["jit.util"] = require("jit.util"), ["string.buffer"] = require("string.buffer"),
}) do
	luajit.modules[name] = names_of(module, 1)
end
for name, value in pairs(_G) do
	luajit.globals[name] = name == "_G" or name == "arg" or names_of(value, 2)
	if type(value) == "table" and name ~= "arg" then
		luajit.modules[name] = luajit.globals[name]
	end
end

local dump = string.dump

-- LuaJIT's BCMode of the last operand, of those that count constants (lj_bc.h), as jit.util.funcbc gives it in bits 7 to 10.
local CONSTANT_MODES = { [9] = "n", [10] = "s", [11] = "t", [12] = "f", [14] = "c" }
local function operands_of(code, all)
	local util = require("jit.util")
	local bit = require("bit")
	local info = util.funcinfo(code)
	-- The bytecode has the functions of a function before it, in the order of its constants.
	for index = 1, info.gcconsts do
		local constant = util.funck(code, -index)
		if type(constant) == "proto" then
			operands_of(constant, all)
		end
	end
	local letters = {}
	-- Instruction 0 is the head of the function, which the bytecode leaves out.
	for at = 1, info.bytecodes - 1 do
		local _, mode = util.funcbc(code, at)
		local letter = CONSTANT_MODES[bit.band(bit.rshift(mode, 7), 15)] or "-"
		letters[at] = bit.band(mode, 15 * 8) ~= 0 and letter:upper() or letter
	end
	all[#all + 1] = table.concat(letters)
	return all
end
local sandbox = given and given.sandbox or dofile(directory .. "../lua/sandbox.lua")

local function read(path)
	local file = io.open(path, "rb")
	local source = file and file:read("*a")
	if file then
		file:close()
	end
	return source
end
-- The sources of this program that were loaded, until `cache` is called.
local loaded = {}
local modules = sandbox.modules(directory, nil, function(path)
	local source = read(path)
	assert(loaded or not source, "loaded too late")
	if source then
		loaded[path] = source
	end
	return source
end)
local sha256 = sandbox.modules(directory .. "../lua/").require("web.hash").sha256
local library = sandbox.modules(directory .. "../lua/", nil, function(path)
	local source = read(path)
	assert(loaded or not source, "loaded too late")
	if source then
		loaded[path] = source
	end
	return source
end)
-- What runs this, if it says so.
local runner = arg and arg[-1]
-- Loaded without `modules`.
local OWN = { "start.lua", "cache.lua", "../lua/sandbox.lua", "../lua/web/hash.lua" }
-- The paths of `loaded` once that is gone.
local all_loaded
local function program_files()
	local paths = { runner }
	for _, path in ipairs(OWN) do paths[#paths + 1] = directory .. path end
	for path in pairs(all_loaded or loaded) do paths[#paths + 1] = path end
	table.sort(paths)
	for index = #paths, 2, -1 do
		if paths[index] == paths[index - 1] then table.remove(paths, index) end
	end
	return paths
end
local function cache(others)
	-- What decides about a result, besides the sources that are checked.
	local parts, paths = { jit.version, jit.os, jit.arch, sha256(runner and read(runner) or "") }, {}
	for _, path in ipairs(OWN) do
		loaded[directory .. path] = read(directory .. path)
	end
	all_loaded = {}
	for path in pairs(loaded) do
		all_loaded[path] = true
		paths[#paths + 1] = not (others and others[path:sub(#directory + 1)]) and path or nil
	end
	table.sort(paths)
	for _, path in ipairs(paths) do
		-- Without the directory, as another checkout can have the same program.
		parts[#parts + 1] = path:sub(#directory + 1) .. " " .. #loaded[path] .. " " .. loaded[path]
	end
	loaded = nil
	return dofile(directory .. "cache.lua")(sha256(table.concat(parts, "\n")), sha256, given and given.kept_in)
end
local function globals()
	return getfenv(modules.load(directory .. "start.lua"))
end
local inside = globals()

-- Like pcall(body), and how many thousand instructions it took. There may be no more than `most`.
local function counted(most, body)
	jit.off()
	local count = 0
	debug.sethook(function()
		count = count + 1
		if count > most then
			error("endless", 0)
		end
	end, "", 1000)
	local good, message = pcall(body)
	debug.sethook()
	jit.on()
	return good, message, count
end

-- For lua/text/source_edits.lua. Only Linux can exchange two names; elsewhere the caller renames.
local function files()
	local ffi = require("ffi")
	ffi.cdef([[
		int open(const char *path, int flags, ...);
		int fchmod(int fd, unsigned int mode);
		int fsync(int fd);
		int close(int fd);
		intptr_t write(int fd, const void *bytes, size_t count);
		char *realpath(const char *path, char *to);
		void free(void *at);
		char *strerror(int number);
		long syscall(long number, ...);
	]])
	local C = ffi.C
	local is_linux = jit.os == "Linux" and (jit.arch == "x64" or jit.arch == "arm64")
	-- The numbers of statx and renameat2 (asm/unistd.h). AT_FDCWD, RENAME_EXCHANGE, STATX_MODE; O_WRONLY + O_CREAT + O_EXCL + O_CLOEXEC, which are the same on both.
	local STATX, RENAMEAT2 = jit.arch == "x64" and 332 or 291, jit.arch == "x64" and 316 or 276
	local HERE, EXCHANGE, MODE, NEW = -100, 2, 2, 1 + 64 + 128 + 524288
	local function int(value) return ffi.cast("int", value) end
	local function long(value) return ffi.cast("long", value) end
	local function trouble() return ffi.string(C.strerror(ffi.errno())) end
	local own = { hash = sha256 }
	function own.read(path)
		local bytes = read(path)
		return bytes, not bytes and "it can't be read" or nil
	end
	function own.real(path)
		if not is_linux then
			return path
		end
		local found = C.realpath(path, nil)
		if found == nil then
			return nil, trouble()
		end
		local result = ffi.string(found)
		C.free(found)
		return result
	end
	function own.write_beside(path, bytes)
		-- Not a name that ends in .lua, which others might read as one of the sources.
		local new = path .. ".formatted"
		if not is_linux then
			local file, why = io.open(new, "wb")
			local good = file and file:write(bytes)
			if file and file:close() and good then
				return new
			end
			return nil, why or "it can't be written"
		end
		-- struct statx is 256 bytes, with stx_mode at 28 (linux/stat.h).
		local about = ffi.new("uint8_t[256]")
		if C.syscall(STATX, long(HERE), path, long(0), long(MODE), about) ~= 0 then
			return nil, trouble()
		end
		local rights = (about[28] + 256 * about[29]) % 4096
		local fd = C.open(new, NEW, int(384))
		if fd < 0 then
			return nil, new .. ": " .. trouble()
		end
		local start, done, why = ffi.cast("const char *", bytes), 0, nil
		while done < #bytes and not why do
			local count = tonumber(C.write(fd, start + done, #bytes - done))
			if count <= 0 then
				why = trouble()
			else
				done = done + count
			end
		end
		-- On the disk before its name is, so that a computer that stops leaves one of the two.
		if not why and (C.fchmod(fd, rights) ~= 0 or C.fsync(fd) ~= 0) then
			why = trouble()
		end
		if C.close(fd) ~= 0 and not why then
			why = trouble()
		end
		if why then
			os.remove(new)
			return nil, why
		end
		return new
	end
	function own.exchange(one, other)
		if not is_linux or C.syscall(RENAMEAT2, long(HERE), one, long(HERE), other, long(EXCHANGE)) ~= 0 then
			return nil, is_linux and trouble() or "only Linux can"
		end
		return true
	end
	own.rename, own.remove = os.rename, os.remove
	return own
end

local program = modules.load(directory .. (given and given.program or arg[1]))
local outside = {
	arguments = given and given.arguments or { unpack(arg, 2) },
	directory = directory,
	read = function(path) return assert(read(path), "cannot read " .. path) end,
	input = function() return io.stdin:read("*a") end,
	print = function(text) io.stdout:write(text, "\n") end,
	output = function(path, text) io.stdout:write("=== ", path, "\n", text, text:sub(-1) == "\n" and "" or "\n") end,
	print_error = function(text) io.stderr:write(text, "\n") end,
	clock = os.clock,
	collectgarbage = collectgarbage,
	load = modules.load,
	library = library.require,
	files = files,
	load_text = function(text, name, own) return assert(load(text, "=" .. name, "t", own)) end,
	globals = globals,
	compile = dump and function(source, with_operands)
		local code, message = load(source, "=source", "t", {})
		if not code then
			return nil, message
		end
		return dump(code, "sd"), with_operands and operands_of(code, {}) or nil
	end,
	evaluate = function(text) return assert(load("return " .. text, "=expression", "t", {}))() end,
	steps = function(body)
		local good, message, count = counted(math.huge, body)
		return good and count or error(message, 0)
	end,
	limited = function(steps, body)
		local good, message = counted(steps, body)
		return good, message
	end,
	random = function(seed)
		math.randomseed(seed)
		return math.random
	end,
	sha256 = sha256,
	cache = cache,
	program_files = program_files,
	line = function() return io.stdin:read("*l") end,
	writer = function(path)
		-- For reading too, so that it opens when nobody reads a named pipe yet.
		local file = assert(io.open(path, "r+"))
		return function(text)
			file:write(text, "\n")
			file:flush()
		end
	end,
	start_workers = function(count, arguments)
		if jit.os == "Windows" then
			return nil
		end
		local ffi = require("ffi")
		ffi.cdef("int mkfifo(const char *path, unsigned int mode); void *signal(int number, void *handler);")
		local back = os.tmpname()
		os.remove(back)
		if ffi.C.mkfifo(back, 384) ~= 0 then
			return nil
		end
		-- Writing to a process that has ended fails, and doesn't end this one: SIGPIPE is ignored.
		ffi.C.signal(13, ffi.cast("void *", 1))
		local function quoted(text)
			return "'" .. tostring(text):gsub("'", "'\\''") .. "'"
		end
		local pipes = {}
		for index = 1, count do
			local parts = { quoted(directory .. "../bin/luajit"), quoted(directory .. "start.lua"), quoted(arg[1]) }
			for _, argument in ipairs(arguments) do
				parts[#parts + 1] = quoted(argument)
			end
			parts[#parts + 1], parts[#parts + 2] = quoted(back), index
			-- When it has ended, however, its number alone is written. `<>` opens the pipe also if nobody reads it any more.
			pipes[index] = io.popen(table.concat(parts, " ") .. " > /dev/null 2>&1; echo " .. index .. " 1<> " .. quoted(back), "w")
		end
		-- For writing too: it opens before any process has opened it, and never ends.
		local answers = io.open(back, "r+")
		return {
			send = function(index, line)
				pipes[index]:write(line, "\n")
				pipes[index]:flush()
			end,
			receive = function()
				local line = answers and answers:read("*l")
				local index, text = (line or ""):match("^(%d+) ?(.*)$")
				return tonumber(index), text
			end,
			stop = function()
				-- Each ends when it can read no more, and is waited for.
				for _, pipe in ipairs(pipes) do
					pipe:close()
				end
				if answers then
					answers:close()
				end
				os.remove(back)
			end,
		}
	end,
	names = sandbox.names(),
	inside = { globals = names_of(inside, 2), modules = { bit = names_of(inside.require("bit"), 1) } },
	luajit = luajit,
}
if given then
	for name, value in pairs(given.outside) do outside[name] = value end
	return program(outside) == true
end
os.exit(program(outside) == true)
