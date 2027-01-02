-- Opens stores (object_store.store) in a way that never blocks a window: a worker process does the long tasks
-- (object_store.store_worker_tasks), and this process does the rest in small steps while the program is idle.
local c_sqlite = require("c.sqlite")
local content_files = require("object_store.content_files")
local worker_processes = require("worker_process")
local file_system = require("files.file_system")
local memories = require("bind.memory")
local messages = require("object_store.length_prefixed_messages")
local streams = require("net.streams")
local object_store = require("object_store.store")

-- How long process_pending_work may run before the program can do something else.
local WORK_SLICE_MS = 4
-- The minimum interval between two notifications of the worker.
local MIN_NOTIFY_INTERVAL_MS = 20

-- schedule(callback, at_ms): Calls callback() at this time of now_ms(). Replaces an earlier time for the same callback. nil: cancels it.
--: OpenStoreOptions = { start_worker_process = worker_processes.StartWorkerProcess, memory = memories.Memory, library = c_sqlite.Library, schedule = Function({ Function({}, {}), Optional(Number) }, {}), files = file_system.FileSystem,
--:     random_bytes = Function({ Number }, { String }), now_unix_seconds = Function({}, { Number }), now_ms = Function({}, { Number }), log = Function({ String }, {}) }
--: is_data_type(OpenStoreOptions)

-- Returns open(path), which returns a StoreManager, or nil and an error message. It creates the file if it doesn't exist, but not its
-- directory. The large contents are in the directory "<path>-contents" (object_store.content_files). If the worker process can't be
-- started, or ends, this process does its work. Then waiting for the disk is slightly noticeable.
return function(options)
	--: is(options, OpenStoreOptions)
	--: returns(Function({ String }, { Optional(object_store.StoreManager), Optional(String) }))

	-- on_worker_message(): Called after each batch of messages from the worker, and when it ends.
	local function start_worker(path, on_worker_message)
		--: is(path, String)
		--: is(on_worker_message, Function({}, {}))
		--: returns(Optional(object_store.StoreWorker), Optional(String))
		local stream, error_message = options.start_worker_process("object_store/store_worker_start.lua", { path })
		if not stream then return nil, error_message end
		local link, is_running = nil, true
		--: is(link, Optional(streams.Link))
		local function send_message(text)
			--: is(text, String)
			--: returns()
			local open_link = link
			if open_link then open_link:send(messages.encode_message(text)) end
		end
		-- was_notified: the worker was notified less than MIN_NOTIFY_INTERVAL_MS ago. has_new_work: there was more work since then.
		local was_notified, has_new_work = false, false
		local function notify_worker()
			was_notified = has_new_work
			if not has_new_work then return end
			has_new_work = false
			send_message("t")
			options.schedule(notify_worker, options.now_ms() + MIN_NOTIFY_INTERVAL_MS)
		end
		local sync_callbacks = {}
		--: is(sync_callbacks, List(Function({ Boolean }, {})))
		local content_callbacks = {}
		--: is(content_callbacks, List(Function({ Boolean, Optional(String), Optional(Number), Optional(String) }, {})))
		local function stop_worker()
			if not is_running then return end
			is_running = false
			options.schedule(notify_worker, nil)
			local open_link = link
			if open_link then open_link:close() end
			local pending_sync_callbacks = sync_callbacks
			sync_callbacks = {}
			local pending_content_callbacks = content_callbacks
			content_callbacks = {}
			for _, callback in ipairs(pending_sync_callbacks) do callback(false) end
			for _, callback in ipairs(pending_content_callbacks) do callback(false, nil, nil, nil) end
		end
		local worker_error = nil
		--: is(worker_error, Optional(String))
		local decode_messages = messages.create_message_decoder()
		link = streams.create_link(stream, { on_data = function(data)
			for _, message in ipairs(decode_messages(data)) do
				local message_type, message_content = message:sub(1, 1), message:sub(2)
				if message_type == "e" then worker_error = message_content end
				if message_type == "s" then
					local callback = table.remove(sync_callbacks, 1)
					if callback then callback(true) end
				end
				if message_type == "c" or message_type == "x" then
					local callback = table.remove(content_callbacks, 1)
					if callback and message_type == "c" then callback(true, message_content:sub(1, 32), tonumber((message_content:sub(33))), nil) end
					if callback and message_type == "x" then callback(true, nil, nil, message_content) end
				end
			end
			on_worker_message()
		end, on_ended = function()
			options.log("the process that helps with " .. path .. " has ended, so this one does its work" .. (worker_error and ": " .. worker_error or ""))
			stop_worker()
			on_worker_message()
		end })
		local store_worker = { notify_pending_work = function()
				if not is_running then return end
				has_new_work = true
				if not was_notified then notify_worker() end
			end, sync = function(callback)
				sync_callbacks[#sync_callbacks + 1] = callback
				send_message("s")
			end, store_content = function(name, source_path, callback)
				content_callbacks[#content_callbacks + 1] = callback
				send_message("c" .. name .. (source_path and "\0" .. source_path or ""))
			end, is_running = function() return is_running end, close = stop_worker }
		--: is(store_worker, object_store.StoreWorker)
		return store_worker
	end

	return function(path)
		--: is(path, String)
		local store_manager, is_closed = nil, false
		--: is(store_manager, Optional(object_store.StoreManager))
		local function process_pending_work()
			local open = store_manager
			local delay_ms = open and not is_closed and open.process_pending_work(WORK_SLICE_MS)
			if delay_ms then options.schedule(process_pending_work, options.now_ms() + delay_ms) end
		end
		local function schedule_processing() if not is_closed then options.schedule(process_pending_work, options.now_ms()) end end
		-- Creates the store before the worker process opens it.
		local temporary_manager, open_error = object_store.open({ library = options.library, memory = options.memory, path = path, random_bytes = options.random_bytes, now_unix_seconds = options.now_unix_seconds,
			now_ms = options.now_ms, log = options.log })
		if not temporary_manager then return nil, open_error end
		local store_contents = content_files.open_content_files({ files = options.files, memory = options.memory, directory = path .. "-contents", random_bytes = options.random_bytes, now_unix_seconds = options.now_unix_seconds })
		local store_worker, worker_error = start_worker(path, function()
			local open = store_manager
			if open and not is_closed then
				open.detect_external_changes()
				schedule_processing()
			end
		end)
		if not store_worker then options.log(worker_error or "") end
		local opened_manager, reopen_error = object_store.open({ library = options.library, memory = options.memory, path = path, random_bytes = options.random_bytes, now_unix_seconds = options.now_unix_seconds,
			now_ms = options.now_ms, log = options.log, content_files = store_contents, schedule_processing = schedule_processing, store_worker = store_worker })
		temporary_manager.close()
		if not opened_manager then return nil, reopen_error end
		store_manager = opened_manager
		if not store_worker then schedule_processing() end
		local close_manager = opened_manager.close
		opened_manager.close = function()
			is_closed = true
			options.schedule(process_pending_work, nil)
			return close_manager()
		end
		return opened_manager
	end
end
