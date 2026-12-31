-- The inside of the process that helps with a store (object_store.store_worker_tasks). object_store.open_store is the other side.
--
--   companion({ sys, library, path }): returns when the process that started it is gone, or needs it no more; sys: worker_process.lua's Inside
local c_sqlite = require("c.sqlite")
local worker_processes = require("worker_process")
local contents = require("object_store.blob_files")
local helping = require("object_store.store_worker_tasks")
local messages = require("object_store.length_prefixed_messages")
local streams = require("net.streams")

--: Options = { sys = worker_processes.WorkerContext, library = c_sqlite.Library, path = String }

return function(opts)
	--: is(opts, Options)
	local sys = opts.sys
	local heard, read, is_gone = {}, messages.create_message_decoder(), false
	--: is(heard, List(String))
	local link = streams.link(sys.parent_stream, { on_data = function(data) for _, message in ipairs(read(data)) do heard[#heard + 1] = message end end, on_ended = function() is_gone = true end })
	local function random()
		--: returns(String)
		error("nothing is made here", 0)
	end
	local ok, why = pcall(function()
		helping.serve({ library = opts.library, memory = sys.memory, path = opts.path, now_ms = sys.now_ms, clock = sys.now_unix_seconds, random_bytes = random,
		contents = contents.open({ files = sys.files, memory = sys.memory, directory = opts.path .. "-contents", random_bytes = random, clock = sys.now_unix_seconds }),
		wait = function(ms)
			if not is_gone and #heard == 0 then sys.wait(ms) end
			if is_gone then return nil end
			local said = heard
			heard = {}
			return said
		end, say = function(text) link:send(messages.encode_message(text)) end })
	end)
	-- Whoever is there says it: nobody hears this process.
	if not ok and not is_gone then
		link:send(messages.encode_message("e" .. (why or "")))
		while link:get_buffered_byte_count() > 0 and not is_gone do sys.wait(-1) end
	end
end
