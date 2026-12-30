-- Manages the index files (search.index_file), with two processes that do the work for all of them (search.index_process): one writes, and one searches.
--
--   indexes({ start, wake, now_ms, log }) -> { open, close }; start: from worker_process.lua
--     keeping: the file that the writing process runs, in lua/, if it also keeps indexes up to date (search.index_maintenance). nil: search/index_process_start.lua, and no Filed has `kept`
--   open(path) -> a search.index_process Filed. The file is created when something is indexed, but its directory has to exist. Anyone who can read the file can read its content, so the directory should only be accessible to the user. It doesn't
--     need backups
--   close(): ends the processes. If one ends by itself, it's restarted for the next question
local companions = require("worker_process")
local filing = require("search.index_process")
local results = require("results")
local streams = require("net.streams")
local telling = require("search.index_protocol")

-- The minimum delay before restarting the process after it ended unexpectedly.
local AGAIN_MS = 5000

--: Options = { maintenance_script_path = Optional(String), start = companions.StartWorkerProcess, schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), log = Function({ String }, {}) }
--: Question = { text = String, told = results.ResultCallback(List(String)), is_over = Boolean }

local function process(opts, how)
	--: is(opts, Options); is(how, String)
	--: returns(filing.Ask, Function({}, {}), filing.Listen)
	-- Who hears what the process says of an index by itself, by the path of its file.
	local listening = {} --: is(listening, Map(String, Function({ List(String) }, {})))
	local urgent, waiting, asked, connection, is_closed, ended_at = {}, {}, nil, nil, false, nil
	--: is(urgent, List(Question)); is(waiting, List(Question)); is(asked, Optional(Question)); is(connection, Optional(streams.Link)); is(ended_at, Optional(Number)); is(is_closed, Boolean)
	local next_one

	local function tell(one, answer)
		--: is(one, Question); is(answer, results.Result(List(String)))
		--: returns()
		if one.is_over then return end
		one.is_over = true
		one.told(answer)
	end

	local function ended()
		--: returns()
		local own, question = connection, asked
		connection, asked = nil, nil
		if own then own:close() end
		if question then tell(question, { discriminator = "not now", error_message = "the indexing process ended unexpectedly", again_in_ms = AGAIN_MS }) end
		local all = {} --: is(all, List(Function({ List(String) }, {})))
		for _, hear in pairs(listening) do all[#all + 1] = hear end
		for _, hear in ipairs(all) do hear({ filing.HEARD, "", "ended" }) end
	end

	local function start()
		--: returns(Optional(String))
		local stream, why = opts.start(how == "write" and opts.maintenance_script_path or "search/index_process_start.lua", { how })
		if not stream then return why or "it can't be started" end
		local read = telling.reader()
		connection = streams.link(stream, { on_data = function(data)
			for _, message in ipairs(read(data)) do
				local said = telling.unpacked(message)
				if said[1] == filing.HEARD then
					local hear = listening[said[2] or ""]
					if hear then hear(said) end
					continue
				end
				local question = asked
				asked = nil
				if question then tell(question, results.success(said)) end
			end
			next_one()
		end, on_ended = function()
			opts.log("the indexing process ended unexpectedly")
			ended_at = opts.now_ms()
			ended()
			next_one()
		end })
		return nil
	end

	-- Sends one question at a time, so that the process reads all of it before it answers, and the two sides can't block each other with full sockets. Urgent questions come first.
	next_one = function()
		--: returns()
		while not asked do
			local one = table.remove(urgent, 1) or table.remove(waiting, 1)
			if not one then return end
			if one.is_over then continue end
			local why = is_closed and "it's closed" or nil
			if not why and not connection then
				local at = ended_at
				if at and opts.now_ms() - at < AGAIN_MS then why = "the indexing process ended unexpectedly" else why = start() end
			end
			local own = connection
			if why or not own then tell(one, { discriminator = "not now", error_message = why or "", again_in_ms = AGAIN_MS })
			else
				asked = one
				own:send(telling.packed({ one.text }))
			end
		end
	end

	local function ask(question, is_urgent, told)
		--: is(question, List(String)); is(is_urgent, Boolean); is(told, results.ResultCallback(List(String)))
		local one = { text = telling.packed(question), told = told, is_over = false } --: is(one, Question)
		if is_urgent then urgent[#urgent + 1] = one else waiting[#waiting + 1] = one end
		opts.schedule(next_one, opts.now_ms())
		return { cancel = function() if one ~= asked then tell(one, { discriminator = "stopped" }) end end }
	end
	--: is(ask, filing.Ask)
	return ask, function()
		is_closed = true
		ended()
	end, function(path, hear)
		--: is(path, String); is(hear, Optional(Function({ List(String) }, {})))
		listening[path] = hear
	end
end

return function(opts)
	--: is(opts, Options)
	local write, end_writing, listen = process(opts, "write")
	local search, end_searching = process(opts, "search")
	return { open = function(path)
		--: is(path, String)
		return filing.file(write, path, search, opts.maintenance_script_path and listen or nil)
	end, close = function()
		end_writing()
		end_searching()
	end }
end
