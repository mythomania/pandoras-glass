-- Reads and packs the formats that only libarchive supports. It's C code that processes untrusted data, so each open archive has its own process (lua/apart/archives.lua), which only
-- receives the bytes that it requests.
--
--   libarchive(tools, start) -> { read, packer }. start() -> a new process of lua/apart/libraries.lua, or nil and why
--     read(file, size, formats, filters) -> an Archive: size: nil if unknown, which some formats don't support. formats, filters: such as { "7zip" }, { "zstd" }
--     packer(filter) -> a files.one_content's Packer
--   Archive: next_entry(told): the next entry, or nothing after the last. read(told): the next part of its content, "" at the end. One call at a time. close(): optional, because it closes
--     by itself after IDLE_MS without use. is_closed()
local files = require("files.file")
local libraries = require("apart.libraries")
local one_content = require("files.one_content")
local results = require("results")
local values = require("apart.values")

--: local Running = results.Running
-- seconds: the modification time, in Unix time. mode: Unix permissions. same_as: the path of the entry that this is a hard link to
--: Entry = { path = String, is = OneOf("file", "folder", "link", "other"), size_bytes = Optional(Number), seconds = Optional(Number), mode = Number, leads_to = Optional(String), same_as = Optional(String), is_encrypted = Boolean }
--: Got = List(values.Value)
--: Next = { entry = Optional(Entry) }
--: Archive = { next_entry = Function({ results.Told(Next) }, { Running }), read = Function({ results.Told(String) }, { Running }), close = Function({}, {}), is_closed = Function({}, { Boolean }) }
--: Start = Function({}, { Optional(libraries.Library), Optional(String) })
--: Libarchive = { read = Function({ files.File, Optional(Number), List(String), List(String) }, { Archive }), packer = Function({ String }, { one_content.Packer }) }

local IDLE_MS = 30000

local function names(list)
	--: is(list, List(String))
	local items = {}
	--: is(items, List(values.Value))
	for i, one in ipairs(list) do items[i] = one end
	return { kind = "items", items = items }
end
--: is_function(names, { List(String) }, { values.Items })

local function entry_of(value)
	--: is(value, Optional(values.Value))
	if type(value) ~= "table" or value.kind ~= "fields" then return nil end
	local fields = value.fields
	local path, is, size, seconds, mode, leads_to, same_as = fields.path, fields.is, fields.size, fields.seconds, fields.mode, fields.leads_to, fields.same_as
	return { path = type(path) == "string" and path or "", is = is == "file" and "file" or is == "folder" and "folder" or is == "link" and "link" or "other", size_bytes = type(size) == "number" and size >= 0 and size or nil,
		seconds = type(seconds) == "number" and seconds or nil, mode = type(mode) == "number" and mode or 0, leads_to = type(leads_to) == "string" and leads_to or nil, same_as = type(same_as) == "string" and same_as or nil,
		is_encrypted = fields.is_encrypted == true }
end
--: is_function(entry_of, { Optional(values.Value) }, { Optional(Entry) })

return function(tools, start)
	--: is(tools, results.Tools)
	--: is(start, Start)

	-- Ends when it hasn't been used for IDLE_MS.
	local function process()
		local library, trouble = start()
		local uses, is_closed = 0, false
		local function close()
			is_closed = true
			if library then library:close() end
		end
		local function call(name, given, told)
			--: is(name, String)
			--: is(given, List(values.Value))
			--: is(told, results.Told(Got))
			uses = uses + 1
			local own, is_stopped = uses, false
			if not library or is_closed then return results.later(tools, told, results.failed(trouble and "libarchive can't be used: " .. trouble or "the archive was closed")) end
			library:call(name, given, function(got, why)
				if why then
					close()
					if is_stopped then return told({ is = "stopped" }) end
					-- The process can have been killed for other reasons, so the file isn't necessarily broken.
					if why.kind == "gone" then return told({ is = "not now", why = "the process that unpacks it ended unexpectedly: " .. why.text }) end
					return told(results.failed(why.kind == "missing" and "libarchive wasn't found: " .. why.text or "it's damaged or in an unsupported format: " .. why.text))
				end
				tools.wake(function() if uses == own then close() end end, tools.now_ms() + IDLE_MS)
				told(results.done(got or {}))
			end)
			-- The process may be waiting for data for any length of time, so it can only be stopped by ending it.
			return { stop = function()
				is_stopped = true
				close()
			end }
		end
		--: is_function(call, { String, List(values.Value), results.Told(Got) }, { Running })
		return { call = call, close = close, library = library, is_closed = function() return is_closed end }
	end

	-- Converts the result with take. trouble(): an error of the surrounding file, which is more specific.
	local function made(told, take, trouble)
		--: is(told, results.Told(T))
		--: is(take, Function({ Got }, { T }))
		--: is(trouble, Function({}, { Optional(results.Trouble) }))
		return function(result)
			--: is(result, results.Result(Got))
			if result.is == "done" then return told(results.done(take(result.value))) end
			told(result.is == "failed" and trouble() or result)
		end
	end
	--: is_function(made, { results.Told(T), Function({ Got }, { T }), Function({}, { Optional(results.Trouble) }) }, { results.Told(Got) })
	local function text(got)
		--: is(got, Got)
		local first = got[1]
		return type(first) == "string" and first or ""
	end
	local function next_of(got)
		--: is(got, Got)
		return { entry = entry_of(got[1]) }
	end
	--: is_function(next_of, { Got }, { Next })
	local function none() return nil end
	--: is_function(none, {}, { Optional(results.Trouble) })

	local function read(file, size, formats, filters)
		--: is(file, files.File)
		--: is(size, Optional(Number))
		--: is(formats, List(String)); is(filters, List(String))
		local own, trouble, is_open = process(), nil, false
		--: is(trouble, Optional(results.Trouble))
		local library = own.library
		local function around() return trouble end
		--: is_function(around, {}, { Optional(results.Trouble) })
		local function first(told, go_on)
			--: is(told, Function({ results.Trouble }, {}))
			--: is(go_on, Function({}, { Running }))
			local steps = results.steps()
			local function heard(result)
				--: is(result, results.Result(Got))
				if result.is ~= "done" then return told(trouble or result) end
				is_open = true
				steps.now(go_on())
			end
			--: is(heard, results.Told(Got))
			if is_open or not library then return go_on() end
			local hearer = library:later_hearer(function(given, answer)
				local from, count = given[1], given[2]
				file.read_part({ from_byte = type(from) == "number" and from or 0, count_bytes = type(count) == "number" and count or 0 }, function(got)
					if got.is == "done" then return answer(got.value) end
					trouble = trouble or got
					answer(values.NONE)
				end)
			end)
			steps.now(own.call("read", { hearer, size or values.NONE, names(formats), names(filters) }, heard))
			return steps.running
		end
		--: is_function(first, { Function({ results.Trouble }, {}), Function({}, { Running }) }, { Running })
		return { next_entry = function(told)
			return first(told, function()
				return own.call("next", {}, made(told, next_of, around))
			end)
		end, read = function(told)
			return own.call("content", {}, made(told, text, around))
		end, close = own.close, is_closed = own.is_closed }
	end
	--: is_function(read, { files.File, Optional(Number), List(String), List(String) }, { Archive })

	local function packer(filter)
		--: is(filter, String)
		local own, is_open = process(), false
		local function call(name, given, told)
			--: is(name, String); is(given, List(values.Value)); is(told, results.Told(String))
			if is_open then return own.call(name, given, made(told, text, none)) end
			local steps = results.steps()
			steps.now(own.call("write", { filter }, function(result)
				if result.is ~= "done" then return told(result) end
				is_open = true
				steps.now(own.call(name, given, made(told, text, none)))
			end))
			return steps.running
		end
		--: is_function(call, { String, List(values.Value), results.Told(String) }, { Running })
		return { piece = function(some, told) return call("pack", { some }, told) end, finish = function(told)
			return call("finish", {}, function(result)
				own.close()
				told(result)
			end)
		end, close = own.close }
	end
	--: is_function(packer, { String }, { one_content.Packer })

	local own = { read = read, packer = packer } --: is(own, Libarchive)
	return own
end
