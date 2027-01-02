-- Accesses a disk for files.disks in a process of its own. If the process ends during a write, a temporary file can remain, and the
-- destination is unchanged.
local process_protocol = require("library_process.protocol")
local worker_processes = require("worker_process")
local disk_worker_tasks = require("files.disk_worker_tasks")
local streams = require("net.streams")

-- Carries out one request at a time. Returns when the app has closed the connection.
return function(context)
	--: is(context, worker_processes.WorkerContext)
	--: returns()
	local decode_messages, is_closed = process_protocol.reader(), false
	local run_task, measure_in_background = disk_worker_tasks.create_disk_worker_tasks(context.files, context.memory, context.random_bytes, context.now_ms)
	local link = nil --: is(link, Optional(streams.Link))
	link = streams.create_link(context.parent_stream, { on_data = function(data)
		local messages, current_link = decode_messages(data), link
		if not messages or not current_link then
			is_closed = true
			return
		end
		for _, message in ipairs(messages) do
			local result_values, error_message = nil, nil --: is(result_values, Optional(List(process_protocol.Value))); is(error_message, Optional(String))
			local is_ok, raised_error = pcall(function()
				result_values, error_message = run_task(message.name, message.values)
			end)
			if not is_ok then result_values, error_message = nil, raised_error end
			local response = { word = result_values and "done" or "failed", id = message.id, name = "", values = result_values or { error_message or "unknown error" } } --: is(response, process_protocol.Message)
			current_link:send(process_protocol.write(response))
		end
	end, on_ended = function() is_closed = true end })
	-- Measures only while there is no request.
	while not is_closed do context.wait(measure_in_background() and 0 or -1) end
end
