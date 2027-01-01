-- Reads and packs the formats that only libarchive supports. It's C code that processes untrusted data, so each open archive has its own process (lua/library_process/archives.lua), which only
-- receives the bytes that it requests.
--
--   libarchive(tools, start) -> { read, packer }. start() -> a new process of lua/library_process/libraries.lua, or nil and why
--     read(file, size, formats, filters) -> an Archive: size: nil if unknown, which some formats don't support. formats, filters: such as { "7zip" }, { "zstd" }
--     packer(filter) -> a files.single_file_compression's Packer
--   Archive: next_entry(told): the next entry, or nothing after the last. read(told): the next part of its content, "" at the end. One call at a time. close(): optional, because it closes
--     by itself after IDLE_MS without use. is_closed()
local files = require("files.file")
local libraries = require("library_process.libraries")
local single_file_compression = require("files.single_file_compression")
local results = require("results")
local process_protocol = require("library_process.protocol")

--: local Running = results.Operation
-- seconds: the modification time, in Unix time. mode: Unix permissions. same_as: the path of the entry that this is a hard link to
--: Entry = { path = String, discriminator = OneOf("file", "folder", "link", "other"), size_bytes = Optional(Number), seconds = Optional(Number), mode = Number, leads_to = Optional(String), same_as = Optional(String), is_encrypted = Boolean }
--: Got = List(process_protocol.Value)
--: Next = { entry = Optional(Entry) }
--: Archive = { next_entry = Function({ results.ResultCallback(Next) }, { Running }), read = Function({ results.ResultCallback(String) }, { Running }), close = Function({}, {}), is_closed = Function({}, { Boolean }) }
--: Start = Function({}, { Optional(libraries.Library), Optional(String) })
--: Libarchive = { read = Function({ files.File, Optional(Number), List(String), List(String) }, { Archive }), packer = Function({ String }, { single_file_compression.Packer }) }

local IDLE_MS = 30000

local function names(list)
	--: is(list, List(String))
	--: returns(process_protocol.Items)
	local items = {}
	--: is(items, List(process_protocol.Value))
	for i, one in ipairs(list) do items[i] = one end
	return { discriminator = "items", items = items }
end

local function entry_of(value)
	--: is(value, Optional(process_protocol.Value))
	--: returns(Optional(Entry))
	if type(value) ~= "table" or value.discriminator ~= "fields" then return nil end
	local fields = value.fields
	local path, is, size, seconds, mode, leads_to, same_as = fields.path, fields.is, fields.size, fields.seconds, fields.mode, fields.leads_to, fields.same_as
	return { path = type(path) == "string" and path or "", discriminator = is == "file" and "file" or is == "folder" and "folder" or is == "link" and "link" or "other", size_bytes = type(size) == "number" and size >= 0 and size or nil,
		seconds = type(seconds) == "number" and seconds or nil, mode = type(mode) == "number" and mode or 0, leads_to = type(leads_to) == "string" and leads_to or nil, same_as = type(same_as) == "string" and same_as or nil,
		is_encrypted = fields.is_encrypted == true }
end

return function(tools, start)
	--: is(tools, results.EventLoop)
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
			--: is(given, List(process_protocol.Value))
			--: is(told, results.ResultCallback(Got))
			--: returns(Running)
			uses = uses + 1
			local own, is_stopped = uses, false
			if not library or is_closed then return results.deliver_later(tools, told, results.failed(trouble and "libarchive can't be used: " .. trouble or "the archive was closed")) end
			library:call(name, given, function(got, why)
				if why then
					close()
					if is_stopped then return told({ discriminator = "stopped" }) end
					-- The process can have been killed for other reasons, so the file isn't necessarily broken.
					if why.discriminator == "gone" then return told({ discriminator = "not now", error_message = "the process that unpacks it ended unexpectedly: " .. why.text }) end
					return told(results.failed(why.discriminator == "missing" and "libarchive wasn't found: " .. why.text or "it's damaged or in an unsupported format: " .. why.text))
				end
				tools.schedule(function() if uses == own then close() end end, tools.now_ms() + IDLE_MS)
				told(results.success(got or {}))
			end)
			-- The process may be waiting for data for any length of time, so it can only be stopped by ending it.
			return { cancel = function()
				is_stopped = true
				close()
			end }
		end
		return { call = call, close = close, library = library, is_closed = function() return is_closed end }
	end

	-- Converts the result with take. trouble(): an error of the surrounding file, which is more specific.
	local function made(told, take, trouble)
		--: is(told, results.ResultCallback(T))
		--: is(take, Function({ Got }, { T }))
		--: is(trouble, Function({}, { Optional(results.ErrorResult) }))
		--: returns(results.ResultCallback(Got))
		return function(result)
			--: is(result, results.Result(Got))
			if result.discriminator == "done" then return told(results.success(take(result.value))) end
			told(result.discriminator == "failed" and trouble() or result)
		end
	end
	local function text(got)
		--: is(got, Got)
		--: returns(String)
		local first = got[1]
		return type(first) == "string" and first or ""
	end
	local function next_of(got)
		--: is(got, Got)
		--: returns(Next)
		return { entry = entry_of(got[1]) }
	end
	local function none()
		--: returns(Optional(results.ErrorResult))
		return nil
	end

	local function read(file, size, formats, filters)
		--: is(file, files.File)
		--: is(size, Optional(Number))
		--: is(formats, List(String)); is(filters, List(String))
		--: returns(Archive)
		local own, trouble, is_open = process(), nil, false
		--: is(trouble, Optional(results.ErrorResult))
		local library = own.library
		local function around()
			--: returns(Optional(results.ErrorResult))
			return trouble
		end
		local function first(told, go_on)
			--: is(told, Function({ results.ErrorResult }, {}))
			--: is(go_on, Function({}, { Running }))
			--: returns(Running)
			local steps = results.create_operation_sequence()
			local function heard(result)
				--: is(result, results.Result(Got))
				if result.discriminator ~= "done" then return told(trouble or result) end
				is_open = true
				steps.set_current_operation(go_on())
			end
			--: is(heard, results.ResultCallback(Got))
			if is_open or not library then return go_on() end
			local hearer = library:later_hearer(function(given, answer)
				local from, count = given[1], given[2]
				file.read_part({ from_byte = type(from) == "number" and from or 0, count_bytes = type(count) == "number" and count or 0 }, function(got)
					if got.discriminator == "done" then return answer(got.value) end
					trouble = trouble or got
					answer(process_protocol.NONE)
				end)
			end)
			steps.set_current_operation(own.call("read", { hearer, size or process_protocol.NONE, names(formats), names(filters) }, heard))
			return steps.operation
		end
		return { next_entry = function(told)
			return first(told, function()
				return own.call("next", {}, made(told, next_of, around))
			end)
		end, read = function(told)
			return own.call("content", {}, made(told, text, around))
		end, close = own.close, is_closed = own.is_closed }
	end

	local function packer(filter)
		--: is(filter, String)
		--: returns(single_file_compression.Packer)
		local own, is_open = process(), false
		local function call(name, given, told)
			--: is(name, String); is(given, List(process_protocol.Value)); is(told, results.ResultCallback(String))
			--: returns(Running)
			if is_open then return own.call(name, given, made(told, text, none)) end
			local steps = results.create_operation_sequence()
			steps.set_current_operation(own.call("write", { filter }, function(result)
				if result.discriminator ~= "done" then return told(result) end
				is_open = true
				steps.set_current_operation(own.call(name, given, made(told, text, none)))
			end))
			return steps.operation
		end
		return { piece = function(some, told) return call("pack", { some }, told) end, finish = function(told)
			return call("finish", {}, function(result)
				own.close()
				told(result)
			end)
		end, close = own.close }
	end

	local own = { read = read, packer = packer } --: is(own, Libarchive)
	return own
end
