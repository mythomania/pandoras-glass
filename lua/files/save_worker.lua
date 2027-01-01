-- Saves files for files.save_queue in a process of its own, because waiting for a disk can take a second or more. Returns when the app has
-- closed the connection.
--
-- Each message contains the parameters of one command for files.save_worker_tasks. The commands are carried out in order, and each is
-- answered with its error message, or "" if it succeeded.
local worker_processes = require("worker_process")
local streams = require("net.streams")
local telling = require("search.index_protocol")
local work = require("files.save_worker_tasks")

return function(sys)
	--: is(sys, worker_processes.WorkerContext)
	local perform, read, is_gone = work(sys.files, sys.memory), telling.create_decoder(), false
	local link = nil --: is(link, Optional(streams.Link))
	link = streams.create_link(sys.parent_stream, { on_data = function(data)
		for _, message in ipairs(read(data)) do
			local why = perform(telling.decode_texts(message))
			if link then link:send(telling.encode_texts({ telling.encode_texts({ why }) })) end
		end
	end, on_ended = function() is_gone = true end })
	while not is_gone do sys.wait(-1) end
end
