-- Does the long tasks of a store in a worker process, so that no window has to wait for them: sorts and indexes objects, stores large
-- contents, and syncs the disk. The process can be killed at any time, and several can work for the same store.
local c_sqlite = require("c.sqlite")
local content_files = require("object_store.content_files")
local store_database = require("object_store.store_database")
local memories = require("bind.memory")

local M = {}

-- The write-ahead log is moved into the database file completely once it has so many pages of 4 KB.
local MIN_CHECKPOINT_PAGES = 1000
-- How often the log is moved into the file while objects are sorted and indexed.
local MAX_CHECKPOINT_INTERVAL_MS = 1000
-- RETRY_MS: the pause after another process prevented something. MIN_REST_MS: the shortest pause between two tasks.
local RETRY_MS, MIN_REST_MS = 50, 1
-- How long storing a content may continue before other tasks get their turn.
local CONTENT_STEP_MS = 20

-- wait_for_messages(ms): Waits at most so long, or any time for -1. Returns the messages received since the last call
--   (object_store.length_prefixed_messages), or nil once the other process is gone.
--: StoreWorkerTaskOptions = { library = c_sqlite.Library, memory = memories.Memory, path = String, contents = content_files.ContentFiles, random_bytes = Function({ Number }, { String }), now_unix_seconds = Function({}, { Number }),
--:     now_ms = Function({}, { Number }), wait_for_messages = Function({ Number }, { Optional(List(String)) }), send_message = Function({ String }, {}) }
--: is_data_type(StoreWorkerTaskOptions)

-- Returns once wait_for_messages returns nil.
function M.run_until_closed(options)
	--: is(options, StoreWorkerTaskOptions)
	--: returns()
	local opened, open_error = store_database.open_store_database({ library = options.library, memory = options.memory, path = options.path, random_bytes = options.random_bytes, now_unix_seconds = options.now_unix_seconds,
		now_ms = options.now_ms, is_helped = true })
	if not opened then error(open_error or "", 0) end
	local database, now_ms = opened, options.now_ms
	local has_unsorted, pending_sync_count, last_checkpoint_ms, has_erased_contents = true, 0, now_ms(), true
	local content_steps = {}
	--: is(content_steps, List(content_files.StoreContentStep))
	-- Removes the files that interrupted processes left. Runs once.
	local cleanup_step = options.contents:create_cleanup_step_function(database)
	--: is(cleanup_step, Optional(Function({}, { Boolean })))
	local function store_pending_content()
		local step, start_ms = content_steps[1], now_ms()
		if not step then return end
		repeat
			local is_done, content_hash, size, error_message = step()
			if is_done then
				table.remove(content_steps, 1)
				options.send_message(content_hash and ("c%s%d"):format(content_hash, size or 0) or "x" .. (error_message or ""))
				return
			end
		until now_ms() - start_ms >= CONTENT_STEP_MS
	end
	local function checkpoint()
		--: returns(Boolean)
		local pages, is_complete = database:checkpoint_log()
		last_checkpoint_ms = now_ms()
		-- The next process that writes restarts the log, which waits for the disk. So this process writes something.
		return pages < MIN_CHECKPOINT_PAGES or not is_complete or database:sync_to_disk()
	end
	while true do
		store_pending_content()
		local start_ms, is_locked = now_ms(), false
		--: is(is_locked, Boolean)
		if pending_sync_count > 0 then
			-- Other processes can write while the log is moved into the file. After that, syncing blocks them only briefly.
			database:checkpoint_log()
			local answered_count = pending_sync_count
			if database:sync_to_disk() then
				pending_sync_count = 0
				for _ = 1, answered_count do options.send_message("s") end
			else
				is_locked = true
			end
		elseif has_erased_contents then
			has_erased_contents, is_locked = database:finish_erasing(function(named, time) options.contents:remove_erased_content(named, time) end)
		elseif has_unsorted then
			if now_ms() - last_checkpoint_ms > MAX_CHECKPOINT_INTERVAL_MS then checkpoint() end
			local unsorted_count = #database:list_unsorted_orders()
			has_unsorted, is_locked = database:process_pending_work()
			-- Only shortens the wait: whoever needs the order asks for it again anyway.
			if #database:list_unsorted_orders() < unsorted_count then options.send_message("t") end
		elseif cleanup_step and not content_steps[1] then
			if not cleanup_step() then cleanup_step = nil end
		else
			is_locked = not checkpoint()
		end
		-- Rests as long as it worked, so that other processes can write.
		local wait_ms = is_locked and RETRY_MS or (has_unsorted or pending_sync_count > 0 or has_erased_contents or cleanup_step) and math.max(MIN_REST_MS, math.ceil(now_ms() - start_ms)) or content_steps[1] and 0 or -1
		local messages = options.wait_for_messages(wait_ms)
		if not messages then break end
		for _, message in ipairs(messages) do
			local message_type = message:sub(1, 1)
			if message_type == "s" then pending_sync_count = pending_sync_count + 1 end
			if message_type == "t" then has_unsorted, has_erased_contents = true, true end
			if message_type == "c" then
				local name, path = message:match("^c([^%z]*)%z?(.*)$")
				if name then content_steps[#content_steps + 1] = options.contents:create_store_step_function(name, path ~= "" and path or nil) end
			end
		end
	end
	database:close()
end

return M
