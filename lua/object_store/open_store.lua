-- Opens stores (object_store.store) so that no window ever stands still for them: with a process that does what takes long (object_store.store_worker_tasks),
-- and with what is left done in small pieces while the program waits for something.
--
--   keepers({ start, memory, library, wake, files, random, now_unix_seconds, now_ms, log }) -> open
--     start: of worker_process.lua; library: c.sqlite; files: files.file_system's Files
--   open(path) -> a keeper of object_store.store, or nil and why. Makes the file, not its directory. Its large contents are in <path>-contents
--     (object_store.blob_files). Without the process it works, too:
--     then waiting for the disk is felt, a little
local c_sqlite = require("c.sqlite")
local contents = require("object_store.blob_files")
local worker_processes = require("worker_process")
local on_disk = require("files.file_system")
local memories = require("bind.memory")
local messages = require("object_store.length_prefixed_messages")
local streams = require("net.streams")
local things = require("object_store.store")

-- For how long it goes on with something before it looks whether something else has to be done.
local WORK_MS = 4
-- It's told of changes at most so often.
local TELL_MS = 20

--: Options = { start = worker_processes.StartWorkerProcess, memory = memories.Memory, library = c_sqlite.Library, schedule = Function({ Function({}, {}), Optional(Number) }, {}), files = on_disk.Files,
--:     random_bytes = Function({ Number }, { String }), now_unix_seconds = Function({}, { Number }), now_ms = Function({}, { Number }), log = Function({ String }, {}) }

return function(opts)
	--: is(opts, Options)

	-- heard(): the store may have changed in a way that it isn't told of otherwise.
	local function start(path, heard)
		--: is(path, String)
		--: is(heard, Function({}, {}))
		--: returns(Optional(things.Helper), Optional(String))
		local stream, why = opts.start("object_store/store_worker_start.lua", { path })
		if not stream then return nil, why end
		local link, is_there = nil, true
		--: is(link, Optional(streams.Link))
		local function say(text)
			--: is(text, String)
			--: returns()
			local own = link
			if own then own:send(messages.encode_message(text)) end
		end
		-- Whether it was told lately that there is something to do, and whether there was more since.
		local is_told, is_more = false, false
		local function tell()
			is_told = is_more
			if not is_more then return end
			is_more = false
			say("t")
			opts.schedule(tell, opts.now_ms() + TELL_MS)
		end
		local settling = {}
		--: is(settling, List(Function({ Boolean }, {})))
		local taking = {}
		--: is(taking, List(Function({ Boolean, Optional(String), Optional(Number), Optional(String) }, {})))
		local function ended()
			if not is_there then return end
			is_there = false
			opts.schedule(tell, nil)
			local own = link
			if own then own:close() end
			local all = settling
			settling = {}
			local coming = taking
			taking = {}
			for _, done in ipairs(all) do done(false) end
			for _, done in ipairs(coming) do done(false, nil, nil, nil) end
		end
		local trouble = nil
		--: is(trouble, Optional(String))
		local read = messages.create_message_decoder()
		link = streams.link(stream, { on_data = function(data)
			for _, message in ipairs(read(data)) do
				local kind, rest = message:sub(1, 1), message:sub(2)
				if kind == "e" then trouble = rest end
				if kind == "s" then
					local done = table.remove(settling, 1)
					if done then done(true) end
				end
				if kind == "c" or kind == "x" then
					local done = table.remove(taking, 1)
					if done and kind == "c" then done(true, rest:sub(1, 32), tonumber((rest:sub(33))), nil) end
					if done and kind == "x" then done(true, nil, nil, rest) end
				end
			end
			heard()
		end, on_ended = function()
			opts.log("the process that helps with " .. path .. " has ended, so this one does its work" .. (trouble and ": " .. trouble or ""))
			ended()
			heard()
		end })
		local helper = { tidy = function()
				if not is_there then return end
				is_more = true
				if not is_told then tell() end
			end, settle = function(done)
				settling[#settling + 1] = done
				say("s")
			end, take = function(name, from, done)
				taking[#taking + 1] = done
				say("c" .. name .. (from and "\0" .. from or ""))
			end, is_there = function() return is_there end, close = ended }
		--: is(helper, things.Helper)
		return helper
	end

	return function(path)
		--: is(path, String)
		local keeper, is_closed = nil, false
		--: is(keeper, Optional(things.StoreManager))
		local function work()
			local open = keeper
			local after = open and not is_closed and open.work(WORK_MS)
			if after then opts.schedule(work, opts.now_ms() + after) end
		end
		local function later() if not is_closed then opts.schedule(work, opts.now_ms()) end end
		-- The file has to be a store before somebody helps with it.
		local first, trouble = things.open({ library = opts.library, memory = opts.memory, path = path, random_bytes = opts.random_bytes, clock = opts.now_unix_seconds,
			now_ms = opts.now_ms, log = opts.log })
		if not first then return nil, trouble end
		local own = contents.open({ files = opts.files, memory = opts.memory, directory = path .. "-contents", random_bytes = opts.random_bytes, clock = opts.now_unix_seconds })
		local helper, problem = start(path, function()
			local open = keeper
			if open and not is_closed then
				open.notice()
				later()
			end
		end)
		if not helper then opts.log(problem or "") end
		local made, why = things.open({ library = opts.library, memory = opts.memory, path = path, random_bytes = opts.random_bytes, clock = opts.now_unix_seconds,
			now_ms = opts.now_ms, log = opts.log, contents = own, later = later, helper = helper })
		first.close()
		if not made then return nil, why end
		keeper = made
		if not helper then later() end
		local close = made.close
		made.close = function()
			is_closed = true
			opts.schedule(work, nil)
			return close()
		end
		return made
	end
end
