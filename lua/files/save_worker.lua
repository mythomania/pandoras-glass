-- Saves files for files.save_queue in a process of its own, because waiting for a disk can take a second or more.
local worker_processes = require("worker_process")
local streams = require("net.streams")
local index_protocol = require("search.index_protocol")
local save_worker_tasks = require("files.save_worker_tasks")

-- Returns when the app has closed the connection. Each message contains the parameters of one command for files.save_worker_tasks. The
-- commands are carried out in order, and each is answered with its error message, or "" if it succeeded.
return function(context)
	--: is(context, worker_processes.WorkerContext)
	--: returns()
	local run_command, decode_messages, is_closed = save_worker_tasks(context.files, context.memory), index_protocol.create_decoder(), false
	local link = nil --: is(link, Optional(streams.Link))
	link = streams.create_link(context.parent_stream, { on_data = function(data)
		for _, message in ipairs(decode_messages(data)) do
			local error_message = run_command(index_protocol.decode_texts(message))
			if link then link:send(index_protocol.encode_texts({ index_protocol.encode_texts({ error_message }) })) end
		end
	end, on_ended = function() is_closed = true end })
	while not is_closed do context.wait(-1) end
end
