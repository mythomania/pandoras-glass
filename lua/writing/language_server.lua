-- A server of the Language Server Protocol (3.17) for editors that gets its answers from a language assistant. writing.language_client is
-- the other side.
--
-- The content of an open file is what the editor has sent. After each change of a text or of files in the folder, the problems of all open
-- texts are requested again, those of the changed text first, and sent with the version that they are for.
--
-- A request is answered with ContentModified if its text changes before the answer. There are no answers for files outside of the folder.
local language_assistants = require("writing.language_assistant")
local json = require("web.json")
local language_server_protocol = require("writing.language_server_protocol")
local results = require("results")
local rpc = require("net.json_rpc_peer")
local schema = require("net.json_schema")
local utf8 = require("unicode.utf8")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
-- on_files_changed(relative_paths): The editor has reported that files or folders were changed, added or deleted.
-- read_unopened_text(relative_path, callback): Returns the content of a file that isn't open, as the assistant sees it. It's needed to
-- convert byte offsets to lines.
-- send_bytes(bytes): Sends data to the editor.
-- on_editor_disconnected(is_expected, error_message): Called once. is_expected: The editor has sent "shutdown" before.
--: LanguageServerListener = { on_files_changed = Function({ List(String) }, {}), read_unopened_text = Function({ String, results.ResultCallback(results.Content(String)) }, { results.Operation }), send_bytes = Function({ String }, {}), on_editor_disconnected = Function({ Boolean, Optional(String) }, {}) }
-- line_starts: As language_server_protocol.list_line_starts returns them. is_unreadable: The file couldn't be read.
--: IndexedText = { full_text = String, line_starts = List(Number), is_unreadable = Optional(Boolean) }
-- A file that is open in the editor or was until now. editor_text: The content in the editor, or nil after it was closed. editor_version:
-- As the editor has sent it. assistant_text: What the assistant has. is_changing: A change is being sent to the assistant. is_rejected: The
-- assistant can't open the file. on_assistant_text_current: Called when the assistant has the content of the editor or can't get it.
--: EditorText = { relative_path = String, editor_uri = String, editor_version = Optional(Number), editor_text = Optional(IndexedText), assistant_text = Optional(language_assistants.OpenText), is_changing = Boolean, is_rejected = Boolean, on_assistant_text_current = List(Function({}, {})), problem_request = Optional(results.Operation) }

-- Error codes of the protocol: InvalidRequest, ServerNotInitialized, RequestFailed, ContentModified, RequestCancelled.
local INVALID_REQUEST, SERVER_NOT_INITIALIZED, REQUEST_FAILED, CONTENT_MODIFIED, REQUEST_CANCELLED = -32600, -32002, -32803, -32801, -32800
-- The delay before a retry if the assistant doesn't say when to try again.
local RETRY_DELAY_MS = 1000

local get_fields, get_items, get_text, get_number = schema.fields_from_json, schema.items_from_json, schema.text_from_json, schema.number_from_json
local NO_FIELDS = {} --: is(NO_FIELDS, Fields)
local JSON_NULL = { discriminator = "null" } --: is(JSON_NULL, Json)
local SEVERITY_NUMBERS = { mistake = 1, doubt = 2, hint = 4 }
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

-- Replaces invalid UTF-8, which JSON can't contain.
local function replace_invalid_utf8(text)
	--: is(text, String)
	--: returns(String)
	if json.is_utf8(text) then return text end
	local parts = {} --: is(parts, List(String))
	for i, code in ipairs((utf8.decode_lossy(text))) do parts[i] = utf8.encode_code_point(code) end
	return table.concat(parts)
end
local function index_lines(content)
	--: is(content, String)
	--: returns(IndexedText)
	return { full_text = content, line_starts = language_server_protocol.list_line_starts(content), is_unreadable = nil }
end

-- folder_path: The folder of the assistant. The editor can set another one when it initializes the server.
-- Returns a function that takes the bytes from the editor.
function M.create_language_server(event_loop, language_assistant, folder_path, listener)
	--: is(event_loop, results.EventLoop); is(language_assistant, language_assistants.LanguageAssistant); is(folder_path, String); is(listener, LanguageServerListener)
	--: returns(Function({ String }, {}))
	local root_uri = "file://" .. language_server_protocol.percent_encode_path((folder_path:gsub("/$", ""))) .. "/"
	-- server_state: "new" before "initialize", "done" after "shutdown", "over" after "exit".
	local server_state, is_utf8, has_markdown, can_watch = "new", false, true, false
	--: is(server_state, OneOf("new", "ready", "done", "over"))
	local editor_texts = {} --: is(editor_texts, Map(String, EditorText))
	local running_requests = {} --: is(running_requests, Map(Json, results.Operation))
	local last_changed_path = nil --: is(last_changed_path, Optional(String))
	local current_peer = nil --: is(current_peer, Optional(rpc.JsonRpcPeer))
	local function send_notification(method, params)
		--: is(method, String); is(params, Fields)
		--: returns()
		local known_peer = current_peer
		if known_peer and server_state ~= "over" then known_peer.send_notification(method, params) end
	end

	local function relative_path_from_uri(uri)
		--: is(uri, String)
		--: returns(Optional(String))
		local decoded_uri, decoded_root_uri = language_server_protocol.percent_decode_uri(uri), language_server_protocol.percent_decode_uri(root_uri)
		return decoded_uri:sub(1, #decoded_root_uri) == decoded_root_uri and #decoded_uri > #decoded_root_uri and decoded_uri:sub(#decoded_root_uri + 1) or nil
	end
	local function uri_from_relative_path(relative_path)
		--: is(relative_path, String)
		--: returns(String)
		local editor_text = editor_texts[relative_path]
		return editor_text and editor_text.editor_text and editor_text.editor_uri or root_uri .. language_server_protocol.percent_encode_path(relative_path)
	end
	local function json_range_from_byte_range(indexed_text, start_byte, end_byte)
		--: is(indexed_text, IndexedText); is(start_byte, Number); is(end_byte, Number)
		--: returns(Json)
		local function json_position_from_byte_offset(byte_offset)
			--: is(byte_offset, Number)
			--: returns(Json)
			local line, character = language_server_protocol.position_from_byte_offset(indexed_text.full_text, indexed_text.line_starts, byte_offset, is_utf8)
			return json_object({ line = line, character = character })
		end
		return json_object({ start = json_position_from_byte_offset(start_byte), ["end"] = json_position_from_byte_offset(end_byte) })
	end
	local function byte_offset_from_json_position(indexed_text, position)
		--: is(indexed_text, IndexedText); is(position, Optional(Json))
		--: returns(Number)
		local position_fields = get_fields(position) or NO_FIELDS
		return language_server_protocol.byte_offset_from_position(indexed_text.full_text, indexed_text.line_starts, get_number(position_fields.line) or 0, get_number(position_fields.character) or 0, is_utf8)
	end

	-- Converts the ranges to Locations, in the same order. Leaves out files that can't be read.
	local function create_locations(file_ranges, operations, callback)
		--: is(file_ranges, List(language_assistants.FileTextRange)); is(operations, results.OperationSequence); is(callback, Function({ List(Json) }, {}))
		--: returns()
		local unopened_texts, locations = {}, {}
		--: is(unopened_texts, Map(String, IndexedText)); is(locations, List(Json))
		local function add_locations_from(index)
			--: is(index, Number)
			--: returns()
			local file_range = file_ranges[index]
			if file_range == nil then return callback(locations) end
			local editor_text = editor_texts[file_range.relative_path]
			local indexed_text = editor_text and editor_text.editor_text or unopened_texts[file_range.relative_path]
			if indexed_text == nil then
				return operations.set_current_operation(listener.read_unopened_text(file_range.relative_path, function(result)
					unopened_texts[file_range.relative_path] = result.discriminator == "done" and index_lines(result.value) or { full_text = "", line_starts = {}, is_unreadable = true }
					if operations.is_canceled() then return callback(locations) end
					add_locations_from(index)
				end))
			end
			if indexed_text.is_unreadable ~= true then locations[#locations + 1] = json_object({ uri = uri_from_relative_path(file_range.relative_path), range = json_range_from_byte_range(indexed_text, file_range.start_byte, file_range.end_byte) }) end
			add_locations_from(index + 1)
		end
		add_locations_from(1)
	end

	-- Problems --------------------------------------------------------------------------------
	local request_problems
	local function send_diagnostics(editor_text, problems, locations)
		--: is(editor_text, EditorText); is(problems, List(language_assistants.TextProblem)); is(locations, List(Json))
		--: returns()
		local indexed_text = editor_text.editor_text
		if not indexed_text then return end
		local diagnostics, location_index = {}, 0
		--: is(diagnostics, List(Json))
		for i, problem in ipairs(problems) do
			local related_information = {} --: is(related_information, List(Json))
			for _, related_location in ipairs(problem.related_locations or {}) do
				location_index = location_index + 1
				related_information[#related_information + 1] = json_object({ location = locations[location_index] or JSON_NULL, message = replace_invalid_utf8(related_location.relation_description) })
			end
			local fields = { range = json_range_from_byte_range(indexed_text, problem.start_byte, problem.end_byte), severity = SEVERITY_NUMBERS[problem.diagnostic_severity], message = replace_invalid_utf8(problem.message) } --: is(fields, Fields)
			if #related_information > 0 then fields.relatedInformation = json_list(related_information) end
			diagnostics[i] = json_object(fields)
		end
		send_notification("textDocument/publishDiagnostics", { uri = editor_text.editor_uri, version = editor_text.editor_version, diagnostics = json_list(diagnostics) })
	end
	function request_problems(editor_text)
		--: is(editor_text, EditorText)
		--: returns()
		local previous_request, open_text, indexed_text = editor_text.problem_request, editor_text.assistant_text, editor_text.editor_text
		editor_text.problem_request = nil
		if previous_request then previous_request.cancel() end
		if not open_text or not indexed_text or open_text.content ~= indexed_text.full_text or editor_text.is_changing then return end
		local operations = results.create_operation_sequence()
		editor_text.problem_request = operations.operation
		local function is_current() return editor_text.problem_request == operations.operation and editor_text.editor_text == indexed_text end
		operations.set_current_operation(open_text.list_problems(function(result)
			if not is_current() then return end
			if result.discriminator == "not now" then
				event_loop.schedule(function() if is_current() then request_problems(editor_text) end end, event_loop.now_ms() + (result.retry_after_ms or RETRY_DELAY_MS))
				return
			end
			if result.discriminator ~= "done" then return end
			local file_ranges = {} --: is(file_ranges, List(language_assistants.FileTextRange))
			for _, problem in ipairs(result.value) do for _, related_location in ipairs(problem.related_locations or {}) do file_ranges[#file_ranges + 1] = related_location.related_location end end
			local problems = result.value
			create_locations(file_ranges, operations, function(locations) if is_current() and #locations == #file_ranges then send_diagnostics(editor_text, problems, locations) end end)
		end))
	end
	local function request_all_problems()
		local relative_paths = {} --: is(relative_paths, List(String))
		for relative_path in pairs(editor_texts) do relative_paths[#relative_paths + 1] = relative_path end
		table.sort(relative_paths, function(first, second)
			if (first == last_changed_path) ~= (second == last_changed_path) then return first == last_changed_path end
			return first < second
		end)
		for _, relative_path in ipairs(relative_paths) do
			local editor_text = editor_texts[relative_path]
			if editor_text then request_problems(editor_text) end
		end
	end

	-- Sends the assistant the content of the editor, one change at a time, since each needs the previous OpenText. Skips versions that are
	-- already outdated. has_changed: The assistant has another text than before, so the problems of the other texts can be different, too.
	local function update_assistant(editor_text, has_changed)
		--: is(editor_text, EditorText); is(has_changed, Boolean)
		--: returns()
		if editor_text.is_changing then return end
		local open_text, indexed_text = editor_text.assistant_text, editor_text.editor_text
		local handle_opened = function(result)
			editor_text.is_changing = false
			if result.discriminator == "done" then
				editor_text.assistant_text = result.value
				return update_assistant(editor_text, true)
			end
			-- The assistant has closed the text or couldn't open it.
			editor_text.assistant_text = nil
			if result.discriminator == "failed" and not open_text then
				editor_text.is_rejected = true
				return update_assistant(editor_text, false)
			end
			event_loop.schedule(function() update_assistant(editor_text, true) end, event_loop.now_ms() + (result.discriminator == "not now" and result.retry_after_ms or RETRY_DELAY_MS))
		end --: is(handle_opened, results.ResultCallback(language_assistants.OpenText))
		if indexed_text and not editor_text.is_rejected and (not open_text or open_text.content ~= indexed_text.full_text) then
			editor_text.is_changing = true
			if open_text then open_text.replace_content(indexed_text.full_text, handle_opened) else language_assistant.open({ relative_path = editor_text.relative_path, content = indexed_text.full_text }, handle_opened) end
			return
		elseif not indexed_text and open_text then
			editor_text.is_changing, editor_text.assistant_text = true, nil
			open_text.close(function()
				editor_text.is_changing = false
				update_assistant(editor_text, true)
			end)
			return
		end
		if not indexed_text then editor_texts[editor_text.relative_path] = nil end
		local callbacks = editor_text.on_assistant_text_current
		editor_text.on_assistant_text_current = {}
		for _, callback in ipairs(callbacks) do callback() end
		if has_changed then request_all_problems() end
	end

	local function handle_did_open(params)
		--: is(params, Fields)
		--: returns()
		local document = get_fields(params.textDocument) or NO_FIELDS
		local uri = get_text(document.uri) or ""
		local relative_path = relative_path_from_uri(uri)
		if not relative_path then return end
		local editor_text = editor_texts[relative_path] or { relative_path = relative_path, editor_uri = uri, editor_version = nil, editor_text = nil, assistant_text = nil, is_changing = false, is_rejected = false, on_assistant_text_current = {}, problem_request = nil }
		--: is(editor_text, EditorText)
		editor_text.editor_uri, editor_text.editor_version, editor_text.editor_text, editor_text.is_rejected = uri, get_number(document.version), index_lines(get_text(document.text) or ""), false
		editor_texts[relative_path], last_changed_path = editor_text, relative_path
		update_assistant(editor_text, true)
	end
	local function find_editor_text(params)
		--: is(params, Fields)
		--: returns(Optional(EditorText))
		local editor_text = editor_texts[relative_path_from_uri(get_text((get_fields(params.textDocument) or NO_FIELDS).uri) or "") or ""]
		return editor_text and editor_text.editor_text and editor_text or nil
	end
	local function handle_did_change(params)
		--: is(params, Fields)
		--: returns()
		local editor_text = find_editor_text(params)
		if not editor_text then return end
		for _, json_change in ipairs(get_items(params.contentChanges) or {}) do
			local change, indexed_text = get_fields(json_change) or NO_FIELDS, editor_text.editor_text
			local new_text, range = get_text(change.text) or "", get_fields(change.range)
			if indexed_text and range then
				-- The range of each change is for the text after the previous change.
				local start_byte, end_byte = byte_offset_from_json_position(indexed_text, range.start), byte_offset_from_json_position(indexed_text, range["end"])
				editor_text.editor_text = index_lines(indexed_text.full_text:sub(1, start_byte) .. new_text .. indexed_text.full_text:sub(math.max(start_byte, end_byte) + 1))
			else editor_text.editor_text = index_lines(new_text) end
		end
		editor_text.editor_version, last_changed_path = get_number((get_fields(params.textDocument) or NO_FIELDS).version), editor_text.relative_path
		-- Also if the content is the same, because the diagnostics have to be sent with the new version.
		update_assistant(editor_text, true)
	end
	local function handle_did_close(params)
		--: is(params, Fields)
		--: returns()
		local editor_text = find_editor_text(params)
		if not editor_text then return end
		editor_text.editor_text, editor_text.editor_version = nil, nil
		local previous_request = editor_text.problem_request
		editor_text.problem_request = nil
		if previous_request then previous_request.cancel() end
		send_notification("textDocument/publishDiagnostics", { uri = editor_text.editor_uri, diagnostics = json_list({}) })
		update_assistant(editor_text, false)
	end
	-- An editor can send a separate notification for each of hundreds of files. They are reported together, after all received messages
	-- were processed or before the next request.
	local changed_paths = {} --: is(changed_paths, List(String))
	local function report_changed_files()
		local relative_paths = changed_paths
		if #relative_paths == 0 or server_state == "over" then return end
		changed_paths = {}
		listener.on_files_changed(relative_paths)
		request_all_problems()
	end
	local function handle_changed_files(params)
		--: is(params, Fields)
		--: returns()
		local is_first = #changed_paths == 0
		for _, file_event in ipairs(get_items(params.changes) or {}) do changed_paths[#changed_paths + 1] = relative_path_from_uri(get_text((get_fields(file_event) or NO_FIELDS).uri) or "") end
		if is_first and #changed_paths > 0 then event_loop.schedule(report_changed_files, event_loop.now_ms()) end
	end

	-- Calls callback(open_text, byte_offset, operations, respond, fail) once the assistant has the current text. Only the first call of
	-- respond or fail has an effect.
	local function answer_request(request, callback)
		--: is(request, rpc.DeferredRequest); is(callback, Function({ language_assistants.OpenText, Number, results.OperationSequence, Function({ Json }, {}), Function({ results.ErrorResult }, {}) }, {}))
		--: returns()
		local editor_text = find_editor_text(request.params)
		local indexed_text = editor_text and editor_text.editor_text
		if not editor_text or not indexed_text then return request.send_result(JSON_NULL) end
		report_changed_files()
		local byte_offset, operations, is_over = byte_offset_from_json_position(indexed_text, request.params.position), results.create_operation_sequence(), false
		local request_id = request.id
		local function finish(reply)
			--: is(reply, Function({}, {}))
			--: returns()
			if is_over then return end
			is_over, running_requests[request_id] = true, nil
			if editor_text.editor_text ~= indexed_text then return request.send_error(CONTENT_MODIFIED, "the text was changed") end
			reply()
		end
		running_requests[request_id] = { cancel = function()
			if is_over then return end
			is_over, running_requests[request_id] = true, nil
			operations.operation.cancel()
			request.send_error(REQUEST_CANCELLED, "it was cancelled")
		end }
		editor_text.on_assistant_text_current[#editor_text.on_assistant_text_current + 1] = function()
			local open_text = editor_text.assistant_text
			if is_over then return end
			if editor_text.editor_text ~= indexed_text or not open_text then return finish(function() request.send_result(JSON_NULL) end) end
			callback(open_text, byte_offset, operations, function(answer) finish(function() request.send_result(answer) end) end, function(error_result)
				finish(function() request.send_error(REQUEST_FAILED, replace_invalid_utf8(results.error_message_from_result(error_result))) end)
			end)
		end
		update_assistant(editor_text, false)
	end

	local REQUEST_HANDLERS = { ["textDocument/hover"] = function(request)
		answer_request(request, function(open_text, byte_offset, operations, respond, fail)
			if not open_text.explain then return respond(JSON_NULL) end
			operations.set_current_operation(open_text.explain(byte_offset, function(result)
				if result.discriminator ~= "done" then return fail(result) end
				if result.value == "" then return respond(JSON_NULL) end
				respond(json_object({ contents = json_object({ kind = has_markdown and "markdown" or "plaintext", value = replace_invalid_utf8(result.value) }) }))
			end))
		end)
	end, ["textDocument/definition"] = function(request)
		answer_request(request, function(open_text, byte_offset, operations, respond, fail)
			if not open_text.find_definitions then return respond(JSON_NULL) end
			operations.set_current_operation(open_text.find_definitions(byte_offset, function(result)
				if result.discriminator ~= "done" then return fail(result) end
				create_locations(result.value, operations, function(locations) respond(#locations > 0 and json_list(locations) or JSON_NULL) end)
			end))
		end)
	end, ["textDocument/references"] = function(request)
		local wants_definition = (get_fields(request.params.context) or NO_FIELDS).includeDeclaration ~= false
		answer_request(request, function(open_text, byte_offset, operations, respond, fail)
			local find_references, find_definitions = open_text.find_references, open_text.find_definitions
			if not find_references then return respond(JSON_NULL) end
			local function respond_with_locations(file_ranges)
				--: is(file_ranges, List(language_assistants.FileTextRange))
				--: returns()
				create_locations(file_ranges, operations, function(locations) respond(#locations > 0 and json_list(locations) or JSON_NULL) end)
			end
			operations.set_current_operation(find_references(byte_offset, function(result)
				if result.discriminator ~= "done" then return fail(result) end
				if wants_definition or not find_definitions then return respond_with_locations(result.value) end
				local references = result.value
				operations.set_current_operation(find_definitions(byte_offset, function(definitions_result)
					if definitions_result.discriminator ~= "done" then return fail(definitions_result) end
					local definition_keys, other_references = {}, {}
					--: is(definition_keys, Set(String)); is(other_references, List(language_assistants.FileTextRange))
					for _, definition in ipairs(definitions_result.value) do definition_keys[definition.relative_path .. "\0" .. definition.start_byte] = true end
					for _, reference in ipairs(references) do if not definition_keys[reference.relative_path .. "\0" .. reference.start_byte] then other_references[#other_references + 1] = reference end end
					respond_with_locations(other_references)
				end))
			end))
		end)
	end }
	--: is(REQUEST_HANDLERS, Map(String, Function({ rpc.DeferredRequest }, {})))

	local function initialize(params)
		--: is(params, Fields)
		--: returns(Json)
		local client_capabilities = get_fields(params.capabilities) or NO_FIELDS
		local first_folder = get_fields((get_items(params.workspaceFolders) or {})[1])
		local uri = first_folder and get_text(first_folder.uri) or get_text(params.rootUri)
		if uri then root_uri = uri:gsub("/$", "") .. "/" end
		for _, encoding in ipairs(get_items((get_fields(client_capabilities.general) or NO_FIELDS).positionEncodings) or {}) do is_utf8 = is_utf8 or encoding == "utf-8" end
		local formats = get_items((get_fields((get_fields(client_capabilities.textDocument) or NO_FIELDS).hover) or NO_FIELDS).contentFormat)
		has_markdown = formats == nil
		for _, format in ipairs(formats or {}) do has_markdown = has_markdown or format == "markdown" end
		can_watch = (get_fields((get_fields(client_capabilities.workspace) or NO_FIELDS).didChangeWatchedFiles) or NO_FIELDS).dynamicRegistration == true
		server_state = "ready"
		return json_object({ serverInfo = json_object({ name = "pdog" }), capabilities = json_object({ positionEncoding = is_utf8 and "utf-8" or "utf-16", hoverProvider = true, definitionProvider = true, referencesProvider = true,
			-- TextDocumentSyncKind.Incremental
			textDocumentSync = json_object({ openClose = true, change = 2 }) }) })
	end

	local function end_connection(is_expected, error_message)
		--: is(is_expected, Boolean); is(error_message, Optional(String))
		--: returns()
		if server_state == "over" then return end
		server_state = "over"
		language_assistant.close(function() listener.on_editor_disconnected(is_expected, error_message) end)
	end
	local NOTIFICATION_HANDLERS = { ["textDocument/didOpen"] = handle_did_open, ["textDocument/didChange"] = handle_did_change, ["textDocument/didClose"] = handle_did_close, ["workspace/didChangeWatchedFiles"] = handle_changed_files,
		["$/cancelRequest"] = function(params)
			local id = params.id
			local running_request = id ~= nil and running_requests[id]
			if running_request then running_request.cancel() end
		end, initialized = function()
			local known_peer = current_peer
			if not can_watch or not known_peer then return end
			-- Also reports folders, because their files are gone when they are deleted or renamed.
			local watchers = json_list({ json_object({ globPattern = "**/*" }) })
			known_peer.call("client/registerCapability", { registrations = json_list({ json_object({ id = "files", method = "workspace/didChangeWatchedFiles", registerOptions = json_object({ watchers = watchers }) }) }) }, function() end)
		end }
	--: is(NOTIFICATION_HANDLERS, Map(String, Function({ Fields }, {})))

	local peer = rpc.create_peer(function(message) listener.send_bytes(language_server_protocol.encode_message(message)) end, function(method, params)
		if method == "exit" then return end_connection(server_state == "done", nil) end
		local handle_notification = NOTIFICATION_HANDLERS[method]
		if server_state == "ready" and handle_notification then handle_notification(params) end
	end, function() return nil end, function(request)
		if server_state == "new" and request.method == "initialize" then
			request.send_result(initialize(request.params))
			return true
		elseif server_state == "new" then
			request.send_error(SERVER_NOT_INITIALIZED, "initialize comes first")
			return true
		elseif server_state ~= "ready" or request.method == "initialize" then
			request.send_error(INVALID_REQUEST, server_state == "ready" and "it was initialized before" or "it was shut down")
			return true
		elseif request.method == "shutdown" then
			server_state = "done"
			request.send_result(JSON_NULL)
			return true
		end
		local handle_request = REQUEST_HANDLERS[request.method]
		if handle_request then handle_request(request) end
		return handle_request ~= nil
	end)
	current_peer = peer
	return language_server_protocol.create_message_decoder(function(message)
		if server_state == "over" then return end
		local is_handled, error_message = pcall(function()
			peer.handle_message(message)
		end)
		if not is_handled then end_connection(false, error_message) end
	end, function() end_connection(false, "a message without its length") end)
end

return M
