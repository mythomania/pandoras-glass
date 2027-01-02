-- Manages index files (search.index_file) with two processes that do the work for all of them (search.index_process): one writes, and one
-- searches. A process that ends unexpectedly is started again for the next request.
local worker_process = require("worker_process")
local index_process = require("search.index_process")
local results = require("results")
local streams = require("net.streams")
local index_protocol = require("search.index_protocol")

-- The minimum delay before a process is started again after it ended unexpectedly.
local RESTART_DELAY_MS = 5000

-- maintenance_script_path: The entry point of the writing process, relative to lua/, if it also keeps indexes up to date
--   (search.index_maintenance). nil: search/index_process_start.lua, and request_maintenance fails.
--: IndexFileOpener = { open = Function({ String }, { index_process.IndexFileClient }), close = Function({}, {}) }
--: IndexesOptions = { maintenance_script_path = Optional(String), start_worker_process = worker_process.StartWorkerProcess, schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), log = Function({ String }, {}) }
--: is_data_type(IndexesOptions)
--: IndexRequest = { encoded_request = String, callback = results.ResultCallback(List(String)), has_called_back = Boolean }

local function create_process(options, mode)
	--: is(options, IndexesOptions); is(mode, String)
	--: returns(index_process.SendIndexRequest, Function({}, {}), index_process.SetMaintenanceListener)
	local listeners_by_path = {} --: is(listeners_by_path, Map(String, Function({ List(String) }, {})))
	local urgent_requests, waiting_requests, current_request, connection, is_closed, ended_at_ms = {}, {}, nil, nil, false, nil
	--: is(urgent_requests, List(IndexRequest)); is(waiting_requests, List(IndexRequest)); is(current_request, Optional(IndexRequest)); is(connection, Optional(streams.Link)); is(ended_at_ms, Optional(Number)); is(is_closed, Boolean)
	local send_next_request

	local function finish_request(request, result)
		--: is(request, IndexRequest); is(result, results.Result(List(String)))
		--: returns()
		if request.has_called_back then return end
		request.has_called_back = true
		request.callback(result)
	end

	local function handle_process_end()
		--: returns()
		local link, request = connection, current_request
		connection, current_request = nil, nil
		if link then link:close() end
		if request then finish_request(request, { discriminator = "not now", error_message = "the indexing process ended unexpectedly", retry_after_ms = RESTART_DELAY_MS }) end
		local listeners = {} --: is(listeners, List(Function({ List(String) }, {})))
		for _, listener in pairs(listeners_by_path) do listeners[#listeners + 1] = listener end
		for _, listener in ipairs(listeners) do listener({ index_process.MAINTENANCE_MESSAGE, "", "process ended" }) end
	end

	local function start_process()
		--: returns(Optional(String))
		local stream, error_message = options.start_worker_process(mode == "write" and options.maintenance_script_path or "search/index_process_start.lua", { mode })
		if not stream then return error_message or "it can't be started" end
		local decode = index_protocol.create_decoder()
		connection = streams.create_link(stream, { on_data = function(data)
			for _, message in ipairs(decode(data)) do
				local response = index_protocol.decode_texts(message)
				if response[1] == index_process.MAINTENANCE_MESSAGE then
					local listener = listeners_by_path[response[2] or ""]
					if listener then listener(response) end
					continue
				end
				local request = current_request
				current_request = nil
				if request then finish_request(request, results.success(response)) end
			end
			send_next_request()
		end, on_ended = function()
			options.log("the indexing process ended unexpectedly")
			ended_at_ms = options.now_ms()
			handle_process_end()
			send_next_request()
		end })
		return nil
	end

	-- Sends one request at a time, so that the process reads all of it before it responds. Otherwise both sides could block each other with
	-- full sockets. Urgent requests come first.
	send_next_request = function()
		--: returns()
		while not current_request do
			local request = table.remove(urgent_requests, 1) or table.remove(waiting_requests, 1)
			if not request then return end
			if request.has_called_back then continue end
			local error_message = is_closed and "it's closed" or nil
			if not error_message and not connection then
				local last_end_ms = ended_at_ms
				if last_end_ms and options.now_ms() - last_end_ms < RESTART_DELAY_MS then error_message = "the indexing process ended unexpectedly" else error_message = start_process() end
			end
			local link = connection
			if error_message or not link then finish_request(request, { discriminator = "not now", error_message = error_message or "", retry_after_ms = RESTART_DELAY_MS })
			else
				current_request = request
				link:send(index_protocol.encode_texts({ request.encoded_request }))
			end
		end
	end

	local function send_request(request_texts, is_urgent, callback)
		--: is(request_texts, List(String)); is(is_urgent, Boolean); is(callback, results.ResultCallback(List(String)))
		local request = { encoded_request = index_protocol.encode_texts(request_texts), callback = callback, has_called_back = false } --: is(request, IndexRequest)
		if is_urgent then urgent_requests[#urgent_requests + 1] = request else waiting_requests[#waiting_requests + 1] = request end
		options.schedule(send_next_request, options.now_ms())
		return { cancel = function() if request ~= current_request then finish_request(request, { discriminator = "stopped" }) end end }
	end
	--: is(send_request, index_process.SendIndexRequest)
	return send_request, function()
		is_closed = true
		handle_process_end()
	end, function(path, callback)
		--: is(path, String); is(callback, Optional(Function({ List(String) }, {})))
		listeners_by_path[path] = callback
	end
end

-- Returns an object with these functions:
-- open(path): Returns an IndexFileClient. The file is created when something is indexed, but its directory has to exist. Anyone who can
--   read the file can read the indexed content, so only the user should have access to the directory. The file doesn't need backups.
-- close(): Ends the processes.
return function(options)
	--: is(options, IndexesOptions)
	--: returns(IndexFileOpener)
	local send_to_writer, close_writer, set_listener = create_process(options, "write")
	local send_to_searcher, close_searcher = create_process(options, "search")
	return { open = function(path)
		--: is(path, String)
		return index_process.create_index_file_client(send_to_writer, path, send_to_searcher, options.maintenance_script_path and set_listener or nil)
	end, close = function()
		close_writer()
		close_searcher()
	end }
end
