-- The file of a thing as a files.file.File, for code that reads parts of files, such as lua/tables. It only uses everything.reach.
--
--   file_at.new({ reach, types, shows, at }) -> At. shows: the file's type, as in way.Way. at(): the current address of the thing
--     At: look(told): tells the current File. A File only reads and replaces the version it was made for, and fails if the content has changed
--       sign(told): tells an identifier for the current content, without reading it
--   file_at.of(reach, types, part) -> the File of a thing that is one, as it was read
--   file_at.beside(reach, types, at, names, told): tells the File that these names lead to from the folder of the thing at this address, one folder
--     or file after the other: the same in a folder on a disk and in an archive. Whoever gives names keeps them from leading elsewhere
local reaching = require("everything.reach")
local described = require("web.described")
local files = require("files.file")
local json = require("web.json")
local results = require("results")
local thing = require("everything.thing")
local values = require("web.values")

local M = {}

--: Options = { reach = reaching.Reach, types = described.Types, shows = String, at = Function({}, { String }) }
--: Look = Function({ results.Told(files.File) }, { results.Running })
--: At = { look = Look, sign = Function({ results.Told(String) }, { results.Running }) }

local OTHER = "It isn't a file anymore."

local function number_of(value)
	--: is(value, Optional(json.Json))
	return type(value) == "number" and value or nil
end
--: is_function(number_of, { Optional(json.Json) }, { Optional(Number) })

local function losses_of(value)
	--: is(value, Optional(json.Json))
	local out = {}
	--: is(out, List(results.Loss))
	attempt(function()
		for i, one in ipairs(values.items(value)) do
			local f = values.fields(one)
			out[i] = { what = values.text(f.what), content = nil, why = values.text(f.why), since_unix_seconds = nil }
		end
		return true
	end)
	return out
end
--: is_function(losses_of, { Optional(json.Json) }, { List(results.Loss) })

local function file_of(reach, types, part)
	--: is(reach, reaching.Reach); is(types, described.Types); is(part, thing.Thing)
	local at, value = part.seen, part.value
	local function bytes(name, given, told)
		--: is(name, String); is(given, Optional(json.Json)); is(told, results.Told(String))
		return reach.call(at, name, given, function(got)
			if got.is ~= "done" then return told(got) end
			local content = got.value.value
			if type(content) ~= "string" then return told(results.failed("It has no content.")) end
			told(results.done(content))
		end)
	end
	--: is_function(bytes, { String, Optional(json.Json), results.Told(String) }, { results.Running })
	local version = value.version
	local own = { is_same_as = function() return false end, size_bytes = number_of(value.size_bytes), changed_at_unix_seconds = number_of(value.changed_at_unix_seconds), version = type(version) == "string" and version or nil, is_program = nil,
		unpacks_before_bytes = number_of(value.unpacks_before_bytes), loses_if_changed = losses_of(value.loses_if_changed), read = function(told) return bytes("read", nil, told) end,
		read_part = function(range, told) return bytes("read_part", { is = "object", fields = { from_byte = range.from_byte, count_bytes = range.count_bytes } }, told) end,
		replace = part.can.replace and function(content, told)
			return reach.call(at, "replace", content, function(got)
				if got.is ~= "done" then return told(got) end
				local new = thing.read(types, part.type, got.value.value)
				if not new then return told(results.failed(OTHER)) end
				told(results.done(file_of(reach, types, new)))
			end)
		end or nil } --: is(own, files.File)
	return own
end
--: is_function(file_of, { reaching.Reach, described.Types, thing.Thing }, { files.File })

M.of = file_of

function M.beside(reach, types, at, names, told)
	--: is(reach, reaching.Reach); is(types, described.Types); is(at, String); is(names, List(String)); is(told, results.Told(files.File))
	local to = thing.place_of(thing.place(at))
	if not to or #names == 0 then return told(results.failed(OTHER)) end
	for _, name in ipairs(names) do to = thing.in_folder(reach, to, name) end
	reach.find(to, function(found)
		if found.is ~= "done" then return told(found) end
		local one = thing.read(types, found.value.type, found.value.value)
		local part = one and thing.part(types, one, "files.file.File")
		if not part then return told(results.failed(OTHER)) end
		told(results.done(file_of(reach, types, part)))
	end)
end
--: is_function(M.beside, { reaching.Reach, described.Types, String, List(String), results.Told(files.File) }, {})

function M.new(o)
	--: is(o, Options)
	local function find(told)
		--: is(told, results.Told(thing.Thing))
		return o.reach.find(o.at(), function(found)
			if found.is ~= "done" then return told(found) end
			local one = thing.read(o.types, found.value.type, found.value.value)
			local part = one and thing.part(o.types, one, o.shows)
			if not part then return told(results.failed(OTHER)) end
			told(results.done(part))
		end)
	end
	--: is_function(find, { results.Told(thing.Thing) }, { results.Running })
	local function look(told)
		return find(function(found)
			if found.is ~= "done" then return told(found) end
			told(results.done(file_of(o.reach, o.types, found.value)))
		end)
	end
	--: is(look, Look)
	return { look = look, sign = function(told)
		return find(function(found)
			if found.is ~= "done" then return told(found) end
			local part = found.value
			told(results.done(("%s %s %s"):format(part.seen, tostring(number_of(part.value.size_bytes)), tostring(number_of(part.value.changed_at_unix_seconds)))))
		end)
	end }
end
--: is_function(M.new, { Options }, { At })

return M
