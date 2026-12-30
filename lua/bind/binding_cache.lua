-- What was derived before, as one text for each library and platform: the Lua of each wrapper, to be read by people
-- too, with an index before it. lua/bind/from_headers/write_bindings.lua writes them. They are trusted like core.lua; docs/c.md, "What is
-- kept between starts", says why they aren't a new way in.
--
--   version <version>
--   entry <all that library.lua's Entry says, but below the root>
--   file <digest>                 of the library's file, or for the C library its build id
--   also <digest>...              of other builds of this version with the same functions
--   input <digest or -> <path>    what the rest is made from, below the root. "-": there was no such file
-- Then what core.load's description consists of, with a tab after each name:
--   declare <name> <C>, kind <name> <number or address>, release <symbol> <C name>, start <symbol> <C name>, empty <name> <C name>
--   id <name> <type> <struct> <size> <C name>    as in call_plan.lua
--   needs <name> <kind of line> <name>;...    what a function or struct needs besides itself
--   call <name> <offset> <length>, layout <name> <offset> <length>    where its Lua is, after the first empty line
--   values <offset>    where the constants start: constant <name> <number>, string <name> <text>
--
-- kept.describe(entry, platform) -> what stands after `entry`
-- kept.is_current(text, entry, platform, digest) -> whether the entry and the inputs are what they were. digest(path):
--   core.lua's
-- kept.header(text, word) -> what stands after the word, or ""
-- kept.is_for(text, digest) -> whether it's for the library's file with this digest
-- kept.select(text, names) -> Selected, or nil if a name isn't there
-- kept.names(text) -> the names of all functions and structs. kept.constants(text) -> { numbers, strings }, each by name
local wrappers = require("bind.wrappers")

--: Entry = { name = String, version = String, headers = List(String), directories = List(String),
--:     defines = Map(String, String), claims = List(String), root = String, kept = String,
--:     platforms = Optional(List(String)), builds = Map(String, Map(String, String)), also = Optional(Map(String, List(String))) }
--   A library, for library.lua too. version: as claims name it, such as "harfbuzz 15.2.0". directories: each ends in "/",
--     "ARCH" in it stands for the processor, and one that ends in "LIBC/" for those that the platform has. defines: what the build of the library defines. claims: paths of files.
--     root: ends in "/"; the files that are named here are below it. kept: the path of what was derived before, with
--     "PLATFORM", or "". platforms: those that it's kept for, or nil: those of Linux. builds: for a library that can't say its version: by platform and build id, or for a file by
--     its digest. also: by platform, the digests of other builds that can be loaded instead, in any place, and have the same functions
--: local Description = wrappers.Description
-- For problems: the file that asks for the names, and where each is in it.
--: Span = { from = Number, to = Number }
--: Asking = { file = String, places = Map(String, Span) }
--: Selected = { description = Description, constants = Map(String, Number), strings = Map(String, String) }

local kept = {}

-- The name of ours that a declaration makes, without "@".
function kept.label(text)
	--: is(text, String)
	--: returns(String)
	return text:match("@([%w_]+)%b() __asm__") or text:match("^typedef [^@]*%(%*@([%w_]+)%)") or text:match("@([%w_]+);$") or ""
end

function kept.header(text, word)
	--: is(text, String); is(word, String)
	return text:match("\n" .. word .. " ([^\n]*)") or ""
end

function kept.matches_library(text, digest)
	--: is(text, String); is(digest, String)
	--: returns(Boolean)
	return digest ~= "" and (kept.header(text, "file") == digest or (" " .. kept.header(text, "also") .. " "):find(" " .. digest .. " ", 1, true) ~= nil)
end

function kept.describe(entry, platform)
	--: is(entry, Entry); is(platform, String)
	--: returns(String)
	local parts = { entry.name, entry.version, platform }
	local function add(list)
		--: is(list, List(String))
		--: returns()
		for _, one in ipairs(list) do
			parts[#parts + 1] = one:sub(1, #entry.root) == entry.root and one:sub(#entry.root + 1) or one
		end
		parts[#parts + 1] = ";"
	end
	local defines = {}
	for name, value in pairs(entry.defines) do
		defines[#defines + 1] = name .. "=" .. value
	end
	table.sort(defines)
	add(entry.headers)
	add(entry.directories)
	add(entry.claims)
	add(defines)
	return table.concat(parts, " ")
end

function kept.is_current(text, entry, platform, digest)
	--: is(text, String); is(entry, Entry); is(platform, String); is(digest, Function({ String }, { String }))
	--: returns(Boolean)
	if kept.header(text, "entry") ~= kept.describe(entry, platform) then
		return false
	end
	local head = text:sub(1, (text:find("\n\n", 1, true) or 1))
	for known, path in head:gmatch("\ninput (%S+) ([^\n]+)") do
		local now = digest(entry.root .. (path or ""))
		if (now == "" and "-" or now) ~= known then
			return false
		end
	end
	return true
end

function kept.names(text)
	--: is(text, String)
	--: returns(List(String))
	local names = {}
	for name in text:sub(1, (text:find("\n\n", 1, true) or 1)):gmatch("\nneeds ([^\t]+)") do
		names[#names + 1] = name
	end
	return names
end

function kept.constants(text)
	--: is(text, String)
	local numbers, strings = {}, {}
	--: is(numbers, Map(String, Number)); is(strings, Map(String, String))
	local from = (text:find("\n\n", 1, true) or 0) + 1 + (tonumber(kept.header(text, "values")) or 0)
	for kind, name, value in text:sub(from):gmatch("\n(%l+) ([^\t]+)\t([^\n]*)") do
		if kind == "constant" then
			numbers[name or ""] = tonumber(value or "")
		else
			strings[name or ""] = value
		end
	end
	return { numbers = numbers, strings = strings }
end

function kept.select(text, names)
	--: is(text, String); is(names, List(String))
	--: returns(Optional(Selected))
	local stop = text:find("\n\n", 1, true) or 0
	local lines = {}
	--: is(lines, Map(String, String))
	for key, value in text:sub(1, stop):gmatch("\n(%l+ [^\t\n]+)\t([^\n]*)") do
		lines[key or ""] = value
	end
	local description = { declarations = {}, layouts = {}, calls = {}, kinds = {}, releases = {}, empties = {}, ids = {}, starts = {} }
	--: is(description, Description)
	local constants, strings, values = {}, {}, nil
	--: is(constants, Map(String, Number)); is(strings, Map(String, String))
	local seen = {}
	--: is(seen, Map(String, Boolean))
	local function add(kind, name)
		--: is(kind, String); is(name, String)
		--: returns(Boolean)
		local key = kind .. " " .. name
		local value = lines[key]
		if not value or seen[key] then
			return value ~= nil
		end
		seen[key] = true
		if kind == "declare" then
			description.declarations[#description.declarations + 1] = value
		elseif kind == "kind" then
			description.kinds[name] = { name = name, is_number = value == "number" }
		elseif kind == "release" then
			description.releases[name] = value
		elseif kind == "empty" then
			description.empties[name] = value
		elseif kind == "start" then
			description.starts[name] = value
		elseif kind == "id" then
			local type, struct, size, check = value:match("^(%S+) (%S+) (%d+) (%S+)$")
			description.ids[name] = { name = name, type = type or "", struct = struct or "", size = tonumber(size or "") or 0, check = check or "" }
		else
			local from, length = value:match("^(%d+) (%d+)$")
			local start = stop + 1 + (tonumber(from or "") or 0)
			local own = text:sub(start + 1, start + (tonumber(length or "") or 0))
			local map = kind == "call" and description.calls or description.layouts
			map[name] = own
		end
		return true
	end
	for _, name in ipairs(names) do
		local needs = lines["needs " .. name]
		if needs then
			add("call", name)
			for kind, other in needs:gmatch("(%w+) ([^;]+);") do
				if not add(kind or "", other or "") then
					return nil
				end
			end
		else
			values = values or kept.constants(text)
			constants[name], strings[name] = values.numbers[name], values.strings[name]
			if not constants[name] and not strings[name] then
				return nil
			end
		end
	end
	local selected = { description = description, constants = constants, strings = strings }
	--: is(selected, Selected)
	return selected
end

return kept
