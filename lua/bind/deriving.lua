-- Derives what a program calls from the headers, for bind.lua, which only loads this file if nothing that was kept fits.
--
-- deriving(outside, core) -> { library, derive }. outside, core: see bind.lua
-- library(entry) -> library.lua's Library, or nil and problems
-- derive(entry, file, digest, names, path, asking) -> what kept.select gives; or nil and problems. file: core.open's, or nil
--   for the C library; digest: its own; path: for messages
local kept = require("bind.kept")
local make_core = require("bind.core")
local make_library = require("bind.library")
local library_file = require("bind.library_file")
local wrappers = require("bind.wrappers")

--: local Entry = kept.Entry
--: local Asking = kept.Asking
--: local Selected = kept.Selected
--: local Core = make_core.Core
--: local File = make_core.File
--: local Library = make_library.Library
--: local Trouble = make_library.Trouble
--: local About = library_file.File
--: Outside = { read = Function({ String }, { Optional(String) }), architecture = String, provided = Map(String, Boolean) }

local function problem(file, from, message)
	--: is(file, String); is(from, Number); is(message, String)
	return { { file = file, from = from, to = from, message = message, places = {} } }
end

return function(outside, core)
	--: is(outside, Outside); is(core, Core)
	local deriving = {}
	-- Only the last one is held, as headers that were read take some 10 MB, and nobody needs them once everything is loaded.
	local last_entry, last = nil, nil
	--: is(last_entry, Optional(Entry)); is(last, Optional(Library))
	-- What was read of a file before it was loaded, as its bytes can't be read any more then.
	local abouts = {}
	--: is(abouts, Map(File, About))
	-- Which version a library says it is.
	local versions = {}
	--: is(versions, Map(File, String))

	function deriving.library(entry)
		--: is(entry, Entry)
		if last and entry == last_entry then
			return last
		end
		local library, trouble = make_library(entry, outside.read, outside.architecture)
		if not library then
			return nil, trouble and problem(trouble.file, trouble.at, trouble.message)
		end
		last_entry, last = entry, library
		return library
	end

	-- What a library says itself, as claims name it, or "".
	local function said_version(entry, library, file)
		--: is(entry, Entry); is(library, Library); is(file, File)
		local teller = library:teller()
		local derived = teller and library:derive({ teller.name })
		if not teller or not derived or #derived.missing > 0 then
			return ""
		end
		local call = core.load(wrappers.describe(derived.library), file, entry.name).calls[teller.name]
		local text = call and core.result_of(call)
		-- It wasn't checked code that called it.
		core.state.is_in_use = false
		if not text or text:sub(1, #teller.before) ~= teller.before then
			return ""
		end
		return (entry.version:match("^(.*) ") or "") .. " " .. text:sub(#teller.before + 1)
	end

	-- Which version is there, or "".
	local function version_of(entry, library, file, digest)
		--: is(entry, Entry); is(library, Library); is(file, Optional(File)); is(digest, String)
		local known = (entry.builds[outside.architecture] or {})[digest]
		if known or not file then
			return known or ""
		end
		local version = versions[file] or said_version(entry, library, file)
		versions[file] = version
		return version
	end

	-- Why a library can't be used, or nil. symbols: what it has to have
	local function trouble_with(file, symbols)
		--: is(file, File); is(symbols, List(String))
		local about, why = abouts[file], nil
		if not about then
			about, why = library_file.read(file.bytes())
		end
		if not about then
			return why
		end
		abouts[file] = about
		return library_file.check(about, outside.architecture, outside.provided, symbols)
	end

	function deriving.derive(entry, file, digest, names, path, asking)
		--: is(entry, Entry); is(file, Optional(File)); is(digest, String); is(names, List(String)); is(path, String)
		--: is(asking, Asking)
		local library, trouble = deriving.library(entry)
		if not library then
			return nil, trouble
		end
		-- Before anything of it runs, and so before it says its version.
		if file then
			local symbols = {}
			local function add(name)
				--: is(name, String)
				local fn = library.header.functions[name:match("^[^.]*") or ""]
				symbols[#symbols + 1] = fn and fn.symbol
			end
			local teller = library:teller()
			if teller then
				add(teller.name)
			end
			for _, name in ipairs(names) do
				add(name)
			end
			local why = trouble_with(file, symbols)
			if why then
				return nil, problem(path, 1, why)
			end
		end
		local derived = library:derive(names, version_of(entry, library, file, digest))
		if #derived.missing > 0 then
			return nil, library:problems(derived, asking.file, asking.places)
		end
		if file then
			local symbols = {}
			for _, text in ipairs(derived.library.declarations) do
				symbols[#symbols + 1] = text:match('__asm__%("([^"]+)"%)')
			end
			local why = trouble_with(file, symbols)
			if why then
				return nil, problem(path, 1, why)
			end
		end
		local selected = { description = wrappers.describe(derived.library), constants = derived.constants,
			strings = derived.strings }
		--: is(selected, Selected)
		return selected
	end

	return deriving
end
