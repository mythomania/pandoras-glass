-- The main function of the indexing processes (search.index_process), called by their entry points. search.indexes starts these processes.
local c_sqlite = require("c.sqlite")
local worker_process = require("worker_process")
local index_process = require("search.index_process")
local streams = require("net.streams")
local index_protocol = require("search.index_protocol")

-- create_maintenance_server: As in index_process.serve.
--: IndexWorkerOptions = { create_maintenance_server = Optional(Function({ index_process.SendIndexRequest, Function({ List(String) }, {}) }, { index_process.IndexMaintenanceServer })), worker_context = worker_process.WorkerContext, library = c_sqlite.Library, is_read_only = Boolean }

-- Returns when the parent process has ended or closed the connection.
return function(options)
	--: is(options, IndexWorkerOptions)
	--: returns()
	local worker_context = options.worker_context
	local encoded_requests, decode, is_disconnected = {}, index_protocol.create_decoder(), false
	--: is(encoded_requests, List(String))
	local link = streams.create_link(worker_context.parent_stream, { on_data = function(data) for _, message in ipairs(decode(data)) do encoded_requests[#encoded_requests + 1] = message end end, on_ended = function() is_disconnected = true end })
	if not options.is_read_only then worker_context.lower_priority() end
	index_process.serve({ create_maintenance_server = options.create_maintenance_server, schedule = worker_context.schedule, is_read_only = options.is_read_only, library = options.library, now_ms = worker_context.now_ms, wait_for_requests = function(max_ms)
		local until_ms = worker_context.now_ms() + max_ms
		-- wait returns whenever data arrives, even if no request is complete yet.
		while #encoded_requests == 0 and not is_disconnected do
			local remaining_ms = max_ms < 0 and -1 or math.ceil(until_ms - worker_context.now_ms())
			if max_ms >= 0 and remaining_ms <= 0 then break end
			worker_context.wait(remaining_ms)
		end
		if is_disconnected then return nil end
		local received_requests = encoded_requests
		encoded_requests = {}
		return received_requests
	end, send_encoded_response = function(text) link:send(index_protocol.encode_texts({ text })) end, delete_file = function(path)
		for _, file_suffix in ipairs({ "", "-wal", "-shm" }) do worker_context.files.remove_file_or_link(path .. file_suffix) end
	end })
end
