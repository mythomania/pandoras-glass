-- Runs the worker process of a store: connects object_store.store_worker_tasks with the process that started it (object_store.open_store).
local c_sqlite = require("c.sqlite")
local worker_processes = require("worker_process")
local content_files = require("object_store.content_files")
local store_worker_tasks = require("object_store.store_worker_tasks")
local messages = require("object_store.length_prefixed_messages")
local streams = require("net.streams")

--: StoreWorkerOptions = { process_context = worker_processes.WorkerContext, library = c_sqlite.Library, path = String }

-- Returns when the process that started this one has ended or closed the stream.
return function(options)
	--: is(options, StoreWorkerOptions)
	--: returns()
	local context = options.process_context
	local received_messages, decode_messages, is_parent_gone = {}, messages.create_message_decoder(), false
	--: is(received_messages, List(String))
	local link = streams.create_link(context.parent_stream, { on_data = function(data) for _, message in ipairs(decode_messages(data)) do received_messages[#received_messages + 1] = message end end, on_ended = function() is_parent_gone = true end })
	local function throw_random_bytes_error()
		--: returns(String)
		error("nothing is made here", 0)
	end
	local is_ok, error_message = pcall(function()
		store_worker_tasks.run_until_closed({ library = options.library, memory = context.memory, path = options.path, now_ms = context.now_ms, now_unix_seconds = context.now_unix_seconds, random_bytes = throw_random_bytes_error,
		contents = content_files.open_content_files({ files = context.files, memory = context.memory, directory = options.path .. "-contents", random_bytes = throw_random_bytes_error, now_unix_seconds = context.now_unix_seconds }),
		wait_for_messages = function(ms)
			if not is_parent_gone and #received_messages == 0 then context.wait(ms) end
			if is_parent_gone then return nil end
			local messages_since_last_wait = received_messages
			received_messages = {}
			return messages_since_last_wait
		end, send_message = function(text) link:send(messages.encode_message(text)) end })
	end)
	-- The parent process logs the error, because nobody sees the output of this one.
	if not is_ok and not is_parent_gone then
		link:send(messages.encode_message("e" .. (error_message or "")))
		while link:get_buffered_byte_count() > 0 and not is_parent_gone do context.wait(-1) end
	end
end
