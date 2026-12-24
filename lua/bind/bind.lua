-- Calls C: from the headers and claims of a library to its functions.
--
-- bind(outside) -> { load, all, memory, count, library, core }. outside: what core.lua takes, and
--   read(path) -> the bytes of a file, or nil; architecture: "x86_64" or "aarch64"; provided: { [name] = true }, for the
--   libraries that the process has, as others name them; require(name): for files that are only needed at times
-- load(entry, names, path, asking) -> functions, new, constants; or nil and problems in the form of
--     check/source_file.lua. entry: see library.lua; names: see derive.lua; path: of the library's file, or nil for the C
--     library, which is in the process and has to be loaded first. A library is loaded once, for all who ask for it
--   asking: { file, places }: who asks for the names, for problems: { [name] = { from, to } }
--   functions: by name, with "_" for the "." of a case. new: what makes memory, by the name of the struct or "Bytes".
--     constants: Numbers and Strings
-- all(entry, path) -> all that can be called, in one table with the constants, and `new` in it; or nil and problems. It has
--   the type that tools/claims/keep.lua writes for the library, so what isn't there is an error while writing
-- memory, count(): see core.lua, which is `core`. library(entry): library.lua's
--
-- Nothing is derived if it was before, see kept.lua. So library.lua and what it needs are only loaded if they are used.
--
-- Once checked code has called C, it may have changed files, also those of this directory. So from then on nothing is read
-- any more: load gives what was kept for a library that is open, and a problem for all else.
--
-- What core.lua gives has no types that the checker can derive, so they are declared here.
local make_core = require("bind.core")
local kept = require("bind.kept")
local wrappers = require("bind.wrappers")

--: local Entry = kept.Entry
-- library_file's File.
--: About = { machine = Number, name = String, needs = List(String), symbols = Map(String, Boolean), build = String }
--: File = { digest = String, bytes = Function({}, { String }) }
--: Opened = { file = Optional(File), digest = String, kept = Map(String, String), about = Optional(About),
--:     version = Optional(String) }

local TOO_LATE = "libraries have to be loaded before the first call of C, which may change files that are trusted"

return function(outside)
	local core = make_core(outside)
	local bind = { memory = core.memory, count = core.count, core = core }
	-- Only the last one is held, as headers that were read take some 10 MB, and nobody needs them once everything is loaded.
	local last_entry, last

	local function problem(file, from, to, message)
		--: is(file, String); is(from, Number); is(to, Number); is(message, String)
		return { { file = file, from = from, to = to, message = message, places = {} } }
	end

	function bind.library(entry)
		if entry ~= last_entry or not last then
			local library, trouble = outside.require("bind.library")(entry, outside.read, outside.architecture)
			if trouble then
				return nil, problem(trouble.file, trouble.at, trouble.at, trouble.message)
			end
			last_entry, last = entry, library
		end
		return last
	end

	-- What is open, by the path of its file, or "" for the C library: { file?, digest, kept, about?, version? }.
	-- about: library_file's; kept: what was derived before, by the entry: a text, or "" if it doesn't hold any more.
	local open = {}
	--: is(open, Map(String, Opened))
	-- Libraries share headers, and what is in lua/bind.
	local digests = {}
	--: is(digests, Map(String, String))
	local function digest(path)
		--: is(path, String)
		local known = digests[path] or core.digest(path)
		digests[path] = known
		return known
	end

	local function open_file(entry, path)
		--: is(entry, Entry); is(path, Optional(String))
		local one = open[path or ""]
		if not one and core.is_in_use then
			return nil, problem(path or "", 1, 1, TOO_LATE)
		elseif not one then
			local file
			if path then
				file = core.open(path, entry.name)
				if not file then
					return nil, problem(path, 1, 1, "the library isn't there")
				end
			end
			one = { file = file, digest = file and file.digest or core.libc_build(), kept = {} }
			open[path or ""] = one
		end
		return one
	end

	-- What was derived before, as text, if it still holds for this library, or "".
	local function find_kept(entry, one)
		--: is(entry, Entry); is(one, Opened)
		local key = kept.describe(entry, outside.architecture)
		local text = one.kept[key]
		if not text and core.is_in_use then
			return ""
		elseif not text then
			text = entry.kept ~= "" and outside.read((entry.kept:gsub("ARCH", outside.architecture))) or ""
			if kept.header(text, "file") ~= one.digest or one.digest == ""
				or not kept.is_current(text, entry, outside.architecture, digest) then
				text = ""
			end
			one.kept[key] = text
		end
		return text
	end

	-- Which version of a library is there, as claims name it, or "".
	local function version_of(entry, library, one)
		--: is(entry, Entry); is(one, Opened)
		local known = (entry.builds[outside.architecture] or {})[one.digest]
		if known or not one.file then
			return known or ""
		end
		local name, before = library:teller()
		local derived = name and library:derive({ name })
		if not derived or #derived.missing > 0 then
			return ""
		end
		local text = core.load(wrappers.describe(derived.library), one.file, entry.name).calls[name]()
		-- It wasn't checked code that called it.
		core.is_in_use = false
		if not text or text:sub(1, #before) ~= before then
			return ""
		end
		return (entry.version:match("^(.*) ") or "") .. " " .. text:sub(#before + 1)
	end

	local function derive_now(entry, one, names, path, asking)
		--: is(entry, Entry); is(one, Opened); is(names, List(String)); is(path, Optional(String))
		if core.is_in_use then
			return nil, problem(path or "", 1, 1, TOO_LATE)
		end
		local library_file = outside.require("bind.library_file")
		local library, trouble = bind.library(entry)
		if not library then
			return nil, trouble
		end
		-- Before anything of it runs, and so before it says its version.
		local file, why
		if path then
			local symbols = {}
			local function add(name)
				local fn = name and library.header.functions[name:match("^[^.]*") or ""]
				symbols[#symbols + 1] = fn and fn.symbol
			end
			add((library:teller()))
			for _, name in ipairs(names) do
				add(name)
			end
			-- Once it's loaded, its bytes can't be read any more.
			if not one.about and one.file then
				one.about, why = library_file.read(one.file.bytes())
			end
			file = one.about
			why = why or library_file.check(file, outside.architecture, outside.provided, symbols)
			if why then
				return nil, problem(path, 1, 1, why)
			end
		end
		one.version = one.version or version_of(entry, library, one)
		local derived = library:derive(names, one.version)
		if #derived.missing > 0 then
			return nil, library:problems(derived, asking.file, asking.places)
		end
		if path then
			local symbols = {}
			for _, text in ipairs(derived.library.declarations) do
				symbols[#symbols + 1] = text:match('__asm__%("([^"]+)"%)')
			end
			why = library_file.check(file, outside.architecture, outside.provided, symbols)
			if why then
				return nil, problem(path, 1, 1, why)
			end
		end
		return { description = wrappers.describe(derived.library), constants = derived.constants, strings = derived.strings }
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
		local one, trouble = open_file(entry, path)
		if not one then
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
		local derived = kept.select(find_kept(entry, one), wanted)
		if not derived then
			derived, trouble = derive_now(entry, one, wanted, path, asking or { file = "", places = {} })
			if not derived then
				return nil, trouble
			end
		end
		local loaded = core.load(derived.description, one.file, entry.name, is_channel)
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
		return functions, loaded.new, constants
	end

	function bind.all(entry, path)
		local one, trouble = open_file(entry, path)
		if not one then
			return nil, trouble
		end
		local text = find_kept(entry, one)
		local names, known = kept.names(text), nil
		local function constant_of(name)
			known = known or kept.constants(text)
			return known.numbers[name] or known.strings[name]
		end
		if text == "" then
			if core.is_in_use then
				return nil, problem(path or "", 1, 1, TOO_LATE)
			end
			local library
			library, trouble = bind.library(entry)
			if not library then
				return nil, trouble
			end
			names = library:callable()
			constant_of = function(name)
				local derived = library:derive({ name })
				return derived.constants[name] or derived.strings[name]
			end
		end
		local functions, new = bind.load(entry, names, path)
		if not functions then
			return nil, new
		end
		functions.new = new
		return setmetatable(functions, { __index = function(_, name)
			local value = constant_of(name)
			if not value then
				error("nothing in " .. entry.name .. " is called " .. tostring(name), 2)
			end
			functions[name] = value
			return value
		end })
	end

	return bind
end
