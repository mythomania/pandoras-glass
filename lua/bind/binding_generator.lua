-- Derives functions from the headers. bind.lua only loads this file if no kept result is current.
--
-- deriving(outside, core) -> { library, derive }. outside, core: see bind.lua
-- library(entry) -> library.lua's Library, or nil and problems
-- derive(entry, file, digest, names, path, asking) -> the same as kept.select; or nil and problems. file: core.open's, or nil
--   for the C library; digest: of the file; path: for messages
local kept = require("bind.binding_cache")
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
--: Outside = { read = Function({ String }, { Optional(String) }), platform = String, provided = Map(String, Boolean) }
--: is_data_type(Outside)

local function problem(file, from, message)
	--: is(file, String); is(from, Number); is(message, String)
	return { { file = file, from = from, to = from, message = message, places = {} } }
end

return function(outside, core)
	--: is(outside, Outside); is(core, Core)
	local deriving = {}
	-- Only the last one is cached, because parsed headers take about 10 MB and aren't needed once everything is loaded.
	local last_entry, last = nil, nil
	--: is(last_entry, Optional(Entry)); is(last, Optional(Library))
	-- Information about files from before they were loaded, because their bytes can't be read afterwards.
	local abouts = {}
	--: is(abouts, Map(File, About))
	-- The version that each library reports.
	local versions = {}
	--: is(versions, Map(File, String))

	function deriving.library(entry)
		--: is(entry, Entry)
		if last and entry == last_entry then
			return last
		end
		local library, trouble = make_library(entry, outside.read, outside.platform)
		if not library then
			return nil, trouble and problem(trouble.file, trouble.at, trouble.message)
		end
		last_entry, last = entry, library
		return library
	end

	-- The version that a library reports, in the form of claims, or "".
	local function said_version(entry, library, file)
		--: is(entry, Entry); is(library, Library); is(file, File)
		--: returns(String)
		local teller = library:teller()
		local derived = teller and library:derive({ teller.name })
		if not teller or not derived or #derived.missing > 0 then
			return ""
		end
		local call = core.load(wrappers.describe(derived.library), file, entry.name).calls[teller.name]
		local text = call and core.result_of(call)
		-- This call doesn't count as a call by checked code.
		core.state.is_in_use = false
		if not text or text:sub(1, #teller.before) ~= teller.before then
			return ""
		end
		return (entry.version:match("^(.*) ") or "") .. " " .. text:sub(#teller.before + 1)
	end

	-- The available version, or "".
	local function version_of(entry, library, file, digest)
		--: is(entry, Entry); is(library, Library); is(file, Optional(File)); is(digest, String)
		--: returns(String)
		local known = (entry.builds[outside.platform] or {})[digest]
		if known or not file then
			return known or ""
		end
		local version = versions[file] or said_version(entry, library, file)
		versions[file] = version
		return version
	end

	-- Why a library can't be used, or nil. symbols: the functions that it must have
	local function trouble_with(file, symbols)
		--: is(file, File); is(symbols, List(String))
		--: returns(Optional(String))
		local about, why = abouts[file], nil
		if not about then
			about, why = library_file.read(file.bytes())
		end
		if not about then
			return why
		end
		abouts[file] = about
		return library_file.find_incompatibility(about, outside.platform, outside.provided, symbols)
	end

	function deriving.derive(entry, file, digest, names, path, asking)
		--: is(entry, Entry); is(file, Optional(File)); is(digest, String); is(names, List(String)); is(path, String)
		--: is(asking, Asking)
		local library, trouble = deriving.library(entry)
		if not library then
			return nil, trouble
		end
		-- Checked before any of its code runs, including the function that reports the version.
		if file then
			local symbols = {}
			local function add(name)
				--: is(name, String)
				--: returns()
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
