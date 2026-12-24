-- What was derived before, as one text for each library and architecture: the Lua of each wrapper, to be read by people
-- too, with an index before it. tools/claims/keep.lua writes them. They are trusted like core.lua; docs/c.md, "What is
-- kept between starts", says why they aren't a new way in.
--
--   version <version>
--   entry <all that library.lua's Entry says, but below the root>
--   file <digest>                 of the library's file, or for the C library its build id
--   input <digest or -> <path>    what the rest is made from, below the root. "-": there was no such file
-- Then what core.load's description consists of, with a tab after each name:
--   declare <name> <C>, kind <name> <number or address>, release <symbol> <C name>, empty <name> <C name>
--   needs <name> <kind of line> <name>;...    what a function or struct needs besides itself
--   call <name> <offset> <length>, layout <name> <offset> <length>    where its Lua is, after the first empty line
-- After all the Lua: constant <name> <number>, string <name> <text>
--
-- kept.describe(entry, architecture) -> what stands after `entry`
-- kept.is_current(text, entry, architecture, digest) -> whether the entry and the inputs are what they were. digest(path):
--   core.lua's
-- kept.header(text, word) -> what stands after the word, or ""
-- kept.select(text, names) -> Selected, or nil if a name isn't there
local wrappers = require("bind.wrappers")

--: Entry = { name = String, version = String, headers = List(String), directories = List(String),
--:     defines = Map(String, String), claims = List(String), root = String, kept = String,
--:     builds = Map(String, Map(String, String)) }
--   As in library.lua, which isn't loaded if nothing has to be derived
--: local Description = wrappers.Description
--: Selected = { description = Description, constants = Map(String, Number), strings = Map(String, String) }

local kept = {}

function kept.header(text, word)
	--: is(text, String); is(word, String)
	return text:match("\n" .. word .. " ([^\n]*)") or ""
end

function kept.describe(entry, architecture)
	--: is(entry, Entry); is(architecture, String)
	local parts = { entry.name, entry.version, architecture }
	local function add(list)
		--: is(list, List(String))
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

function kept.is_current(text, entry, architecture, digest)
	--: is(text, String); is(entry, Entry); is(architecture, String); is(digest, Function({ String }, { String }))
	if kept.header(text, "entry") ~= kept.describe(entry, architecture) then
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

function kept.select(text, names)
	--: is(text, String); is(names, List(String))
	local stop = text:find("\n\n", 1, true) or 0
	local lines = {}
	--: is(lines, Map(String, String))
	for key, value in text:sub(1, stop):gmatch("\n(%l+ [^\t\n]+)\t([^\n]*)") do
		lines[key or ""] = value
	end
	local description = { declarations = {}, layouts = {}, calls = {}, kinds = {}, releases = {}, empties = {} }
	--: is(description, Description)
	local constants, strings = {}, {}
	--: is(constants, Map(String, Number)); is(strings, Map(String, String))
	local seen = {}
	--: is(seen, Map(String, Boolean))
	local function add(kind, name)
		--: is(kind, String); is(name, String)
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
			-- There are thousands of them, so they aren't in the index.
			local _, before = text:find("\nconstant " .. name .. "\t", stop + 1, true)
			local number = before and tonumber(text:match("^[^\n]*", before + 1) or "")
			local _, before_text = text:find("\nstring " .. name .. "\t", stop + 1, true)
			if number then
				constants[name] = number
			elseif before_text then
				strings[name] = text:match("^[^\n]*", before_text + 1)
			else
				return nil
			end
		end
	end
	local selected = { description = description, constants = constants, strings = strings }
	--: is(selected, Selected)
	return selected
end

return kept
