-- The processes that write and search index files (search.index_file), so that this doesn't block windows, and the client for them.
--
-- There are two processes: one writes, with low priority, and one only searches, so that searches don't wait for indexing. SQLite's
-- write-ahead log allows both at once. Every request gets one response, in the same order; both are lists of texts (search.index_protocol).
local c_sqlite = require("c.sqlite")
local index_file = require("search.index_file")
local property = require("search.property")
local results = require("results")
local sqlite_database = require("object_store.sqlite_database")
local index_protocol = require("search.index_protocol")

local M = {}

--: local Operation = results.Operation
-- Keeps indexes up to date inside the writing process (search.index_maintenance).
-- is_working(): Returns whether any index is being updated right now.
-- handle_maintenance_request(path, operation_name, arguments): Handles a request about the index file with this path and returns the
--   response.
local IndexMaintenanceServer = {} --: is_interface(IndexMaintenanceServer)
function IndexMaintenanceServer.is_working()
	--: returns(Boolean)
end
function IndexMaintenanceServer.handle_maintenance_request(index_path, operation_name, operation_arguments)
	--: is(index_path, String); is(operation_name, String); is(operation_arguments, List(String))
	--: returns(List(String))
end
function IndexMaintenanceServer.stop_maintenance(index_path)
	--: is(index_path, String)
	--: returns()
end
function IndexMaintenanceServer.close()
	--: returns()
end
-- set_maintenance_listener(path, listener): Sets who receives the messages of the IndexMaintenanceServer about this file. nil removes the
--   listener.
--: SetMaintenanceListener = Function({ String, Optional(Function({ List(String) }, {})) }, {})
-- create_maintenance_server(send_request, send_message): nil if this process doesn't keep indexes up to date. send_request: Handles a
-- request in this process, after the current call. send_message(texts): Sends a message to the listener in the program; it has to start
-- with MAINTENANCE_MESSAGE and the path of the file.
-- schedule: Needed for create_maintenance_server.
-- wait_for_requests(max_ms): Returns the encoded requests since the last call, or nil if the program has ended. max_ms: The maximum time to
--   wait, or -1 for no limit.
-- delete_file(path): Also has to delete the files that SQLite creates next to it.
--: IndexProcessOptions = { schedule = Optional(Function({ Function({}, {}), Optional(Number) }, {})), create_maintenance_server = Optional(Function({ SendIndexRequest, Function({ List(String) }, {}) }, { IndexMaintenanceServer })), library = c_sqlite.Library, now_ms = Function({}, { Number }), wait_for_requests = Function({ Number }, { Optional(List(String)) }), send_encoded_response = Function({ String }, {}), delete_file = Function({ String }, {}), is_read_only = Boolean }
--: is_data_type(IndexProcessOptions)
-- true_counts_by_name: For each requested name, the number of items that have a true boolean property with this name.
--: IndexedItemCounts = { item_count = Number, unread_text_count = Number, failed_text_count = Number, true_counts_by_name = Map(String, Number) }
-- send_request(request_texts, is_urgent, callback): is_urgent requests are sent before others that are waiting. If the process was
-- restarted, everything it had open is closed, and the result is "not now".
--: SendIndexRequest = Function({ List(String), Boolean, results.ResultCallback(List(String)) }, { Operation })
-- token: The token from the last completed pass.
--: PassStart = { token = String, was_pass_completed = Boolean }
-- last_pass_started_unix_seconds: nil if there was no completed pass. unread_text_counts: Only set in the last response of a search.
-- request_more_results: nil in the last response.
--: SearchResponse = { found_items = List(index_file.FoundItem), last_pass_started_unix_seconds = Optional(Number), unread_text_counts = List(index_file.UnreadTextCount), request_more_results = Optional(Function({ results.ResultCallback(SearchResponse) }, { Operation })) }
-- next_batch_size: The maximum number of items in the next response.
--: OpenSearch = { index_search = index_file.IndexFileSearch, next_batch_size = Number }
--: local NoValue = results.NoValue
-- Accesses the index file with one path. Most functions correspond to those of index_file.File.
-- request_maintenance(operation_name, arguments, callback): Sends a request to the IndexMaintenanceServer, before other waiting requests.
--   Fails if there is none.
-- set_maintenance_listener(listener): listener(texts) receives its messages. nil removes the listener.
-- remove_items(keys, includes_descendants, callback): Is sent before other waiting requests, and also overwrites the deleted data.
-- list_unread_keys_urgently: Like list_unread_keys, but sent to the searching process, for when the user waits.
-- search_items(conditions, key_prefix, callback): Only finds items whose keys start with key_prefix.
-- close(): Closes the file in both processes. delete_index_file(callback): Closes and deletes the file.
--: IndexFileClient = { request_maintenance = Function({ String, List(String), results.ResultCallback(List(String)) }, { Operation }), set_maintenance_listener = Function({ Optional(Function({ List(String) }, {})) }, {}), begin_pass = Function({ results.ResultCallback(PassStart) }, { Operation }), read_stamps = Function({ List(String), results.ResultCallback(List(String)) }, { Operation }), put_items = Function({ List(index_file.ItemToIndex), results.ResultCallback(NoValue) }, { Operation }),
--:     mark_as_existing = Function({ List(String), results.ResultCallback(NoValue) }, { Operation }), mark_prefixes_as_existing = Function({ List(String), results.ResultCallback(NoValue) }, { Operation }), remove_items = Function({ List(String), Boolean, results.ResultCallback(NoValue) }, { Operation }),
--:     end_pass = Function({ String, Boolean, Number, results.ResultCallback(NoValue) }, { Operation }), list_unread_keys = Function({ Number, results.ResultCallback(List(String)) }, { Operation }), list_unread_keys_urgently = Function({ Number, results.ResultCallback(List(String)) }, { Operation }), mark_texts_as_failed = Function({ String, results.ResultCallback(NoValue) }, { Operation }),
--:     search_items = Function({ List(property.Condition), String, results.ResultCallback(SearchResponse) }, { Operation }), count_items = Function({ List(String), results.ResultCallback(IndexedItemCounts) }, { Operation }), close = Function({}, {}), delete_index_file = Function({ results.ResultCallback(NoValue) }, { Operation }),
--:     read_indexed_items = Function({ List(String), List(String), results.ResultCallback(List(index_file.IndexedItem)) }, { Operation }) }

-- A response to a search is sent once it has as many items as the batch size, or after MAX_SEARCH_MS with what has been found.
local INITIAL_BATCH_SIZE, MAX_BATCH_SIZE, MAX_SEARCH_MS = 16, 256, 30
-- After this time without requests, deleted data is removed from the write-ahead log.
local IDLE_MS = 1000
-- Some searches are never finished, for example because the window was closed.
local MAX_OPEN_SEARCHES = 200
local REOPENED_MESSAGE = "the index is no longer open"
-- The first text of a message that isn't a response.
M.MAINTENANCE_MESSAGE = "maintenance state"
-- Requests whose operation name starts with this are passed to the IndexMaintenanceServer.
local MAINTENANCE_PREFIX = "maintenance: "
-- Appended to the path of an index file: a database that is only used as a lock.
M.LOCK_SUFFIX = ".lock"

local function is_damaged(error_message)
	--: is(error_message, String)
	--: returns(Boolean)
	return error_message:find("malformed", 1, true) ~= nil or error_message:find("not a database", 1, true) ~= nil
end

-- Handles requests until the program has ended. While it has a file open for writing, it holds a lock on it, so that another copy of the
-- program doesn't write to it as well: each copy would remove the items that only the other one has seen. The lock ends with the process.
function M.serve(options)
	--: is(options, IndexProcessOptions)
	--: returns()
	local files_by_path, changed_paths, searches_by_id, search_ids, locks_by_path = {}, {}, {}, {}, {}
	--: is(files_by_path, Map(String, index_file.File)); is(changed_paths, Map(String, Boolean)); is(searches_by_id, Map(String, OpenSearch)); is(search_ids, List(String)); is(locks_by_path, Map(String, sqlite_database.Database))
	local function unlock(path)
		--: is(path, String)
		--: returns()
		local database = locks_by_path[path]
		locks_by_path[path] = nil
		if database then database:close() end
	end
	local function lock(path)
		--: is(path, String)
		--: returns()
		if locks_by_path[path] then return end
		local database, error_message = sqlite_database.open_database(options.library, path .. M.LOCK_SUFFIX)
		if not database then error(error_message or "", 0) end
		if not pcall(function()
			database:execute("begin exclusive")
		end) then
			database:close()
			error("another copy of the program is updating this index", 0)
		end
		locks_by_path[path] = database
	end
	local function close_file(path)
		--: is(path, String)
		--: returns()
		local file = files_by_path[path]
		files_by_path[path], changed_paths[path] = nil, nil
		if file then file:close() end
	end
	local function open_file(path)
		--: is(path, String)
		--: returns(index_file.File)
		local cached_file = files_by_path[path]
		if cached_file then return cached_file end
		if not options.is_read_only then lock(path) end
		local file_options = { library = options.library, path = path, now_ms = options.now_ms, is_read_only = options.is_read_only } --: is(file_options, index_file.IndexFileOptions)
		local opened_file, error_message = index_file.open(file_options)
		if not opened_file and not options.is_read_only and is_damaged(error_message or "") then
			options.delete_file(path)
			opened_file, error_message = index_file.open(file_options)
		end
		if not opened_file then error(error_message or "", 0) end
		files_by_path[path] = opened_file
		return opened_file
	end
	local function append_next_results(id, file, response)
		--: is(id, String); is(file, index_file.File); is(response, List(String))
		--: returns()
		local open_search = searches_by_id[id]
		if not open_search then error(REOPENED_MESSAGE, 0) end
		-- Small batches first, so that the first results arrive quickly.
		local found_items, is_end = open_search.index_search.find_next_items(open_search.next_batch_size, MAX_SEARCH_MS)
		open_search.next_batch_size = math.min(2 * open_search.next_batch_size, MAX_BATCH_SIZE)
		response[#response + 1], response[#response + 2] = is_end and "yes" or "no", file:read_metadata_value("looked at")
		if is_end then searches_by_id[id] = nil end
		local unread_text_counts = is_end and file:count_unread_texts() or {}
		response[#response + 1] = tostring(#unread_text_counts)
		for _, text_count in ipairs(unread_text_counts) do response[#response + 1], response[#response + 2], response[#response + 3] = text_count.name, tostring(text_count.unread_count), tostring(text_count.failed_count) end
		for _, found_item in ipairs(found_items) do response[#response + 1], response[#response + 2] = found_item.key, found_item.stamp end
	end
	local maintenance_server = nil --: is(maintenance_server, Optional(IndexMaintenanceServer))
	local function handle_request(request)
		--: is(request, List(String))
		--: returns(List(String))
		local response, arguments, path, operation_name = { "done" }, {}, request[1] or "", request[2] or ""
		--: is(arguments, List(String))
		if operation_name:sub(1, #MAINTENANCE_PREFIX) == MAINTENANCE_PREFIX then
			local server = maintenance_server
			if not server then error("nothing keeps indexes here", 0) end
			for i = 3, #request do arguments[#arguments + 1] = request[i] end
			for _, text in ipairs(server.handle_maintenance_request(path, operation_name:sub(#MAINTENANCE_PREFIX + 1), arguments)) do response[#response + 1] = text end
			return response
		end
		if operation_name == "close" or operation_name == "delete" then
			if maintenance_server then maintenance_server.stop_maintenance(path) end
			close_file(path)
			if operation_name == "delete" then
				lock(path)
				options.delete_file(path)
			end
			unlock(path)
			if operation_name == "delete" then options.delete_file(path .. M.LOCK_SUFFIX) end
			return response
		end
		local file = open_file(path)
		if operation_name == "begin pass" then
			local token, was_pass_completed = file:begin_pass()
			response[2], response[3] = token, was_pass_completed and "yes" or "no"
			return response
		elseif operation_name == "list unread keys" then
			for _, key in ipairs(file:list_unread_keys(tonumber(request[3]) or 1)) do response[#response + 1] = key end
			return response
		elseif operation_name == "read indexed items" then
			-- The request has the number of keys, the keys, then the names.
			local count, keys = tonumber(request[3]) or 0, {} --: is(keys, List(String))
			for i = 1, count do keys[i] = request[3 + i] or "" end
			for i = 4 + count, #request do arguments[#arguments + 1] = request[i] end
			for _, indexed_item in ipairs(file:read_indexed_items(keys, arguments)) do
				response[#response + 1] = indexed_item.stamp
				index_protocol.append_properties(response, indexed_item.properties)
			end
			return response
		elseif operation_name == "count items" then
			for i = 3, #request do arguments[#arguments + 1] = request[i] end
			local count, true_counts = file:count_items(arguments)
			local unread_count, failed_count = 0, 0
			for _, text_count in ipairs(file:count_unread_texts()) do unread_count, failed_count = unread_count + text_count.unread_count, failed_count + text_count.failed_count end
			response[2], response[3], response[4] = tostring(count), tostring(unread_count), tostring(failed_count)
			for i, true_count in ipairs(true_counts) do response[i + 4] = tostring(true_count) end
			return response
		elseif operation_name == "search" then
			local id = request[3] or ""
			searches_by_id[id] = { index_search = file:search(index_protocol.create_reader(request, 5).read_next_conditions(), request[4] or ""), next_batch_size = INITIAL_BATCH_SIZE }
			search_ids[#search_ids + 1] = id
			if #search_ids > MAX_OPEN_SEARCHES then searches_by_id[table.remove(search_ids, 1) or ""] = nil end
			append_next_results(id, file, response)
			return response
		elseif operation_name == "continue search" then
			append_next_results(request[3] or "", file, response)
			return response
		elseif operation_name == "put items" then
			changed_paths[path] = true
			local reader, items = index_protocol.create_reader(request, 3), {}
			--: is(items, List(index_file.ItemToIndex))
			for i = 1, reader.read_next_number() do
				local key, stamp, has_properties, unread_text_names = reader.read_next_text(), reader.read_next_text(), reader.read_next_text() == "yes", {}
				--: is(unread_text_names, List(String))
				for name_index = 1, reader.read_next_number() do unread_text_names[name_index] = reader.read_next_text() end
				items[i] = { key = key, stamp = stamp, properties = has_properties and reader.read_next_properties() or nil, unread_text_names = unread_text_names }
			end
			file:put_items(items)
			return response
		end
		for i = 3, #request do arguments[#arguments + 1] = request[i] end
		if operation_name == "read stamps" then
			for _, stamp in ipairs(file:read_stamps(arguments)) do response[#response + 1] = stamp end
			return response
		elseif operation_name == "mark as existing" then file:mark_as_existing(arguments)
		elseif operation_name == "mark prefixes as existing" then file:mark_prefixes_as_existing(arguments)
		else
			changed_paths[path] = true
			local first_argument = table.remove(arguments, 1) or ""
			if operation_name == "remove items" then
				file:remove_items(arguments, first_argument == "with descendants")
				-- The write-ahead log still has the deleted data, which must not remain readable.
				file:checkpoint_log()
			elseif operation_name == "end pass" then file:end_pass(first_argument, arguments[1] == "complete", tonumber(arguments[2]) or 0)
			elseif operation_name == "mark texts as failed" then file:mark_texts_as_failed(first_argument)
			else error("unknown request", 0) end
		end
		return response
	end
	local function create_response(request)
		--: is(request, List(String))
		--: returns(List(String))
		local is_success, response_or_error = pcall(function() return handle_request(request) end)
		if is_success then return response_or_error end
		if is_damaged(response_or_error) then
			-- The file is created again when the next pass begins.
			local path = request[1] or ""
			pcall(function()
				close_file(path)
				if not options.is_read_only then options.delete_file(path) end
			end)
			return { "reopened", REOPENED_MESSAGE }
		end
		return { response_or_error == REOPENED_MESSAGE and "reopened" or "failed", response_or_error }
	end
	local create_server, schedule = options.create_maintenance_server, options.schedule
	if create_server and schedule then
		maintenance_server = create_server(function(request, _, callback)
			local is_finished = false
			schedule(function()
				if is_finished then return end
				is_finished = true
				callback(results.success(create_response(request)))
			end, options.now_ms())
			return { cancel = function()
				if is_finished then return end
				is_finished = true
				callback({ discriminator = "stopped" })
			end }
		end, function(message_texts) options.send_encoded_response(index_protocol.encode_texts(message_texts)) end)
	end
	while true do
		local encoded_requests = options.wait_for_requests(next(changed_paths) and IDLE_MS or -1)
		if not encoded_requests then break end
		-- The requests of the maintenance server aren't in encoded_requests. While it's working, the log isn't emptied every second,
		-- because that copies everything that was written since.
		if #encoded_requests == 0 and not (maintenance_server and maintenance_server.is_working()) then
			for path in pairs(changed_paths) do
				local file = files_by_path[path]
				if file then pcall(function()
					file:checkpoint_log()
				end) end
			end
			changed_paths = {}
		end
		for _, encoded_request in ipairs(encoded_requests) do
			options.send_encoded_response(index_protocol.encode_texts(create_response(index_protocol.decode_texts(encoded_request))))
		end
	end
	if maintenance_server then maintenance_server.close() end
	for _, file in pairs(files_by_path) do file:close() end
	for _, database in pairs(locks_by_path) do database:close() end
end

local last_search_id = 0

-- create_index_file_client(send_request, path, send_search_request, set_listener): send_request sends to the writing process,
-- send_search_request to the searching one.
function M.create_index_file_client(send_request, path, send_search_request, set_listener)
	--: is(send_request, SendIndexRequest); is(path, String); is(send_search_request, SendIndexRequest); is(set_listener, Optional(SetMaintenanceListener))
	--: returns(IndexFileClient)
	local function send_to_process(sender, operation_name, arguments, is_urgent, callback)
		--: is(sender, SendIndexRequest); is(operation_name, String); is(arguments, List(String)); is(is_urgent, Boolean); is(callback, results.ResultCallback(List(String)))
		--: returns(Operation)
		local request = { path, operation_name }
		for i, argument in ipairs(arguments) do request[i + 2] = argument end
		return sender(request, is_urgent, function(result)
			if result.discriminator ~= "done" then return callback(result) end
			local response = result.value
			if response[1] == "done" then return callback(result) end
			if response[1] == "reopened" then return callback({ discriminator = "not now", error_message = response[2] or "", retry_after_ms = 0 }) end
			callback(results.failed(response[2] or ""))
		end)
	end
	local function send(operation_name, arguments, is_urgent, callback)
		--: is(operation_name, String); is(arguments, List(String)); is(is_urgent, Boolean); is(callback, results.ResultCallback(List(String)))
		--: returns(Operation)
		return send_to_process(send_request, operation_name, arguments, is_urgent, callback)
	end
	local function send_without_value(operation_name, arguments, callback)
		--: is(operation_name, String); is(arguments, List(String)); is(callback, results.ResultCallback(NoValue))
		--: returns(Operation)
		return send(operation_name, arguments, false, function(result) if result.discriminator == "done" then callback(results.success_without_value) else callback(result) end end)
	end
	-- Passes on the texts of a response after the first, which is its status.
	local function create_list_callback(callback)
		--: is(callback, results.ResultCallback(List(String)))
		--: returns(results.ResultCallback(List(String)))
		return function(result)
			--: is(result, results.Result(List(String)))
			if result.discriminator ~= "done" then return callback(result) end
			local texts = {}
			--: is(texts, List(String))
			for i = 2, #result.value do texts[i - 1] = result.value[i] end
			callback(results.success(texts))
		end
	end
	local function create_search_callback(id, callback)
		--: is(id, String); is(callback, results.ResultCallback(SearchResponse))
		--: returns(results.ResultCallback(List(String)))
		return function(result)
			--: is(result, results.Result(List(String)))
			if result.discriminator ~= "done" then return callback(result) end
			local reader = index_protocol.create_reader(result.value, 2)
			local is_end, last_pass_started_unix_seconds, unread_text_counts, found_items = reader.read_next_text() == "yes", tonumber(reader.read_next_text()), {}, {}
			--: is(unread_text_counts, List(index_file.UnreadTextCount)); is(found_items, List(index_file.FoundItem))
			local count = reader.read_next_number()
			for i = 1, count do
				local name = reader.read_next_text()
				local unread_count = reader.read_next_number()
				unread_text_counts[i] = { name = name, unread_count = unread_count, failed_count = reader.read_next_number() }
			end
			for i = 2 + 3 + count * 3, #result.value, 2 do found_items[#found_items + 1] = { key = result.value[i] or "", stamp = result.value[i + 1] or "" } end
			local search_response = { found_items = found_items, last_pass_started_unix_seconds = last_pass_started_unix_seconds, unread_text_counts = unread_text_counts, request_more_results = nil } --: is(search_response, SearchResponse)
			if not is_end then search_response.request_more_results = function(more_callback) return send_to_process(send_search_request, "continue search", { id }, true, create_search_callback(id, more_callback)) end end
			callback(results.success(search_response))
		end
	end
	return { request_maintenance = function(operation_name, arguments, callback) return send(MAINTENANCE_PREFIX .. operation_name, arguments, true, create_list_callback(callback)) end, set_maintenance_listener = function(callback) if set_listener then set_listener(path, callback) end end, begin_pass = function(callback)
		return send("begin pass", {}, false, function(result)
			if result.discriminator ~= "done" then return callback(result) end
			local pass_start = { token = result.value[2] or "", was_pass_completed = result.value[3] == "yes" } --: is(pass_start, PassStart)
			callback(results.success(pass_start))
		end)
	end, read_stamps = function(keys, callback) return send("read stamps", keys, false, create_list_callback(callback)) end, put_items = function(items, callback)
		--: is(items, List(index_file.ItemToIndex))
		local arguments = { tostring(#items) }
		--: is(arguments, List(String))
		for _, item in ipairs(items) do
			local properties = item.properties
			arguments[#arguments + 1], arguments[#arguments + 2], arguments[#arguments + 3], arguments[#arguments + 4] = item.key, item.stamp, properties and "yes" or "no", tostring(#item.unread_text_names)
			for _, name in ipairs(item.unread_text_names) do arguments[#arguments + 1] = name end
			if properties then index_protocol.append_properties(arguments, properties) end
		end
		return send_without_value("put items", arguments, callback)
	end, mark_as_existing = function(keys, callback) return send_without_value("mark as existing", keys, callback) end, mark_prefixes_as_existing = function(prefixes, callback) return send_without_value("mark prefixes as existing", prefixes, callback) end,
		remove_items = function(keys, includes_descendants, callback)
			local arguments = { includes_descendants and "with descendants" or "" }
			for i, key in ipairs(keys) do arguments[i + 1] = key end
			return send("remove items", arguments, true, function(result) if result.discriminator == "done" then callback(results.success_without_value) else callback(result) end end)
		end, end_pass = function(token, is_complete, started_unix_seconds, callback) return send_without_value("end pass", { token, is_complete and "complete" or "", ("%.0f"):format(started_unix_seconds) }, callback) end,
		read_indexed_items = function(keys, names, callback)
			local arguments = { tostring(#keys) } --: is(arguments, List(String))
			for _, key in ipairs(keys) do arguments[#arguments + 1] = key end
			for _, name in ipairs(names) do arguments[#arguments + 1] = name end
			return send_to_process(send_search_request, "read indexed items", arguments, true, function(result)
				if result.discriminator ~= "done" then return callback(result) end
				local reader, indexed_items = index_protocol.create_reader(result.value, 2), {} --: is(indexed_items, List(index_file.IndexedItem))
				for i = 1, #keys do
					local stamp = reader.read_next_text()
					indexed_items[i] = { stamp = stamp, properties = reader.read_next_properties() }
				end
				callback(results.success(indexed_items))
			end)
		end,
		list_unread_keys = function(max_count, callback) return send("list unread keys", { tostring(max_count) }, false, create_list_callback(callback)) end, list_unread_keys_urgently = function(max_count, callback) return send_to_process(send_search_request, "list unread keys", { tostring(max_count) }, true, create_list_callback(callback)) end, mark_texts_as_failed = function(key, callback) return send_without_value("mark texts as failed", { key }, callback) end,
		count_items = function(names, callback)
			return send_to_process(send_search_request, "count items", names, true, function(result)
				if result.discriminator ~= "done" then return callback(result) end
				local response = result.value
				local counts = { item_count = tonumber(response[2]) or 0, unread_text_count = tonumber(response[3]) or 0, failed_text_count = tonumber(response[4]) or 0, true_counts_by_name = {} } --: is(counts, IndexedItemCounts)
				for i, name in ipairs(names) do counts.true_counts_by_name[name] = tonumber(response[i + 4]) or 0 end
				callback(results.success(counts))
			end)
		end,
		search_items = function(conditions, key_prefix, callback)
			last_search_id = last_search_id + 1
			local id = tostring(last_search_id)
			local arguments = { id, key_prefix }
			index_protocol.append_conditions(arguments, conditions)
			return send_to_process(send_search_request, "search", arguments, true, create_search_callback(id, callback))
		end, close = function()
			send_to_process(send_search_request, "close", {}, false, function() end)
			send("close", {}, false, function() end)
		end, delete_index_file = function(callback)
			send_to_process(send_search_request, "close", {}, true, function() end)
			return send_without_value("delete", {}, callback)
		end }
end

M.IndexMaintenanceServer = IndexMaintenanceServer
return M
