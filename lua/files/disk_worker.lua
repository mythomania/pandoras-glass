-- Runs in the process that waits for a disk on behalf of the program (files.disks): handles one request at a time until the program exits. If that happens during a write, a temporary
-- file remains, and the target is unchanged.
--
--   companion(sys): worker_process.lua's Inside
local apart_values = require("library_process.protocol")
local worker_processes = require("worker_process")
local disk_work = require("files.disk_worker_tasks")
local streams = require("net.streams")

return function(sys)
	--: is(sys, worker_processes.WorkerContext)
	local read, is_gone = apart_values.reader(), false
	local work, go_on = disk_work.work(sys.files, sys.memory, sys.random_bytes, sys.now_ms)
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
			--: is(list, Optional(List(apart_values.Value))); is(why, Optional(String))
			local ok, trouble = pcall(function()
				list, why = work(message.name, message.values)
			end)
			if not ok then list, why = nil, trouble end
			local answer = { word = list and "done" or "failed", id = message.id, name = "", values = list or { why or "unknown error" } }
			--: is(answer, apart_values.Message)
			own:send(apart_values.write(answer))
		end
	end, on_ended = function() is_gone = true end })
	-- What goes on by itself does so whenever no request is there.
	while not is_gone do sys.wait(go_on() and 0 or -1) end
end
