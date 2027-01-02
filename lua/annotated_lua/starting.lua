-- Runs a program of this folder, with what it is handed made of what lua/pdog/start.lua hands a module that it starts.
--
--   starting(outside, how) -> whether all went well, as the program says. how:
--     program: its path in this folder. arguments: a list
--     files, root, sqlite: files.get_file_system, the absolute path of the repository and c.sqlite, or nil: those of outside.programs()
--     kept_in: { directory }: where results are kept, as cache.lua takes it, or nil: in $XDG_CACHE_HOME/pdog-check or ~/.cache/pdog-check. false: nowhere
--     more: { [name] = value }: what else the program is handed
--
-- A program is a file, which is handed this as its `...`, and returns whether all went well:
--   arguments: a list. directory: the path of this directory. input(): all of the standard input
--   read(path): the bytes of a file. print(text), print_error(text): one line. clock(): processor time, in seconds
--   files, root: as above. unix_time(): in seconds
--   library(name): what that module of lua/ returned, as `require` inside gives it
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
--   start_workers(count, arguments) -> see workers_apart.lua: so many processes of this program with these arguments, or nil where it can't
--   programs() -> lua/script_host.lua, for what starts other programs and changes files
--   sha256(text) -> 32 bytes. cache(others, program) -> see cache.lua, or nil if there is no place for it. After that, no more files of this directory can be loaded, as
--     what is kept there depends on them. others?: { [path] = true }: files that were loaded and that it doesn't depend on.
--     program?: whose results it has, if not its own
--   program_files() -> the paths of the files that decide what the program does with what it reads: the LuaJIT that runs it, and the sources that were
--     loaded so far, which is all of them once `cache` was called
--   names: what exists inside, and `inside`: the same as found in a file; `luajit`: what this LuaJIT has. All as in
--     sandbox.lua's list_provided_names(). names.library = { path, source }: lua_library.lua, its path from the root of the repository
local new_cache = require("annotated_lua.cache")
local sha256 = require("web.hash").sha256
local start_workers = require("annotated_lua.workers_apart").start

-- What decides about a result besides what `modules` below loads
local OWN = { "pdog/start.lua", "sandbox.lua", "web/hash.lua", "annotated_lua/starting.lua", "annotated_lua/cache.lua", "object_store/sqlite_database.lua" }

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

-- LuaJIT's BCMode of the last operand, of those that count constants (lj_bc.h), as jit.util.funcbc gives it in bits 7 to 10.
local CONSTANT_MODES = { [9] = "n", [10] = "s", [11] = "t", [12] = "f", [14] = "c" }
local function operands_of(util, code, all)
	local info = util.funcinfo(code)
	-- The bytecode has the functions of a function before it, in the order of its constants.
	for index = 1, info.gcconsts do
		local constant = util.funck(code, -index)
		if type(constant) == "proto" then
			operands_of(util, constant, all)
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

-- Where the person's programs keep what they can make again, or nil
local function usual_place(outside)
	local base = outside.getenv("XDG_CACHE_HOME")
	if not base or base:sub(1, 1) ~= "/" then
		local home = outside.getenv("HOME")
		base = home and home:sub(1, 1) == "/" and home .. "/.cache"
	end
	return base and outside.luajit.os ~= "Windows" and { directory = base .. "/pdog-check/" } or nil
end

return function(outside, how)
	local luajit = outside.luajit
	-- Checking all types takes 0.7 GB with a pause of 160, and a tenth more with the default of 200, which isn't faster.
	-- The checker has far more code that runs often than fits into the default of 512 KB of machine code and 1000 traces. When either is
	-- full, LuaJIT throws all of it away and begins again: that took a third of the time.
	luajit.tune(160, 400, "maxmcode=65536", "maxtrace=8000")
	local lua = outside.root .. "/lua/"
	local directory = lua .. "annotated_lua/"
	local files, root = how.files or outside.programs().files, how.root or outside.programs().root

	local function read(path) return (outside.read_file(path)) end
	-- The sources of this program that were loaded, until `cache` is called, and the paths of all once that is over
	local loaded, all_loaded = {}, nil
	local modules = outside.modules(lua, nil, function(path)
		local source = read(path)
		assert(loaded or not source, "loaded too late")
		if source then
			loaded[path] = source
		end
		return source
	end)
	local function program_files()
		local paths = { outside.runner }
		for _, path in ipairs(OWN) do paths[#paths + 1] = lua .. path end
		for path in pairs(all_loaded or loaded) do paths[#paths + 1] = path end
		table.sort(paths)
		for index = #paths, 2, -1 do
			if paths[index] == paths[index - 1] then table.remove(paths, index) end
		end
		return paths
	end
	local function cache(others, program)
		-- What decides about a result, besides the sources that are checked.
		local parts, paths = { luajit.version, luajit.os, luajit.arch, sha256(outside.runner and read(outside.runner) or "") }, {}
		for _, path in ipairs(OWN) do
			loaded[lua .. path] = read(lua .. path)
		end
		all_loaded = {}
		for path in pairs(loaded) do
			all_loaded[path] = true
			paths[#paths + 1] = not (others and path:sub(1, #directory) == directory and others[path:sub(#directory + 1)]) and path or nil
		end
		table.sort(paths)
		for _, path in ipairs(paths) do
			-- Without the directory, as another checkout can have the same program.
			parts[#parts + 1] = path:sub(#lua + 1) .. " " .. #loaded[path] .. " " .. loaded[path]
		end
		loaded = nil
		local place = how.kept_in == nil and usual_place(outside) or how.kept_in
		return place and new_cache(sha256(table.concat(parts, "\n")), program or how.program, sha256, luajit.buffer, files, how.sqlite or outside.programs().sqlite, place) or nil
	end
	local function globals() return luajit.globals_of(modules.load_file(directory .. "starting.lua")) end
	local inside = globals()
	-- What nobody runs, but every result depends on
	local names, declared = outside.names(), directory .. "lua_library.lua"
	loaded[declared] = assert(read(declared), "cannot read " .. declared)
	names.library = { path = "lua/annotated_lua/lua_library.lua", source = loaded[declared] }

	local given = {
		arguments = how.arguments, directory = directory, files = files, root = root,
		read = function(path) return assert(read(path), "cannot read " .. path) end,
		input = outside.read_input,
		print = function(text) outside.write(text .. "\n") end,
		output = function(path, text) outside.write("=== " .. path .. "\n" .. text .. (text:sub(-1) == "\n" and "" or "\n")) end,
		print_error = function(text) outside.write_error(text .. "\n") end,
		clock = outside.clock, unix_time = outside.unix_time, collectgarbage = outside.collectgarbage, random = outside.random,
		load = modules.load_file, library = modules.require, globals = globals,
		load_text = function(text, name, own) return assert(luajit.load(text, name, own)) end,
		compile = function(source, with_operands)
			local code, message = luajit.load(source, "source", {})
			if not code then
				return nil, message
			end
			return luajit.dump(code), with_operands and operands_of(luajit.util, code, {}) or nil
		end,
		evaluate = function(text) return assert(luajit.load("return " .. text, "expression", {}))() end,
		steps = function(body)
			local good, message, count = luajit.counted(math.huge, body)
			return good and count or error(message, 0)
		end,
		limited = function(steps, body)
			local good, message = luajit.counted(steps, body)
			return good, message
		end,
		sha256 = sha256, cache = cache, program_files = program_files, programs = outside.programs,
		start_workers = function(count, arguments)
			local place = usual_place(outside)
			return start_workers(outside.programs(), count, place and place.directory or "", how.program, arguments)
		end,
		names = names,
		inside = { globals = names_of(inside, 2), modules = { bit = names_of(inside.require("bit"), 1) } },
		luajit = luajit.has(),
	}
	for name, value in pairs(how.more or {}) do given[name] = value end
	return modules.load_file(directory .. how.program)(given) == true
end
