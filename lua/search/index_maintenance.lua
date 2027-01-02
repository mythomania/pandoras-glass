-- Keeps indexes up to date in the process that writes them (search.index_process). Listing a source, reading its texts and indexing them
-- can use the processor for minutes, which would block the user interface in the program's own process. See docs/finding.md, "Where an
-- index is kept up to date".
--
-- The program sends requests with IndexFileClient.request_maintenance. When the state of an index changes, it receives a message, at most
-- every MIN_NOTIFICATION_INTERVAL_MS. If the process ends, the client starts maintenance again. It then begins with a new pass, so changes
-- that only the ended process knew about aren't lost.
local index_process = require("search.index_process")
local indexed_source = require("search.indexed_source")
local results = require("results")
local index_protocol = require("search.index_protocol")

local M = {}

--: local Operation = results.Operation
--: local NoValue = results.NoValue
-- The functions of the IndexedSource (search.indexed_source) that does the indexing.
-- get_source_revision(): Returns a text that changes when the client's part of the source has to know about something, see
--   on_source_revision_changed.
local IndexMaintainer = {} --: is_interface(IndexMaintainer)
function IndexMaintainer.get_index_state_with_data_losses()
	--: returns(indexed_source.IndexStateWithDataLosses)
end
function IndexMaintainer.list_pending_keys()
	--: returns(List(String))
end
function IndexMaintainer.queue_keys(item_keys)
	--: is(item_keys, List(String))
	--: returns()
end
function IndexMaintainer.refresh(on_refreshed)
	--: is(on_refreshed, results.ResultCallback(NoValue))
	--: returns(Operation)
end
function IndexMaintainer.set_indexing_paused(is_paused)
	--: is(is_paused, Boolean)
	--: returns()
end
function IndexMaintainer.close()
	--: returns()
end
function IndexMaintainer.get_source_revision()
	--: returns(String)
end
-- create_index_maintainer(index_file, arguments, on_state_changed): Returns nil and an error message if it can't be indexed. arguments: The
--   index_maintainer_arguments of the client.
--: CreateIndexMaintainer = Function({ index_process.IndexFileClient, List(String), Function({}, {}) }, { Optional(IndexMaintainer), Optional(String) })
--: IndexMaintenanceServerOptions = { create_index_maintainer = CreateIndexMaintainer, now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}) }
--: is_data_type(IndexMaintenanceServerOptions)
-- requested_refresh_count: The number of refreshes that the program has requested, which is also the number of the last one.
--   finished_refresh_count: The number of the last finished one. refresh_error_message: Why that one failed, or "".
--: MaintainedIndex = { maintainer = IndexMaintainer, encoded_arguments = String, requested_refresh_count = Number, finished_refresh_count = Number, refresh_error_message = String, is_notification_scheduled = Boolean, send_state = Function({}, {}) }
-- on_source_revision_changed(): Called when get_source_revision of the IndexMaintainer returns another value. log(line): The line never has
--   any content of items.
--: IndexMaintenanceClientOptions = { event_loop = indexed_source.EventLoopWithUnixTime, index_file = index_process.IndexFileClient, index_maintainer_arguments = List(String), on_state_changed = Function({}, {}), log = Function({ String }, {}), on_source_revision_changed = Function({}, {}) }
--: is_data_type(IndexMaintenanceClientOptions)
-- refresh_number: nil until the process has accepted the request.
--: PendingRefresh = { callback = results.ResultCallback(NoValue), refresh_number = Optional(Number), has_called_back = Boolean }

-- RETRY_MS: The delay before trying to start maintenance again after an error.
local MIN_NOTIFICATION_INTERVAL_MS, RETRY_MS = 250, 5000
local NOT_MAINTAINED_MESSAGE = "this index isn't kept up to date here"

local function yes_or_no_from_boolean(value)
	--: is(value, Boolean)
	--: returns(String)
	return value and "yes" or "no"
end

-- Returns the create_maintenance_server for index_process.serve.
function M.create_server(options)
	--: is(options, IndexMaintenanceServerOptions)
	--: returns(Function({ index_process.SendIndexRequest, Function({ List(String) }, {}) }, { index_process.IndexMaintenanceServer }))
	return function(send_request, send_message)
		--: is(send_request, index_process.SendIndexRequest); is(send_message, Function({ List(String) }, {}))
		local indexes_by_path = {} --: is(indexes_by_path, Map(String, MaintainedIndex))
		local function append_state(maintained_index, texts)
			--: is(maintained_index, Optional(MaintainedIndex)); is(texts, List(String))
			--: returns()
			if not maintained_index then
				texts[#texts + 1] = "not maintained"
				return
			end
			local state = maintained_index.maintainer.get_index_state_with_data_losses()
			local error_message = state.error_message
			for _, text in ipairs({ "maintained", yes_or_no_from_boolean(state.has_completed_pass), yes_or_no_from_boolean(state.is_up_to_date), yes_or_no_from_boolean(state.is_notified_immediately), yes_or_no_from_boolean(state.is_working), yes_or_no_from_boolean(error_message ~= nil), error_message or "", tostring(maintained_index.finished_refresh_count), maintained_index.refresh_error_message, maintained_index.maintainer.get_source_revision(), tostring(#state.data_losses) }) do texts[#texts + 1] = text end
			for _, loss in ipairs(state.data_losses) do
				local since_unix_seconds = loss.changes_missing_since_unix_seconds
				texts[#texts + 1], texts[#texts + 2], texts[#texts + 3] = loss.lost_item_description, loss.reason, since_unix_seconds and ("%.0f"):format(since_unix_seconds) or ""
			end
		end
		local function schedule_notification(maintained_index)
			--: is(maintained_index, MaintainedIndex)
			--: returns()
			if maintained_index.is_notification_scheduled then return end
			maintained_index.is_notification_scheduled = true
			options.schedule(maintained_index.send_state, options.now_ms() + MIN_NOTIFICATION_INTERVAL_MS)
		end
		local function stop(path)
			--: is(path, String)
			--: returns()
			local maintained_index = indexes_by_path[path]
			if not maintained_index then return end
			indexes_by_path[path] = nil
			options.schedule(maintained_index.send_state, nil)
			maintained_index.maintainer.close()
		end
		local function start(path, arguments)
			--: is(path, String); is(arguments, List(String))
			--: returns(MaintainedIndex)
			local encoded_arguments, existing_index = index_protocol.encode_texts(arguments), indexes_by_path[path]
			if existing_index and existing_index.encoded_arguments == encoded_arguments then return existing_index end
			stop(path)
			local created_index = nil --: is(created_index, Optional(MaintainedIndex))
			local maintainer, error_message = options.create_index_maintainer(index_process.create_index_file_client(send_request, path, send_request, nil), arguments, function() if created_index then schedule_notification(created_index) end end)
			if not maintainer then error(error_message or "it can't be indexed", 0) end
			local maintained_index = { maintainer = maintainer, encoded_arguments = encoded_arguments, requested_refresh_count = 0, finished_refresh_count = 0, refresh_error_message = "", is_notification_scheduled = false, send_state = function() end } --: is(maintained_index, MaintainedIndex)
			maintained_index.send_state = function()
				maintained_index.is_notification_scheduled = false
				if indexes_by_path[path] ~= maintained_index then return end
				local texts = { index_process.MAINTENANCE_MESSAGE, path } --: is(texts, List(String))
				append_state(maintained_index, texts)
				send_message(texts)
			end
			created_index = maintained_index
			indexes_by_path[path] = maintained_index
			return maintained_index
		end
		return { handle_maintenance_request = function(path, operation_name, arguments)
			--: is(path, String); is(operation_name, String); is(arguments, List(String))
			local response = {} --: is(response, List(String))
			if operation_name == "start" then
				append_state(start(path, arguments), response)
				return response
			elseif operation_name == "stop" then
				stop(path)
				return response
			end
			local maintained_index = indexes_by_path[path]
			if operation_name == "state" then
				append_state(maintained_index, response)
				return response
			end
			if not maintained_index then error(NOT_MAINTAINED_MESSAGE, 0) end
			if operation_name == "refresh" then
				maintained_index.requested_refresh_count = maintained_index.requested_refresh_count + 1
				local refresh_number = maintained_index.requested_refresh_count
				maintained_index.maintainer.refresh(function(result)
					if indexes_by_path[path] ~= maintained_index then return end
					maintained_index.finished_refresh_count, maintained_index.refresh_error_message = math.max(maintained_index.finished_refresh_count, refresh_number), result.discriminator == "done" and "" or results.error_message_from_result(result)
					schedule_notification(maintained_index)
				end)
				response[1] = tostring(refresh_number)
			elseif operation_name == "list pending keys" then
				local max_count = tonumber(arguments[1]) or 0
				for _, key in ipairs(maintained_index.maintainer.list_pending_keys()) do if #response < max_count then response[#response + 1] = key end end
			elseif operation_name == "queue keys" then maintained_index.maintainer.queue_keys(arguments)
			elseif operation_name == "set indexing paused" then maintained_index.maintainer.set_indexing_paused(arguments[1] == "yes")
			else error("unknown request", 0) end
			return response
		end, is_working = function()
			for _, maintained_index in pairs(indexes_by_path) do if maintained_index.maintainer.get_index_state_with_data_losses().is_working then return true end end
			return false
		end, stop_maintenance = stop, close = function()
			local paths = {} --: is(paths, List(String))
			for path in pairs(indexes_by_path) do paths[#paths + 1] = path end
			for _, path in ipairs(paths) do stop(path) end
		end }
	end
end

-- Returns the RemoteIndexer for the IndexedSource in the program that searches this file.
function M.create_client(options)
	--: is(options, IndexMaintenanceClientOptions)
	--: returns(indexed_source.RemoteIndexer)
	local event_loop, index_file = options.event_loop, options.index_file
	local state = { has_completed_pass = false, is_up_to_date = false, is_notified_immediately = false, is_working = true, error_message = nil, data_losses = {} } --: is(state, indexed_source.IndexStateWithDataLosses)
	local is_started, is_closed, is_paused, keys_before_start, source_revision, finished_refresh_count, refresh_error_message = false, false, nil, {}, nil, 0, ""
	--: is(is_started, Boolean); is(is_closed, Boolean); is(is_paused, Optional(Boolean)); is(keys_before_start, List(String)); is(source_revision, Optional(String)); is(finished_refresh_count, Number); is(refresh_error_message, String)
	local pending_refreshes = {} --: is(pending_refreshes, List(PendingRefresh))
	local function ignore_result(_) end
	--: is(ignore_result, results.ResultCallback(List(String)))

	local function finish_refresh(refresh, result)
		--: is(refresh, PendingRefresh); is(result, results.Result(NoValue))
		--: returns()
		if refresh.has_called_back then return end
		refresh.has_called_back = true
		refresh.callback(result)
	end
	-- Calls back for the refreshes that have finished. override_result: If set, calls back with this for all accepted requests instead,
	--   because their results will never be known.
	local function finish_completed_refreshes(override_result)
		--: is(override_result, Optional(results.Result(NoValue)))
		--: returns()
		local remaining_refreshes, finished_refreshes = {}, {}
		--: is(remaining_refreshes, List(PendingRefresh)); is(finished_refreshes, List(PendingRefresh))
		for _, refresh in ipairs(pending_refreshes) do
			local refresh_number = refresh.refresh_number
			if refresh.has_called_back then continue end
			if override_result and refresh_number or refresh_number and refresh_number <= finished_refresh_count then finished_refreshes[#finished_refreshes + 1] = refresh else remaining_refreshes[#remaining_refreshes + 1] = refresh end
		end
		pending_refreshes = remaining_refreshes
		for _, refresh in ipairs(finished_refreshes) do finish_refresh(refresh, override_result or refresh_error_message == "" and results.success_without_value or results.failed(refresh_error_message)) end
	end
	local function request_refresh(refresh)
		--: is(refresh, PendingRefresh)
		--: returns()
		index_file.request_maintenance("refresh", {}, function(result)
			if result.discriminator ~= "done" then return finish_refresh(refresh, result) end
			refresh.refresh_number = tonumber(result.value[1]) or 0
			finish_completed_refreshes(nil)
		end)
	end

	-- Reads the state from a response or message, starting at start_index. Returns false if the index isn't maintained in the process.
	local function apply_state(texts, start_index)
		--: is(texts, List(String)); is(start_index, Number)
		--: returns(Boolean)
		local reader = index_protocol.create_reader(texts, start_index)
		if reader.read_next_text() ~= "maintained" then return false end
		local new_state = { has_completed_pass = reader.read_next_text() == "yes", is_up_to_date = reader.read_next_text() == "yes", is_notified_immediately = reader.read_next_text() == "yes", is_working = reader.read_next_text() == "yes", error_message = nil, data_losses = {} } --: is(new_state, indexed_source.IndexStateWithDataLosses)
		local has_error, error_message = reader.read_next_text() == "yes", reader.read_next_text()
		if has_error then new_state.error_message = error_message end
		finished_refresh_count, refresh_error_message = reader.read_next_number(), reader.read_next_text()
		local new_source_revision = reader.read_next_text()
		for i = 1, reader.read_next_number() do
			local lost_item_description, reason, since_unix_seconds = reader.read_next_text(), reader.read_next_text(), tonumber(reader.read_next_text())
			new_state.data_losses[i] = { lost_item_description = lost_item_description, reason = reason, changes_missing_since_unix_seconds = since_unix_seconds }
		end
		if new_state.error_message and new_state.error_message ~= state.error_message then options.log("the index isn't complete for now: " .. (new_state.error_message or "")) end
		state = new_state
		if source_revision and source_revision ~= new_source_revision then options.on_source_revision_changed() end
		source_revision = new_source_revision
		finish_completed_refreshes(nil)
		return true
	end

	local start_maintenance
	local function fail(error_message, retry_after_ms)
		--: is(error_message, String); is(retry_after_ms, Number)
		--: returns()
		if error_message ~= state.error_message then options.log("the index isn't complete for now: " .. error_message) end
		state = { has_completed_pass = state.has_completed_pass, is_up_to_date = false, is_notified_immediately = false, is_working = false, error_message = error_message, data_losses = state.data_losses }
		event_loop.schedule(start_maintenance, event_loop.now_ms() + retry_after_ms)
		options.on_state_changed()
	end
	start_maintenance = function()
		--: returns()
		if is_closed or is_started then return end
		index_file.request_maintenance("start", options.index_maintainer_arguments, function(result)
			if is_closed or is_started or result.discriminator == "stopped" then return end
			if result.discriminator ~= "done" then return fail(results.error_message_from_result(result), result.discriminator == "not now" and result.retry_after_ms or RETRY_MS) end
			if not apply_state(result.value, 1) then return fail(NOT_MAINTAINED_MESSAGE, RETRY_MS) end
			is_started = true
			if is_paused ~= nil then index_file.request_maintenance("set indexing paused", { yes_or_no_from_boolean(is_paused == true) }, ignore_result) end
			if #keys_before_start > 0 then index_file.request_maintenance("queue keys", keys_before_start, ignore_result) end
			keys_before_start = {}
			for _, refresh in ipairs(pending_refreshes) do if not refresh.refresh_number and not refresh.has_called_back then request_refresh(refresh) end end
			options.on_state_changed()
		end)
	end
	index_file.set_maintenance_listener(function(texts)
		if is_closed then return end
		if texts[3] == "process ended" then
			if not is_started then return end
			is_started = false
			finish_completed_refreshes({ discriminator = "not now", error_message = "the indexing process ended unexpectedly", retry_after_ms = RETRY_MS })
			return fail("the indexing process ended unexpectedly", 0)
		end
		if is_started and apply_state(texts, 3) then options.on_state_changed() end
	end)
	event_loop.schedule(start_maintenance, event_loop.now_ms())

	return { get_index_state_with_data_losses = function() return state end, request_pending_keys = function(max_count, callback)
		--: is(max_count, Number); is(callback, results.ResultCallback(List(String)))
		if not is_started then return results.deliver_later(event_loop, callback, results.success({})) end
		return index_file.request_maintenance("list pending keys", { ("%d"):format(max_count) }, callback)
	end, queue_keys = function(keys)
		--: is(keys, List(String))
		if #keys == 0 then return end
		if is_started then index_file.request_maintenance("queue keys", keys, ignore_result) else for _, key in ipairs(keys) do keys_before_start[#keys_before_start + 1] = key end end
	end, refresh = function(callback)
		--: is(callback, results.ResultCallback(NoValue))
		local refresh = { callback = callback, refresh_number = nil, has_called_back = false } --: is(refresh, PendingRefresh)
		pending_refreshes[#pending_refreshes + 1] = refresh
		if is_started then request_refresh(refresh) end
		return { cancel = function() finish_refresh(refresh, { discriminator = "stopped" }) end }
	end, set_indexing_paused = function(is_indexing_paused)
		--: is(is_indexing_paused, Boolean)
		is_paused = is_indexing_paused
		if is_started then index_file.request_maintenance("set indexing paused", { yes_or_no_from_boolean(is_indexing_paused) }, ignore_result) end
	end, close = function()
		if is_closed then return end
		is_closed = true
		event_loop.schedule(start_maintenance, nil)
		index_file.set_maintenance_listener(nil)
		if is_started then index_file.request_maintenance("stop", {}, ignore_result) end
		local unfinished_refreshes = pending_refreshes
		pending_refreshes = {}
		for _, refresh in ipairs(unfinished_refreshes) do finish_refresh(refresh, { discriminator = "stopped" }) end
	end }
end

M.IndexMaintainer = IndexMaintainer
return M
