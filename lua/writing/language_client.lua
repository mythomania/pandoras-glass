-- A client of the Language Server Protocol (3.17): a language assistant that gets its answers from a language server.
--
-- The server is started when the first text is opened and stopped when the last one is closed. A text that is opened several times, for
-- example in several windows, is one text for the server, with the content that was set last. The other OpenTexts fail then and have to be
-- opened again.
--
-- Answers are only returned if they are for the requested version of the text. If the server has diagnosticProvider, the problems are
-- requested. Otherwise, the version in its notification is trusted. For a server that sends no version, such as harper-ls, a separate
-- server process that only gets this version is started for each check of a changed text.
--
-- What the server doesn't support is nil in the OpenText. Its requests to edit files or show something are declined. Its error messages
-- aren't shown, because they can contain parts of the text.
local folders = require("folders.folder")
local followed_files = require("folders.file_watcher")
local language_assistants = require("writing.language_assistant")
local process_runner = require("commands.process_runner")
local json = require("web.json")
local language_server_protocol = require("writing.language_server_protocol")
local path_capabilities = require("commands.path_capabilities")
local results = require("results")
local rpc = require("net.json_rpc_peer")
local schema = require("net.json_schema")
local argument_list = require("commands.argument_list")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local WatchFiles = followed_files.WatchFiles
-- server_name: For error messages; nil: "The language server".
-- program: Has to be sandboxed, because it reads files from strangers. Otherwise, opening a text fails. It has no network access.
-- folder, folder_capability: The project folder, for this process and for the server. Read access is enough.
-- home_folder_capability: The server's working directory and HOME. nil: it runs in the project folder, and HOME is its own /tmp, so nothing
-- that it writes is kept.
-- language_id_by_extension: The language IDs of the protocol, by file extension without the dot.
-- response_timeout_ms: For its start, and for each request.
-- watch_files: Reports the files in the folder that other programs have changed. nil: the server isn't notified of them.
-- on_refresh_needed(): The problems can be different although no text has changed, or the server has ended and the texts have to be opened
-- again.
--: LanguageClientOptions = { event_loop = results.EventLoop, server_name = Optional(String), program = process_runner.Program, server_command = argument_list.Call, folder = folders.Folder, folder_capability = path_capabilities.PathCapability, home_folder_capability = Optional(path_capabilities.PathCapability), language_id_by_extension = Map(String, String), response_timeout_ms = Number, max_memory_bytes = Optional(Number), watch_files = Optional(WatchFiles), on_refresh_needed = Optional(Function({}, {})) }
--: is_data_type(LanguageClientOptions)
--: ServerProcess = { peer = rpc.JsonRpcPeer, stop = Function({}, {}) }
-- A server that has been initialized. last_version_by_uri: Also has the texts that were closed, because a version number must not be used
-- twice. text_change_count: How often any text was opened, changed or closed. sends_unversioned_diagnostics: It has sent diagnostics without a
-- version. on_server_stopped: Called when the session ends.
--: ServerSession = { peer = rpc.JsonRpcPeer, stop = Function({}, {}), server_capabilities = Fields, uses_utf8_positions = Boolean, open_text_by_uri = Map(String, ServerText), last_version_by_uri = Map(String, Number), text_change_count = Number, sends_unversioned_diagnostics = Boolean, on_server_stopped = Set(Function({}, {})), stop_watching_files = Optional(Function({}, {})) }
-- A text that is open on the server. diagnostics: Those of this version, or nil if they aren't known yet. on_diagnostics: Waits for them.
-- stop_separate_check: Stops the separate server that checks this version. open_count: How many TextOpenings there are.
--: ServerText = { text_uri = String, language_id = String, version_number = Number, content = String, diagnostics = Optional(List(Json)), on_diagnostics = List(Function({ List(Json) }, {})), stop_separate_check = Optional(Function({}, {})), open_count = Number }
-- One call of open. current_version: The version of its latest OpenText, or nil if it was closed.
--: TextOpening = { current_version = Optional(Number) }
-- Receives the session, or nil and an error message.
--: SessionCallback = Function({ Optional(ServerSession), String }, {})
-- A range in a file as the server returned it, not yet converted to byte offsets. version_number: nil if the server didn't return one.
--: ServerTextEdit = { text_uri = String, version_number = Optional(Number), range = Json, new_text = String }

-- If the server has ended unexpectedly MAX_UNEXPECTED_ENDS times within UNEXPECTED_ENDS_PERIOD_MS, it isn't started again until that time
-- is over.
local MAX_UNEXPECTED_ENDS, UNEXPECTED_ENDS_PERIOD_MS = 3, 60000
-- A server that has this many bytes of unread input is stopped.
local MAX_BUFFERED_BYTES = 64 * 2 ^ 20
-- The maximum size (bytes) of the texts in a source excerpt.
local MAX_EXCERPT_TEXT_BYTES = 300
-- FileChangeType of the protocol.
local FILE_CHANGE_TYPES = { new = 1, changed = 2, gone = 3 } --: is(FILE_CHANGE_TYPES, Map(String, Number))
local FILES_CHANGED_METHOD = "workspace/didChangeWatchedFiles"

local get_fields, get_items, get_text, get_number = schema.fields_from_json, schema.items_from_json, schema.text_from_json, schema.number_from_json
local NO_FIELDS = {} --: is(NO_FIELDS, Fields)
local JSON_NULL = { discriminator = "null" } --: is(JSON_NULL, Json)
local function json_object(fields)
	--: is(fields, Fields)
	--: returns(Json)
	return { discriminator = "object", fields = fields }
end
local function json_list(items)
	--: is(items, List(Json))
	--: returns(Json)
	return { discriminator = "list", items = items }
end

local percent_encode_path, percent_decode_uri = language_server_protocol.percent_encode_path, language_server_protocol.percent_decode_uri

-- The line starts of the last text, since many positions are often converted for the same text.
local last_text, last_line_starts = nil, {} --: is(last_text, Optional(String)); is(last_line_starts, List(Number))
local function get_line_starts(text)
	--: is(text, String)
	--: returns(List(Number))
	if text ~= last_text then last_text, last_line_starts = text, language_server_protocol.list_line_starts(text) end
	return last_line_starts
end
local function shorten(text)
	--: is(text, String)
	--: returns(String)
	return #text > MAX_EXCERPT_TEXT_BYTES and text:sub(1, MAX_EXCERPT_TEXT_BYTES):gsub("[\192-\255][\128-\191]*$", "") or text
end
local function create_source_excerpt(content, start_byte, end_byte)
	--: is(content, String); is(start_byte, Number); is(end_byte, Number)
	--: returns(language_assistants.SourceExcerpt)
	local line_starts = get_line_starts(content)
	local line = language_server_protocol.position_from_byte_offset(content, line_starts, start_byte, true)
	local line_start = line_starts[line + 1] or 1
	return { line_number = line + 1, line_text = shorten(content:match("^[^\r\n]*", line_start) or ""), name_text = shorten(content:sub(start_byte + 1, end_byte)) }
end

local function json_position_from_byte_offset(text, byte_offset, is_utf8)
	--: is(text, String); is(byte_offset, Number); is(is_utf8, Boolean)
	--: returns(Json)
	local line, character = language_server_protocol.position_from_byte_offset(text, get_line_starts(text), byte_offset, is_utf8)
	return json_object({ line = line, character = character })
end
local function byte_offset_from_json_position(text, position, is_utf8)
	--: is(text, String); is(position, Optional(Json)); is(is_utf8, Boolean)
	--: returns(Number)
	local position_fields = get_fields(position) or NO_FIELDS
	return language_server_protocol.byte_offset_from_position(text, get_line_starts(text), get_number(position_fields.line) or 0, get_number(position_fields.character) or 0, is_utf8)
end

function M.create_assistant(options)
	--: is(options, LanguageClientOptions)
	--: returns(language_assistants.LanguageAssistant)
	local event_loop, server_name = options.event_loop, options.server_name or "The language server"
	local folder_uri = "file://" .. percent_encode_path((options.folder_capability.path:gsub("/$", ""))) .. "/"
	local function uri_from_relative_path(relative_path)
		--: is(relative_path, String)
		--: returns(String)
		return folder_uri .. percent_encode_path(relative_path)
	end
	-- Returns nil for files outside of the folder, such as the libraries of a language.
	local function relative_path_from_uri(uri)
		--: is(uri, String)
		--: returns(Optional(String))
		local decoded_uri, decoded_folder_uri = percent_decode_uri(uri), percent_decode_uri(folder_uri)
		return decoded_uri:sub(1, #decoded_folder_uri) == decoded_folder_uri and decoded_uri:sub(#decoded_folder_uri + 1) or nil
	end

	local current_session, session_callbacks, stop_starting, is_closed = nil, nil, nil, false
	--: is(current_session, Optional(ServerSession)); is(session_callbacks, Optional(List(SessionCallback))); is(stop_starting, Optional(Function({}, {})))
	-- unexpected_end_times: When the server has ended unexpectedly. wants_files: It has registered for notifications of changed files.
	local unexpected_end_times, wants_files = {}, false
	--: is(unexpected_end_times, List(Number)); is(wants_files, Boolean)
	local function request_refresh()
		local on_refresh_needed = options.on_refresh_needed
		if on_refresh_needed and not is_closed then on_refresh_needed() end
	end
	local function end_session(session)
		--: is(session, ServerSession)
		--: returns()
		local stop_watching_files = session.stop_watching_files
		session.stop_watching_files = nil
		if stop_watching_files then stop_watching_files() end
		for stop in pairs(session.on_server_stopped) do stop() end
		for _, text in pairs(session.open_text_by_uri) do
			local stop_separate_check = text.stop_separate_check
			if stop_separate_check then stop_separate_check() end
		end
	end
	local function fail_session(error_message)
		--: is(error_message, String)
		--: returns()
		local session, callbacks = current_session, session_callbacks
		current_session, session_callbacks = nil, nil
		if session then end_session(session) end
		for _, callback in ipairs(callbacks or {}) do callback(nil, error_message) end
	end
	local function handle_unexpected_end(error_message)
		--: is(error_message, String)
		--: returns()
		local had_session = current_session ~= nil
		unexpected_end_times[#unexpected_end_times + 1] = event_loop.now_ms()
		if #unexpected_end_times > MAX_UNEXPECTED_ENDS then table.remove(unexpected_end_times, 1) end
		fail_session(error_message)
		if had_session then request_refresh() end
	end
	-- Stops the server if no text is open.
	local function stop_unused_session(session)
		--: is(session, ServerSession)
		--: returns()
		if current_session ~= session or next(session.open_text_by_uri) ~= nil then return end
		current_session = nil
		end_session(session)
		session.stop()
	end

	-- Starts a server. on_notification(method, params): Called for its notifications. on_unexpected_end(error_message): Called once if it
	-- ends unexpectedly. on_ready(server, capabilities): Called after its initialization. Returns a function that stops it.
	local function start_server(on_notification, on_unexpected_end, on_ready)
		--: is(on_notification, Function({ String, Fields }, {})); is(on_unexpected_end, Function({ String }, {})); is(on_ready, Function({ ServerProcess, Fields }, {}))
		--: returns(Function({}, {}))
		local program, readable_paths, is_over = options.program, {}, false
		--: is(readable_paths, List(path_capabilities.PathCapability))
		for _, path_capability in ipairs(options.server_command.path_capabilities) do readable_paths[#readable_paths + 1] = path_capability end
		readable_paths[#readable_paths + 1] = options.folder_capability
		local home_folder_capability, max_memory_bytes = options.home_folder_capability, options.max_memory_bytes
		local current_peer, stop_process = nil, nil
		--: is(current_peer, Optional(rpc.JsonRpcPeer)); is(stop_process, Optional(Function({}, {})))
		local function finish(error_message)
			--: is(error_message, Optional(String))
			--: returns()
			if is_over then return end
			is_over = true
			local known_peer, known_stop = current_peer, stop_process
			if known_stop then known_stop() end
			if known_peer then known_peer.fail_pending_calls() end
			if error_message then on_unexpected_end(error_message) end
		end
		local function fail_invalid_message() finish(server_name .. " sent something invalid") end
		local decode_messages = language_server_protocol.create_message_decoder(function(message)
			local known_peer = current_peer
			if not known_peer or is_over then return end
			if not pcall(function() known_peer.handle_message(message) end) then fail_invalid_message() end
		end, fail_invalid_message)
		local running_process, error_message = program:run({ program = options.server_command.program, arguments = options.server_command.arguments, path_capabilities = readable_paths }, { process_working_directory = home_folder_capability or options.folder_capability, environment = { "HOME=" .. (home_folder_capability and home_folder_capability.path or "/tmp") }, accepts_input = true, allows_network = false, records_file_changes = nil,
			resource_limits = max_memory_bytes and { max_memory_bytes = max_memory_bytes, max_duration_seconds = nil } or nil }, {
			on_output = function(bytes) if not is_over then decode_messages(bytes) end end, on_stderr = nil, on_exit = function() finish(server_name .. " ended unexpectedly") end })
		if not running_process then
			event_loop.schedule(function() finish(server_name .. " can't be started" .. (error_message and ": " .. error_message or "")) end, event_loop.now_ms())
			return function() finish(nil) end
		end
		local started_process = running_process
		stop_process = function()
			started_process:finish_input()
			started_process:stop()
		end
		local root_uri = folder_uri:gsub("/$", "")
		local peer = rpc.create_peer(function(text)
			started_process:write(language_server_protocol.encode_message(text))
			if started_process:get_buffered_byte_count() > MAX_BUFFERED_BYTES then event_loop.schedule(function() finish(server_name .. " doesn't respond") end, event_loop.now_ms()) end
		end, on_notification, function(method, params)
			--: is(method, String); is(params, Fields)
			if method == "workspace/configuration" then
				local answers = {}
				--: is(answers, List(Json))
				for i in ipairs(get_items(params.items) or {}) do answers[i] = JSON_NULL end
				return json_list(answers)
			elseif method == "client/registerCapability" then
				for _, registration in ipairs(get_items(params.registrations) or {}) do wants_files = wants_files or (get_fields(registration) or NO_FIELDS).method == FILES_CHANGED_METHOD end
				return JSON_NULL
			elseif method == "client/unregisterCapability" or method == "window/workDoneProgress/create" or method == "window/showMessageRequest" then return JSON_NULL
			elseif method == "workspace/applyEdit" then return json_object({ applied = false })
			elseif method == "workspace/workspaceFolders" then return json_list({ json_object({ uri = root_uri, name = "folder" }) }) end
			return nil
		end)
		current_peer = peer
		local is_supported, content_formats, is_initialized = true, json_list({ "markdown", "plaintext" }), false
		peer.call("initialize", { processId = JSON_NULL, clientInfo = json_object({ name = "pdog" }), rootUri = root_uri, workspaceFolders = json_list({ json_object({ uri = root_uri, name = "folder" }) }), capabilities = json_object({
			general = json_object({ positionEncodings = json_list({ "utf-8", "utf-16" }) }), workspace = json_object({ configuration = is_supported, workspaceFolders = is_supported, didChangeWatchedFiles = json_object({ dynamicRegistration = options.watch_files ~= nil }) }),
			textDocument = json_object({ publishDiagnostics = json_object({ versionSupport = is_supported }), diagnostic = json_object({}), hover = json_object({ contentFormat = content_formats }), definition = json_object({}), references = json_object({}), rename = json_object({ prepareSupport = false }),
				completion = json_object({ completionItem = json_object({ snippetSupport = false, documentationFormat = content_formats }) }), codeAction = json_object({ codeActionLiteralSupport = json_object({ codeActionKind = json_object({ valueSet = json_list({ "quickfix" }) }) }) }) }),
		}) }, function(result, rpc_error)
			if is_over then return end
			local initialize_result = get_fields(result)
			if rpc_error or not initialize_result then return finish(server_name .. " can't be started") end
			is_initialized = true
			peer.send_notification("initialized", {})
			on_ready({ peer = peer, stop = function() finish(nil) end }, get_fields(initialize_result.capabilities) or NO_FIELDS)
		end)
		event_loop.schedule(function() if not is_initialized then finish(server_name .. " doesn't respond") end end, event_loop.now_ms() + options.response_timeout_ms)
		return function() finish(nil) end
	end

	local function send_did_open(peer, text, version)
		--: is(peer, rpc.JsonRpcPeer); is(text, ServerText); is(version, Number)
		--: returns()
		peer.send_notification("textDocument/didOpen", { textDocument = json_object({ uri = text.text_uri, languageId = text.language_id, version = version, text = text.content }) })
	end
	local function set_diagnostics(text, version, diagnostics)
		--: is(text, ServerText); is(version, Number); is(diagnostics, List(Json))
		--: returns()
		if text.version_number ~= version then return end
		local had_diagnostics = text.diagnostics ~= nil
		text.diagnostics = diagnostics
		local callbacks = text.on_diagnostics
		text.on_diagnostics = {}
		for _, callback in ipairs(callbacks) do callback(diagnostics) end
		if had_diagnostics then request_refresh() end
	end
	-- Requests the diagnostics from a separate server that has never seen another version of this text.
	local function start_separate_check(session, text)
		--: is(session, ServerSession); is(text, ServerText)
		--: returns()
		if text.stop_separate_check then return end
		local version, stop_server = text.version_number, nil
		--: is(stop_server, Optional(Function({}, {})))
		local function finish()
			--: returns()
			local known_stop = stop_server
			stop_server, text.stop_separate_check = nil, nil
			if known_stop then known_stop() end
		end
		stop_server = start_server(function(method, params)
			--: is(method, String); is(params, Fields)
			if not stop_server or method ~= "textDocument/publishDiagnostics" or percent_decode_uri(get_text(params.uri) or "") ~= percent_decode_uri(text.text_uri) then return end
			finish()
			set_diagnostics(text, version, get_items(params.diagnostics) or {})
		end, finish, function(server)
			for _, other_text in pairs(session.open_text_by_uri) do if other_text ~= text then send_did_open(server.peer, other_text, 1) end end
			send_did_open(server.peer, text, 1)
		end)
		text.stop_separate_check = finish
		event_loop.schedule(function() if text.stop_separate_check == finish then finish() end end, event_loop.now_ms() + options.response_timeout_ms)
	end

	-- file_changes: nil if it isn't known which files have changed.
	local function handle_changed_files(session, file_changes)
		--: is(session, ServerSession); is(file_changes, Optional(List(process_runner.ProcessFileChange)))
		--: returns()
		if current_session ~= session then return end
		if not file_changes then
			-- The protocol has no notification for this, but a server that is started again reads all files.
			current_session = nil
			end_session(session)
			session.stop()
			return request_refresh()
		end
		if wants_files then
			local file_events = {}
			--: is(file_events, List(Json))
			for i, file_change in ipairs(file_changes) do file_events[i] = json_object({ uri = uri_from_relative_path(file_change.path), type = FILE_CHANGE_TYPES[file_change.change_type] or 2 }) end
			session.peer.send_notification(FILES_CHANGED_METHOD, { changes = json_list(file_events) })
		-- clangd doesn't register for changed files, but checks them again when any text is saved (ClangdLSPServer::onDocumentDidSave).
		else for _, text in pairs(session.open_text_by_uri) do session.peer.send_notification("textDocument/didSave", { textDocument = json_object({ uri = text.text_uri }) }) end end
		request_refresh()
	end

	-- Calls callback with the session, which is started if necessary. Returns a function that stops waiting for it.
	local function get_session(callback)
		--: is(callback, SessionCallback)
		--: returns(Function({}, {}))
		if current_session then
			callback(current_session, "")
			return function() end
		end
		local function stop_waiting()
			local callbacks = session_callbacks
			for i, other_callback in ipairs(callbacks or {}) do if callbacks and other_callback == callback then table.remove(callbacks, i) break end end
			if not callbacks or #callbacks > 0 then return end
			session_callbacks = nil
			local known_stop = stop_starting
			if known_stop then known_stop() end
		end
		local callbacks = session_callbacks
		if callbacks then
			callbacks[#callbacks + 1] = callback
			return stop_waiting
		end
		if #unexpected_end_times == MAX_UNEXPECTED_ENDS and event_loop.now_ms() - (unexpected_end_times[1] or 0) < UNEXPECTED_ENDS_PERIOD_MS then
			callback(nil, server_name .. " keeps ending unexpectedly")
			return function() end
		end
		session_callbacks, wants_files = { callback }, false
		local started_session = nil
		--: is(started_session, Optional(ServerSession))
		stop_starting = start_server(function(method, params)
			--: is(method, String); is(params, Fields)
			local session = started_session
			if method ~= "textDocument/publishDiagnostics" or not session then return end
			local version, text = get_number(params.version), session.open_text_by_uri[percent_decode_uri(get_text(params.uri) or "")]
			if not version then session.sends_unversioned_diagnostics = true end
			if not text then return end
			if version then set_diagnostics(text, version, get_items(params.diagnostics) or {})
			-- The server has only seen this version.
			elseif text.version_number == 1 then set_diagnostics(text, 1, get_items(params.diagnostics) or {})
			elseif #text.on_diagnostics > 0 then start_separate_check(session, text) end
		end, handle_unexpected_end, function(server, server_capabilities)
			local session = { peer = server.peer, stop = server.stop, server_capabilities = server_capabilities, uses_utf8_positions = server_capabilities.positionEncoding == "utf-8", open_text_by_uri = {}, last_version_by_uri = {}, text_change_count = 0, sends_unversioned_diagnostics = false, on_server_stopped = {}, stop_watching_files = nil }
			--: is(session, ServerSession)
			started_session, current_session = session, session
			local session_waiters, watch_files = session_callbacks, options.watch_files
			session_callbacks = nil
			if watch_files then session.stop_watching_files = watch_files(function(file_changes) handle_changed_files(session, file_changes) end) end
			for _, waiting_callback in ipairs(session_waiters or {}) do waiting_callback(session, "") end
			stop_unused_session(session)
		end)
		return stop_waiting
	end

	-- Without retry_after_ms: The text has to be opened again.
	local function create_server_ended_error()
		--: returns(results.Unavailable)
		return { discriminator = "not now", error_message = server_name .. " ended", retry_after_ms = nil }
	end
	local function send_request(session, method, params, callback, on_answer)
		--: is(session, ServerSession); is(method, String); is(params, Fields); is(callback, results.ResultCallback(T)); is(on_answer, Function({ Json }, {}))
		--: returns(results.Operation)
		local is_over, request_id = false, nil
		--: is(request_id, Optional(Number))
		if current_session ~= session then return results.deliver_later(event_loop, callback, create_server_ended_error()) end
		request_id = session.peer.call(method, params, function(result, rpc_error)
			if is_over then return end
			is_over = true
			if rpc_error then
				-- ContentModified, ServerCancelled, ServerNotInitialized
				if rpc_error.code == -32801 or rpc_error.code == -32802 or rpc_error.code == -32002 then return callback({ discriminator = "not now", error_message = server_name .. " isn't ready yet", retry_after_ms = 500 }) end
				-- RequestFailed: The request is valid but can't be answered, for example because another file has a syntax error.
				if rpc_error.code == -32803 then return callback(results.failed(server_name .. " can't answer this now")) end
				return callback(results.failed(("%s reported error %d"):format(server_name, rpc_error.code)))
			end
			if result == nil then return callback(create_server_ended_error()) end
			on_answer(result)
		end)
		event_loop.schedule(function()
			local known_request_id = request_id
			if is_over or not known_request_id then return end
			is_over = true
			session.peer.forget_call(known_request_id)
			session.peer.send_notification("$/cancelRequest", { id = known_request_id })
			callback({ discriminator = "not now", error_message = server_name .. " doesn't respond", retry_after_ms = options.response_timeout_ms })
		end, event_loop.now_ms() + options.response_timeout_ms)
		return { cancel = function()
			local known_request_id = request_id
			if is_over or not known_request_id then return end
			is_over = true
			session.peer.forget_call(known_request_id)
			session.peer.send_notification("$/cancelRequest", { id = known_request_id })
			event_loop.schedule(function() callback({ discriminator = "stopped" }) end, event_loop.now_ms())
		end }
	end

	-- Passes the contents of these files to callback, by URI: the open texts, and otherwise the files in the folder.
	local function read_files(session, uris, operations, on_error, callback)
		--: is(session, ServerSession); is(uris, List(String)); is(operations, results.OperationSequence); is(on_error, Function({ results.ErrorResult }, {})); is(callback, Function({ Map(String, String) }, {}))
		--: returns()
		local contents, remaining_uris, seen = {}, {}, {}
		--: is(contents, Map(String, String)); is(remaining_uris, List(String)); is(seen, Set(String))
		for _, uri in ipairs(uris) do
			local open_text = session.open_text_by_uri[percent_decode_uri(uri)]
			if open_text then contents[uri] = open_text.content elseif not seen[uri] and relative_path_from_uri(uri) then remaining_uris[#remaining_uris + 1] = uri end
			seen[uri] = true
		end
		local function read_next_file()
			--: returns()
			local uri = table.remove(remaining_uris)
			if not uri then return callback(contents) end
			local path_parts = {}
			--: is(path_parts, List(String))
			for path_part in (relative_path_from_uri(uri) or ""):gmatch("[^/]+") do path_parts[#path_parts + 1] = path_part end
			local function open_entry(parent_folder, index)
				--: is(parent_folder, folders.Folder); is(index, Number)
				--: returns()
				operations.set_current_operation(folders.get_entry_by_name(parent_folder, path_parts[index] or "", function(entry_result)
					if entry_result.discriminator ~= "done" then return on_error(entry_result) end
					local entry = entry_result.value
					if entry.discriminator == "folder" then return open_entry(entry, index + 1) end
					if entry.discriminator ~= "file" then return on_error(results.failed((path_parts[index] or "") .. " isn't a file")) end
					operations.set_current_operation(entry.file.read(function(content_result)
						if content_result.discriminator ~= "done" then return on_error(content_result) end
						contents[uri] = content_result.value
						read_next_file()
					end))
				end))
			end
			open_entry(options.folder, 1)
		end
		read_next_file()
	end

	-- Converts the ranges to byte offsets. change_count: That of the session at the time of the request. Fails if a text has changed since
	-- then, because the ranges are only valid for the texts at that time.
	local function file_edits_from_server_edits(session, server_edits, change_count, operations, on_error, callback)
		--: is(session, ServerSession); is(server_edits, List(ServerTextEdit)); is(change_count, Number); is(operations, results.OperationSequence); is(on_error, Function({ results.ErrorResult }, {})); is(callback, Function({ List(language_assistants.FileEdit), Map(String, String) }, {}))
		--: returns()
		local uris, has_changed = {}, session.text_change_count ~= change_count
		--: is(uris, List(String))
		for i, server_edit in ipairs(server_edits) do
			uris[i] = server_edit.text_uri
			local open_text = session.open_text_by_uri[percent_decode_uri(server_edit.text_uri)]
			has_changed = has_changed or server_edit.version_number ~= nil and open_text ~= nil and server_edit.version_number ~= open_text.version_number
		end
		local function fail_changed() on_error({ discriminator = "not now", error_message = "a text was changed while the server answered", retry_after_ms = 0 }) end
		if has_changed then return fail_changed() end
		read_files(session, uris, operations, on_error, function(contents)
			if session.text_change_count ~= change_count then return fail_changed() end
			local file_edits = {}
			--: is(file_edits, List(language_assistants.FileEdit))
			for _, server_edit in ipairs(server_edits) do
				local content, relative_path, range = contents[server_edit.text_uri], relative_path_from_uri(server_edit.text_uri), get_fields(server_edit.range) or NO_FIELDS
				if content and relative_path then
					local start_byte = byte_offset_from_json_position(content, range.start, session.uses_utf8_positions)
					file_edits[#file_edits + 1] = { relative_path = relative_path, start_byte = start_byte, end_byte = math.max(start_byte, byte_offset_from_json_position(content, range["end"], session.uses_utf8_positions)), new_text = server_edit.new_text }
				end
			end
			local content_by_relative_path = {}
			--: is(content_by_relative_path, Map(String, String))
			for uri, content in pairs(contents) do content_by_relative_path[relative_path_from_uri(uri) or ""] = content end
			callback(file_edits, content_by_relative_path)
		end)
	end

	-- Returns the edits of a WorkspaceEdit, or nil if it also creates, renames or deletes files.
	local function list_server_edits(value)
		--: is(value, Optional(Json))
		--: returns(Optional(List(ServerTextEdit)))
		local workspace_edit, server_edits = get_fields(value) or NO_FIELDS, {}
		--: is(server_edits, List(ServerTextEdit))
		local function add_edits(uri, version_number, edits)
			--: is(uri, String); is(version_number, Optional(Number)); is(edits, Optional(Json))
			--: returns()
			for _, text_edit in ipairs(get_items(edits) or {}) do
				local edit_fields = get_fields(text_edit) or NO_FIELDS
				server_edits[#server_edits + 1] = { text_uri = uri, version_number = version_number, range = edit_fields.range or JSON_NULL, new_text = get_text(edit_fields.newText) or "" }
			end
		end
		local changes_by_uri, document_changes = get_fields(workspace_edit.changes) or NO_FIELDS, get_items(workspace_edit.documentChanges)
		if document_changes then
			for _, document_change in ipairs(document_changes) do
				local change_fields = get_fields(document_change) or NO_FIELDS
				if change_fields.kind ~= nil then return nil end
				local document = get_fields(change_fields.textDocument) or NO_FIELDS
				add_edits(get_text(document.uri) or "", get_number(document.version), change_fields.edits)
			end
		else for _, uri in ipairs(schema.list_sorted_names(changes_by_uri)) do add_edits(uri, nil, changes_by_uri[uri]) end end
		return server_edits
	end

	-- Returns the text of a MarkupContent, a MarkedString or a list of MarkedStrings.
	local function get_markup_text(value)
		--: is(value, Optional(Json))
		--: returns(String)
		local text, fields, items = get_text(value), get_fields(value), get_items(value)
		if text then return text end
		if fields then
			local language = get_text(fields.language)
			return (language and "```" .. language .. "\n" or "") .. (get_text(fields.value) or "") .. (language and "\n```" or "")
		end
		local parts = {}
		--: is(parts, List(String))
		for i, item in ipairs(items or {}) do
			local item_fields = get_fields(item)
			parts[i] = get_text(item) or item_fields and get_text(item_fields.value) or ""
		end
		return table.concat(parts, "\n\n")
	end

	local function replace_server_text(session, text, new_content)
		--: is(session, ServerSession); is(text, ServerText); is(new_content, String)
		--: returns()
		text.content, text.version_number, text.diagnostics = new_content, text.version_number + 1, nil
		local callbacks, stop_separate_check = text.on_diagnostics, text.stop_separate_check
		text.on_diagnostics, session.last_version_by_uri[percent_decode_uri(text.text_uri)], session.text_change_count = {}, text.version_number, session.text_change_count + 1
		if stop_separate_check then stop_separate_check() end
		session.peer.send_notification("textDocument/didChange", { textDocument = json_object({ uri = text.text_uri, version = text.version_number }), contentChanges = json_list({ json_object({ text = new_content }) }) })
		for _, callback in ipairs(callbacks) do callback({}) end
	end
	local function close_opening(session, text, text_opening)
		--: is(session, ServerSession); is(text, ServerText); is(text_opening, TextOpening)
		--: returns()
		local uri_key = percent_decode_uri(text.text_uri)
		if not text_opening.current_version or current_session ~= session or session.open_text_by_uri[uri_key] ~= text then return end
		text_opening.current_version, text.open_count = nil, text.open_count - 1
		if text.open_count > 0 then return end
		local callbacks, stop_separate_check = text.on_diagnostics, text.stop_separate_check
		session.open_text_by_uri[uri_key], text.on_diagnostics, session.text_change_count = nil, {}, session.text_change_count + 1
		if stop_separate_check then stop_separate_check() end
		for _, callback in ipairs(callbacks) do callback({}) end
		session.peer.send_notification("textDocument/didClose", { textDocument = json_object({ uri = text.text_uri }) })
		stop_unused_session(session)
	end

	local function create_open_text(session, relative_path, text, text_opening)
		--: is(session, ServerSession); is(relative_path, String); is(text, ServerText); is(text_opening, TextOpening)
		--: returns(language_assistants.OpenText)
		local uri, content, version_number = text.text_uri, text.content, text.version_number
		text_opening.current_version = version_number
		local document = json_object({ uri = uri })
		local function is_current()
			--: returns(Boolean)
			return current_session == session and session.open_text_by_uri[percent_decode_uri(uri)] == text and text.version_number == version_number
		end
		local function create_outdated_error()
			--: returns(results.ErrorResult)
			if current_session ~= session then return create_server_ended_error() end
			return results.failed("this text was changed or closed since")
		end
		-- Like send_request, but fails if the text has changed before the answer. on_answer(answer, change_count): change_count is that of the
		-- session at the time of the request.
		local function send_current_request(method, params, callback, on_answer)
			--: is(method, String); is(params, Fields); is(callback, results.ResultCallback(T)); is(on_answer, Function({ Json, Number }, {}))
			--: returns(results.Operation)
			if not is_current() then return results.deliver_later(event_loop, callback, create_outdated_error()) end
			local change_count = session.text_change_count
			return send_request(session, method, params, callback, function(answer)
				if not is_current() then return callback(create_outdated_error()) end
				on_answer(answer, change_count)
			end)
		end
		local function get_document_position(byte_offset)
			--: is(byte_offset, Number)
			--: returns(Json, Json)
			return json_object({ uri = uri }), json_position_from_byte_offset(content, byte_offset, session.uses_utf8_positions)
		end
		local function has_capability(capability_name)
			--: is(capability_name, String)
			--: returns(Boolean)
			return session.server_capabilities[capability_name] ~= nil and session.server_capabilities[capability_name] ~= false and not (type(session.server_capabilities[capability_name]) == "table" and get_fields(session.server_capabilities[capability_name]) == nil)
		end

		local function create_range_request(method, extra_params)
			--: is(method, String); is(extra_params, Fields)
			--: returns(Function({ Number, results.ResultCallback(List(language_assistants.FileTextRange)) }, { results.Operation }))
			return function(byte_offset, callback)
				--: is(byte_offset, Number); is(callback, results.ResultCallback(List(language_assistants.FileTextRange)))
				local operations = results.create_operation_sequence()
				local params = { textDocument = document, position = json_position_from_byte_offset(content, byte_offset, session.uses_utf8_positions) }
				--: is(params, Fields)
				for key, value in pairs(extra_params) do params[key] = value end
				operations.set_current_operation(send_current_request(method, params, callback, function(result, change_count)
					local server_edits, locations, is_outside = {}, get_items(result) or { result }, false
					--: is(server_edits, List(ServerTextEdit))
					for _, location in ipairs(locations) do
						local location_fields = get_fields(location) or NO_FIELDS
						-- A Location or a LocationLink.
						local target_uri = get_text(location_fields.uri) or get_text(location_fields.targetUri)
						if target_uri and relative_path_from_uri(target_uri) then server_edits[#server_edits + 1] = { text_uri = target_uri, version_number = nil, range = location_fields.range or location_fields.targetSelectionRange or JSON_NULL, new_text = "" }
						elseif target_uri then is_outside = true end
					end
					if is_outside and #server_edits == 0 then return callback(results.failed("Only found outside this folder")) end
					file_edits_from_server_edits(session, server_edits, change_count, operations, callback, function(file_edits, content_by_relative_path)
						local file_ranges, seen = {}, {}
						--: is(file_ranges, List(language_assistants.FileTextRange)); is(seen, Set(String))
						for _, file_edit in ipairs(file_edits) do
							local key = file_edit.relative_path .. "\0" .. file_edit.start_byte
							if not seen[key] then
								seen[key] = true
								local file_content = content_by_relative_path[file_edit.relative_path]
								file_ranges[#file_ranges + 1] = { relative_path = file_edit.relative_path, start_byte = file_edit.start_byte, end_byte = file_edit.end_byte, source_excerpt = file_content and create_source_excerpt(file_content, file_edit.start_byte, file_edit.end_byte) }
							end
						end
						table.sort(file_ranges, function(first, second) if first.relative_path ~= second.relative_path then return first.relative_path < second.relative_path end return first.start_byte < second.start_byte end)
						callback(results.success(file_ranges))
					end)
				end))
				return operations.operation
			end
		end

		local function problem_from_diagnostic(diagnostic)
			--: is(diagnostic, Json)
			--: returns(language_assistants.TextProblem)
			local diagnostic_fields = get_fields(diagnostic) or NO_FIELDS
			local range = get_fields(diagnostic_fields.range) or NO_FIELDS
			local severity = get_number(diagnostic_fields.severity) or 1
			local problem = { start_byte = byte_offset_from_json_position(content, range.start, session.uses_utf8_positions), end_byte = byte_offset_from_json_position(content, range["end"], session.uses_utf8_positions), diagnostic_severity = severity == 1 and "mistake" or severity == 2 and "doubt" or "hint", message = get_text(diagnostic_fields.message) or "", list_fixes = function(callback)
				--: is(callback, results.ResultCallback(List(language_assistants.ProblemFix)))
				if not is_current() then return results.deliver_later(event_loop, callback, create_outdated_error()) end
				local no_fixes = {}
				--: is(no_fixes, List(language_assistants.ProblemFix))
				if not has_capability("codeActionProvider") then return results.deliver_later(event_loop, callback, results.success(no_fixes)) end
				local operations = results.create_operation_sequence()
				operations.set_current_operation(send_current_request("textDocument/codeAction", { textDocument = document, range = diagnostic_fields.range or JSON_NULL, context = json_object({ diagnostics = json_list({ diagnostic }), only = json_list({ "quickfix" }) }) }, callback, function(result, change_count)
					local fixes, actions = {}, get_items(result) or {}
					--: is(fixes, List(language_assistants.ProblemFix))
					local function add_fixes_from(index)
						--: is(index, Number)
						--: returns()
						local json_action = actions[index]
						if json_action == nil then return callback(results.success(fixes)) end
						local action_fields = get_fields(json_action) or NO_FIELDS
						local server_edits = action_fields.edit ~= nil and list_server_edits(action_fields.edit)
						-- Ignore actions that only run a command of the server, such as adding a word to its dictionary.
						if not server_edits or #server_edits == 0 then return add_fixes_from(index + 1) end
						file_edits_from_server_edits(session, server_edits, change_count, operations, callback, function(file_edits)
							fixes[#fixes + 1] = { title = get_text(action_fields.title) or "", file_edits = file_edits }
							add_fixes_from(index + 1)
						end)
					end
					add_fixes_from(1)
				end))
				return operations.operation
			end }
			--: is(problem, language_assistants.TextProblem)
			return problem
		end

		local function list_problems(callback)
			--: is(callback, results.ResultCallback(List(language_assistants.TextProblem)))
			--: returns(results.Operation)
			if not is_current() then return results.deliver_later(event_loop, callback, create_outdated_error()) end
			local function report_problems(diagnostics)
				--: is(diagnostics, List(Json))
				--: returns()
				local problems = {}
				--: is(problems, List(language_assistants.TextProblem))
				for i, diagnostic in ipairs(diagnostics) do problems[i] = problem_from_diagnostic(diagnostic) end
				table.sort(problems, function(first, second) if first.start_byte ~= second.start_byte then return first.start_byte < second.start_byte end return first.end_byte < second.end_byte end)
				callback(results.success(problems))
			end
			if has_capability("diagnosticProvider") then return send_current_request("textDocument/diagnostic", { textDocument = document }, callback, function(result) report_problems(get_items((get_fields(result) or NO_FIELDS).items) or {}) end) end
			local is_over = false
			local function finish(result)
				--: is(result, results.ErrorResult)
				--: returns()
				if is_over then return end
				is_over = true
				callback(result)
			end
			local known_diagnostics = text.diagnostics
			local function fail_server_ended() finish(create_server_ended_error()) end
			local function handle_diagnostics(diagnostics)
				--: is(diagnostics, List(Json))
				--: returns()
				if is_over then return end
				session.on_server_stopped[fail_server_ended] = nil
				if not is_current() then return finish(create_outdated_error()) end
				is_over = true
				report_problems(diagnostics)
			end
			if known_diagnostics then event_loop.schedule(function() handle_diagnostics(known_diagnostics) end, event_loop.now_ms())
			else
				session.on_server_stopped[fail_server_ended] = true
				text.on_diagnostics[#text.on_diagnostics + 1] = handle_diagnostics
				if session.sends_unversioned_diagnostics and version_number ~= 1 then start_separate_check(session, text) end
				-- The server sends the diagnostics when it has them. It doesn't report that it won't send any.
				event_loop.schedule(function()
					session.on_server_stopped[fail_server_ended] = nil
					finish({ discriminator = "not now", error_message = server_name .. " is still checking", retry_after_ms = 500 })
				end, event_loop.now_ms() + options.response_timeout_ms)
			end
			return { cancel = function() event_loop.schedule(function() finish({ discriminator = "stopped" }) end, event_loop.now_ms()) end }
		end

		local open_text = { relative_path = relative_path, content = content, list_problems = list_problems, replace_content = function(new_content, callback)
			--: is(new_content, String); is(callback, results.ResultCallback(language_assistants.OpenText))
			if not is_current() then
				-- Another TextOpening has changed the text, so this one has to be opened again.
				if text_opening.current_version == version_number then close_opening(session, text, text_opening) end
				return results.deliver_later(event_loop, callback, create_outdated_error())
			end
			replace_server_text(session, text, new_content)
			return results.deliver_later(event_loop, callback, results.success(create_open_text(session, relative_path, text, text_opening)))
		end, close = function(callback)
			if text_opening.current_version == version_number then close_opening(session, text, text_opening) end
			return results.deliver_later(event_loop, callback, results.success_without_value)
		end, complete = has_capability("completionProvider") and function(byte_offset, callback)
			--: is(byte_offset, Number); is(callback, results.ResultCallback(List(language_assistants.Completion)))
			local document_id, position = get_document_position(byte_offset)
			return send_current_request("textDocument/completion", { textDocument = document_id, position = position }, callback, function(answer)
				local completions, json_items = {}, {}
				--: is(completions, List(language_assistants.Completion)); is(json_items, List(Json))
				for i, json_item in ipairs(get_items(answer) or get_items((get_fields(answer) or NO_FIELDS).items) or {}) do json_items[i] = json_item end
				local start_byte = byte_offset
				-- If the server doesn't return a range, the completion replaces the part of the word before the caret.
				while start_byte > 0 and content:find("^[%w_\128-\255]", start_byte) do start_byte = start_byte - 1 end
				table.sort(json_items, function(first_item, second_item)
					local first_fields, second_fields = get_fields(first_item) or NO_FIELDS, get_fields(second_item) or NO_FIELDS
					return (get_text(first_fields.sortText) or get_text(first_fields.label) or "") < (get_text(second_fields.sortText) or get_text(second_fields.label) or "")
				end)
				for _, json_item in ipairs(json_items) do
					local item_fields = get_fields(json_item) or NO_FIELDS
					local text_edit, label = get_fields(item_fields.textEdit), get_text(item_fields.label) or ""
					local file_edit = { relative_path = relative_path, start_byte = start_byte, end_byte = byte_offset, new_text = get_text(item_fields.insertText) or label }
					--: is(file_edit, language_assistants.FileEdit)
					if text_edit then
						local range = get_fields(text_edit.range) or get_fields(text_edit.replace) or NO_FIELDS
						file_edit = { relative_path = relative_path, start_byte = byte_offset_from_json_position(content, range.start, session.uses_utf8_positions), end_byte = byte_offset_from_json_position(content, range["end"], session.uses_utf8_positions), new_text = get_text(text_edit.newText) or label }
					end
					local explanation = item_fields.documentation ~= nil and get_markup_text(item_fields.documentation) or get_text(item_fields.detail)
					completions[#completions + 1] = { label = label, explanation = explanation ~= "" and explanation or nil, file_edits = { file_edit } }
				end
				callback(results.success(completions))
			end)
		end or nil, find_definitions = has_capability("definitionProvider") and create_range_request("textDocument/definition", {}) or nil, find_references = has_capability("referencesProvider") and create_range_request("textDocument/references", { context = json_object({ includeDeclaration = true }) }) or nil,
		explain = has_capability("hoverProvider") and function(byte_offset, callback)
			--: is(byte_offset, Number); is(callback, results.ResultCallback(String))
			local document_id, position = get_document_position(byte_offset)
			return send_current_request("textDocument/hover", { textDocument = document_id, position = position }, callback, function(answer) callback(results.success(get_markup_text((get_fields(answer) or NO_FIELDS).contents))) end)
		end or nil, rename = has_capability("renameProvider") and function(rename_request, callback)
			--: is(rename_request, language_assistants.RenameRequest); is(callback, results.ResultCallback(List(language_assistants.FileEdit)))
			local operations = results.create_operation_sequence()
			local document_id, position = get_document_position(rename_request.byte_offset)
			operations.set_current_operation(send_current_request("textDocument/rename", { textDocument = document_id, position = position, newName = rename_request.new_name }, callback, function(answer, change_count)
				local server_edits = list_server_edits(answer)
				if not server_edits then return callback(results.failed("files would have to be renamed for this, too")) end
				if #server_edits == 0 then return callback(results.failed("there is nothing to rename here")) end
				file_edits_from_server_edits(session, server_edits, change_count, operations, callback, function(file_edits)
					if #file_edits < #server_edits then return callback(results.failed("something would have to change outside of the folder")) end
					callback(results.success(file_edits))
				end)
			end))
			return operations.operation
		end or nil }
		--: is(open_text, language_assistants.OpenText)
		return open_text
	end

	return { open = function(text_to_open, callback)
		--: is(text_to_open, language_assistants.TextToOpen); is(callback, results.ResultCallback(language_assistants.OpenText))
		if is_closed then return results.deliver_later(event_loop, callback, results.failed("it's closed")) end
		if not options.program.is_sandboxed then return results.deliver_later(event_loop, callback, results.failed("a language server has to be shut in")) end
		local is_over, stop_waiting = false, nil
		--: is(stop_waiting, Optional(Function({}, {})))
		local function finish(result)
			--: is(result, results.Result(language_assistants.OpenText))
			--: returns()
			if is_over then return end
			is_over = true
			callback(result)
		end
		event_loop.schedule(function()
			if is_over then return end
			stop_waiting = get_session(function(session, error_message)
				if is_over then return end
				if not session then return finish({ discriminator = "not now", error_message = error_message, retry_after_ms = nil }) end
				local uri = uri_from_relative_path(text_to_open.relative_path)
				local uri_key, text_opening = percent_decode_uri(uri), { current_version = nil }
				--: is(text_opening, TextOpening)
				local known_text = session.open_text_by_uri[uri_key]
				if known_text then
					known_text.open_count = known_text.open_count + 1
					if known_text.content ~= text_to_open.content then replace_server_text(session, known_text, text_to_open.content) end
					return finish(results.success(create_open_text(session, text_to_open.relative_path, known_text, text_opening)))
				end
				local version_number = (session.last_version_by_uri[uri_key] or 0) + 1
				local text = { text_uri = uri, language_id = options.language_id_by_extension[text_to_open.relative_path:match("%.([^./]+)$") or ""] or "plaintext", version_number = version_number, content = text_to_open.content, diagnostics = nil, on_diagnostics = {}, stop_separate_check = nil, open_count = 1 }
				--: is(text, ServerText)
				session.open_text_by_uri[uri_key], session.last_version_by_uri[uri_key], session.text_change_count = text, version_number, session.text_change_count + 1
				send_did_open(session.peer, text, version_number)
				finish(results.success(create_open_text(session, text_to_open.relative_path, text, text_opening)))
			end)
		end, event_loop.now_ms())
		return { cancel = function()
			event_loop.schedule(function()
				if is_over then return end
				finish({ discriminator = "stopped" })
				if stop_waiting then stop_waiting() end
			end, event_loop.now_ms())
		end }
	end, close = function(callback)
		is_closed = true
		-- Doesn't send "shutdown", because net.rpc sends empty parameters with it, which some servers reject. Closing its input also ends
		-- the server.
		local session, stop_known_start = current_session, stop_starting
		if stop_known_start then stop_known_start() end
		fail_session("it's closed")
		if session then session.stop() end
		return results.deliver_later(event_loop, callback, results.success_without_value)
	end }
end

return M
