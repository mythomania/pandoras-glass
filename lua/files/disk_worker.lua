-- Accesses a disk for files.disks in a process of its own. Handles one request at a time until the app closes the connection. If the
-- process ends during a write, a temporary file can remain, and the destination is unchanged.
local process_protocol = require("library_process.protocol")
local worker_processes = require("worker_process")
local disk_worker_tasks = require("files.disk_worker_tasks")
local streams = require("net.streams")

return function(sys)
	--: is(sys, worker_processes.WorkerContext)
	local read, is_gone = process_protocol.reader(), false
	local work, go_on = disk_worker_tasks.work(sys.files, sys.memory, sys.random_bytes, sys.now_ms)
	local link = nil
	--: is(link, Optional(streams.Link))
	link = streams.create_link(sys.parent_stream, { on_data = function(data)
		local messages, own = read(data), link
		if not messages or not own then
			is_gone = true
			return
		end
		for _, message in ipairs(messages) do
			local list, why = nil, nil
			--: is(list, Optional(List(process_protocol.Value))); is(why, Optional(String))
			local ok, error_message = pcall(function()
				list, why = work(message.name, message.values)
			end)
			if not ok then list, why = nil, error_message end
			local answer = { word = list and "done" or "failed", id = message.id, name = "", values = list or { why or "unknown error" } }
			--: is(answer, process_protocol.Message)
			own:send(process_protocol.write(answer))
		end
	end, on_ended = function() is_gone = true end })
	-- Background work only continues while there is no request.
	while not is_gone do sys.wait(go_on() and 0 or -1) end
end
