-- Calls C: from the headers and claims of a library to its functions.
--
-- bind(outside) -> { load, view, count, library }. outside: what core.lua takes, and
--   read(path) -> the bytes of a file, or nil; architecture: "x86_64" or "aarch64"; provided: { [name] = true }, for the
--   libraries that the process has, as others name them
-- load(entry, names, path, asking) -> functions, new, constants, structs; or nil and problems in the form of
--     check/source_file.lua. entry: see library.lua; names: see derive.lua; path: of the library's file, or nil for the C
--     library, which is in the process and has to be loaded first
--   asking: { file, places }: who asks for the names, for problems: { [name] = { from, to } }
--   functions: by name, with "_" for the "." of a case. new: what makes memory, by the name of the struct or "Bytes".
--     constants: Numbers and Strings
-- view(s), count(): see core.lua. library(entry): library.lua's
local open_library = require("bind.library")
local library_file = require("bind.library_file")
local make_core = require("bind.core")

return function(outside)
	local core = make_core(outside)
	local bind = { view = core.view, count = core.count }
	-- Only the last one is kept, as headers that were read take some 10 MB, and nobody needs them once everything is loaded.
	local last_entry, last

	local function problem(file, from, to, message)
		return { { file = file, from = from, to = to, message = message, places = {} } }
	end

	function bind.library(entry)
		if entry ~= last_entry or not last then
			local library, trouble = open_library(entry, outside.read, outside.architecture)
			if trouble then
				return nil, problem(trouble.file, trouble.at, trouble.at, trouble.message)
			end
			last_entry, last = entry, library
		end
		return last
	end

	-- Whether a descriptor is of a pipe or a socket, so that writing to it can't change what is in memory.
	local statuses, buffer
	local function is_channel(number)
		if not statuses.calls.stat("/proc/self/fd/" .. ("%d"):format(number), buffer) then
			return false
		end
		local kind = bit.band(buffer:get_st_mode(0), statuses.S_IFMT)
		return kind == statuses.S_IFIFO or kind == statuses.S_IFSOCK
	end

	function bind.load(entry, names, path, asking)
		asking = asking or { file = "", places = {} }
		local library, trouble = bind.library(entry)
		if not library then
			return nil, trouble
		end
		local is_libc = not path
		local wanted = {}
		for index, name in ipairs(names) do
			wanted[index] = name
		end
		if is_libc and not statuses then
			for _, name in ipairs({ "stat", "S_IFMT", "S_IFIFO", "S_IFSOCK" }) do
				wanted[#wanted + 1] = name
			end
		end
		local derived = library:derive(wanted)
		if #derived.missing > 0 then
			return nil, library:problems(derived, asking.file, asking.places)
		end
		local bytes
		if path then
			bytes = outside.read(path)
			if not bytes then
				return nil, problem(path, 1, 1, "the library isn't there")
			end
			local file, why = library_file.read(bytes)
			if file then
				local symbols = {}
				for _, text in ipairs(derived.library.declarations) do
					symbols[#symbols + 1] = text:match('__asm__%("([^"]+)"%)')
				end
				why = library_file.check(file, outside.architecture, outside.provided, symbols)
			end
			if why then
				return nil, problem(path, 1, 1, why)
			end
		end
		local loaded = core.load(derived.library, bytes, entry.name, is_channel)
		if is_libc and not statuses then
			statuses = { calls = loaded.calls, S_IFMT = derived.constants.S_IFMT, S_IFIFO = derived.constants.S_IFIFO,
				S_IFSOCK = derived.constants.S_IFSOCK }
			buffer = loaded.new.stat(1)
		end
		local functions, constants = {}, {}
		for _, name in ipairs(names) do
			functions[(name:gsub("%.", "_"))] = loaded.calls[name]
			constants[name] = derived.constants[name] or derived.strings[name]
		end
		return functions, loaded.new, constants, derived
	end

	return bind
end
