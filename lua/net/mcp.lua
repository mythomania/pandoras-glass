-- A client for servers of the Model Context Protocol (version 2025-06-18 and earlier), which describe their own abilities.
--
-- The tools of the server are operations of the same name. If the server has resources, there is the operation "read resource" { uri };
-- named_types["resource"] lists the known URIs. Each prompt is the operation "prompt NAME". The result of a tool is { content,
-- structuredContent }, where content is a list of { type, text | data | resource ... }. A result with isError is reported as "refused".
--
-- A server can also send requests: for an answer of a language model (sampling), for directories (roots) or for input of the user
-- (elicitation). The client declares none of these capabilities, so servers don't send them.
local http = require("net.http")
local json = require("web.json")
local reconnecting_session = require("net.reconnecting_session")
local routes = require("net.routes")
local json_rpc_peer = require("net.json_rpc_peer")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")
local streams = require("net.streams")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: McpMessageSender = { send_message_text = Function({ String }, {}), close = Function({}, {}) }
-- open(on_message, on_opened, on_lost): on_opened gets the sender, or nil and an error message. on_lost(error_message) is called if the
-- connection ends later. Returns a function that cancels.
--: McpTransport = { open = Function({ Function({ String }, {}), Function({ Optional(McpMessageSender), Optional(String) }, {}), Function({ String }, {}) }, { Function({}, {}) }) }
--: McpSession = { peer = json_rpc_peer.JsonRpcPeer, link = McpMessageSender, service_description = services.Service }

local PROTOCOL_VERSION = "2025-06-18"
-- A server that never ends its list is stopped after this many pages.
local MAX_LIST_PAGES = 1000
local fields_of, items_of, text_of = schema.fields_from_json, schema.items_from_json, schema.text_from_json
local NO_FIELDS = {}
--: is(NO_FIELDS, Fields)

-- Sends one message per line, as servers do that run as a local program (linux.stdio_stream).
function M.create_stream_transport(connector)
	--: is(connector, streams.Connector)
	--: returns(McpTransport)
	return { open = function(on_message, on_opened, on_lost)
		--: is(on_message, Function({ String }, {}))
		return connector.open(function(stream, error_message)
			if not stream then return on_opened(nil, error_message) end
			local link
			link = streams.create_link(stream, { on_data = json_rpc_peer.create_line_splitter(on_message), on_ended = function(reason) on_lost(reason == "closed" and "the server ended" or reason) end })
			local opened_stream = link
			on_opened({ send_message_text = function(text) opened_stream:send(text .. "\n") end, close = function() opened_stream:close() end })
		end)
	end }
end

-- The transport "Streamable HTTP". headers: Sent with each request, such as credentials.
function M.create_http_transport(dependencies, connector, path, headers)
	--: is(dependencies, http.HttpClientDependencies)
	--: is(connector, streams.Connector)
	--: is(path, String)
	--: is(headers, List(http.HeaderField))
	--: returns(McpTransport)
	return { open = function(on_message, on_opened, on_lost)
		--: is(on_message, Function({ String }, {}))
		--: is(on_lost, Function({ String }, {}))
		local session_id, is_closed, pending_requests = nil, false, {}
		--: is(session_id, Optional(String)); is(pending_requests, Set(Function({}, { Boolean })))
		local function send_request(method, body, on_head)
			--: is(method, String)
			--: is(body, String)
			--: is(on_head, Function({ http.ResponseHead }, { Boolean }))
			--: returns()
			local request_headers = { { "Accept", "application/json, text/event-stream" }, { "Content-Type", "application/json" }, { "MCP-Protocol-Version", PROTOCOL_VERSION } }
			--: is(request_headers, List(http.HeaderField))
			for _, header in ipairs(headers) do request_headers[#request_headers + 1] = header end
			if session_id then request_headers[#request_headers + 1] = { "Mcp-Session-Id", session_id } end
			local body_parts, feed_items, is_body_wanted = {}, nil, true
			--: is(body_parts, List(String)); is(feed_items, Optional(Function({ String }, {})))
			local cancel_request = nil
			--: is(cancel_request, Optional(Function({}, { Boolean })))
			cancel_request = http.send_request(dependencies, connector, { method = method, target = path, headers = request_headers, body = body, idle_timeout_ms = method == "GET" and 24 * 3600 * 1000 or 600000 }, {
				on_head = function(head)
					session_id = head.headers["mcp-session-id"] or session_id
					is_body_wanted = on_head(head)
					local content_type = head.headers["content-type"] or ""
					if routes.is_streaming_media_type(content_type) then feed_items = routes.create_stream_item_reader(content_type, function(value) on_message(json.serialize(value)) end) end
				end,
				on_body_bytes = function(bytes)
					if not is_body_wanted then return end
					if feed_items then feed_items(bytes) else body_parts[#body_parts + 1] = bytes end
				end,
				on_ended = function(ending)
					if cancel_request then pending_requests[cancel_request] = nil end
					if is_closed then return end
					local body_text = table.concat(body_parts)
					if ending.discriminator ~= "complete" and method == "POST" then return on_lost(ending.error_message) end
					if body_text:find("%S") and is_body_wanted then on_message(body_text) end
				end,
			})
			local cancel_sent_request = cancel_request
			if cancel_sent_request then pending_requests[cancel_sent_request] = true end
		end
		on_opened({
			send_message_text = function(text)
				--: is(text, String)
				send_request("POST", text, function(head)
					if head.status >= 200 and head.status < 300 then return true end
					-- If the server doesn't know the session anymore, a new one is opened.
					on_lost(head.status .. " " .. head.reason)
					return false
				end)
				if text:find('"method":"notifications/initialized"', 1, true) then
					-- Receives the messages that the server sends by itself. A server that doesn't support this responds with 405.
					send_request("GET", "", function(head) return head.status == 200 end)
				end
			end,
			close = function()
				is_closed = true
				for cancel in pairs(pending_requests) do cancel() end
			end,
		})
		return function() is_closed = true end
	end }
end

-- Converts the lists of the server into operations.
local function service_from_lists(server_info, instructions, items_by_list)
	--: is(server_info, Fields)
	--: is(instructions, String)
	--: is(items_by_list, Map(String, List(Json)))
	--: returns(services.Service)
	local operations, names, gaps = {}, {}, {}
	--: is(operations, List(services.Operation)); is(names, types.NamedTypes); is(gaps, List(schema.Gap))
	for _, tool_value in ipairs(items_by_list.tools or {}) do
		local tool = fields_of(tool_value) or NO_FIELDS
		local name = text_of(tool.name) or "?"
		local function read_json_schema(value)
			--: is(value, Json)
			--: returns(types.DataType)
			local reader = schema.create_type_reader(value, gaps)
			local schema_type = reader.read_type(value, name)
			reader.read_referenced_types()
			-- Each tool has its own type names, so they get the name of the tool as a prefix.
			local function add_tool_prefix(named_type)
				--: is(named_type, types.DataType)
				--: returns(types.DataType)
				if named_type.discriminator == "named" then return { discriminator = "named", name = name .. "." .. named_type.name } end
				return named_type
			end
			for type_name, named_type in pairs(reader.referenced_types) do names[name .. "." .. type_name] = named_type end
			local renamed = types.map_type(schema_type, add_tool_prefix)
			for type_name in pairs(reader.referenced_types) do
				local named_type = names[name .. "." .. type_name]
				if named_type then names[name .. "." .. type_name] = types.map_type(named_type, add_tool_prefix) end
			end
			return renamed
		end
		local input_type = types.as_record(types.flatten_type(read_json_schema(tool.inputSchema or { discriminator = "object", fields = NO_FIELDS }), names))
		local annotations = fields_of(tool.annotations) or NO_FIELDS
		local content = { discriminator = "list", element_type = types.create_any_type("what a tool gives has no other type") }
		--: is(content, types.DataType)
		local result_fields = { { name = "content", data_type = content, is_required = true } }
		--: is(result_fields, List(types.Field))
		if tool.outputSchema ~= nil then result_fields[2] = { name = "structuredContent", data_type = read_json_schema(tool.outputSchema or false), is_required = true }
		else gaps[#gaps + 1] = { schema_path = name, problem = "it doesn't say what it gives" } end
		operations[#operations + 1] = { name = name, documentation = text_of(tool.description) or text_of(tool.title) or "", argument_data_type = input_type or { discriminator = "record", fields = {}, additional_fields_type = types.create_any_type("it doesn't say") },
			result_data_type = { discriminator = "record", fields = result_fields, additional_fields_type = types.create_any_type("") },
			effect = annotations.readOnlyHint == true and "read_only" or annotations.idempotentHint == true and "idempotent" or annotations.readOnlyHint == false and "non_idempotent" or "unknown", has_partial_results = false, is_deprecated = false }
	end
	if items_by_list.resources or items_by_list.templates then
		local uris = {}
		--: is(uris, List(String))
		for _, resource in ipairs(items_by_list.resources or {}) do uris[#uris + 1] = text_of((fields_of(resource) or NO_FIELDS).uri) end
		names.resource = { discriminator = "text", format = "uri", choices = #uris > 0 and uris or nil }
		operations[#operations + 1] = { name = "read resource", documentation = "", argument_data_type = { discriminator = "record", fields = { { name = "uri", data_type = { discriminator = "text", format = "uri" }, is_required = true } } },
			result_data_type = types.create_any_type("contents: a list of { uri, mimeType, text or blob }"), effect = "read_only", has_partial_results = false, is_deprecated = false }
	end
	for _, prompt_value in ipairs(items_by_list.prompts or {}) do
		local prompt = fields_of(prompt_value) or NO_FIELDS
		local fields = {}
		--: is(fields, List(types.Field))
		for _, argument in ipairs(items_of(prompt.arguments) or {}) do
			local argument_fields = fields_of(argument) or NO_FIELDS
			fields[#fields + 1] = { name = text_of(argument_fields.name) or "?", data_type = types.create_text_type(), is_required = argument_fields.required == true, description = text_of(argument_fields.description) }
		end
		operations[#operations + 1] = { name = "prompt " .. (text_of(prompt.name) or "?"), documentation = text_of(prompt.description) or "", argument_data_type = { discriminator = "record", fields = fields },
			result_data_type = types.create_any_type("messages: a list of { role, content }"), effect = "read_only", has_partial_results = false, is_deprecated = false }
	end
	return { name = text_of(server_info.title) or text_of(server_info.name) or "", description = instructions, operations = operations, named_types = names, gaps = gaps }
end

-- Opens a session and reads what the server offers, then calls callback(connection) or callback(nil, error_message).
function M.connect(event_loop, transport, callback)
	--: is(event_loop, results.EventLoop)
	--: is(transport, McpTransport)
	--: is(callback, Function({ Optional(services.Connection), Optional(String) }, {}))
	--: returns()
	local connection = nil
	--: is(connection, Optional(services.Connection))
	local handlers_by_token, last_token_number = {}, 0
	--: is(handlers_by_token, Map(String, services.CallHandlers))
	local notify_subscribers = nil
	--: is(notify_subscribers, Optional(Function({ services.ServiceEvent }, {})))
	local function notify_change(event_name, value)
		--: is(event_name, String)
		--: is(value, Json)
		--: returns()
		if notify_subscribers then notify_subscribers({ discriminator = "changed", event_name = event_name, value = value }) end
	end

	local function open(on_opened, on_lost)
		--: is(on_opened, Function({ Optional(McpSession), Optional(String) }, {}))
		--: is(on_lost, Function({ String }, {}))
		--: returns(Function({}, {}))
		local peer, session, has_reported = nil, nil, false
		--: is(peer, Optional(json_rpc_peer.JsonRpcPeer)); is(session, Optional(McpSession))
		local function fail(error_message)
			--: is(error_message, String)
			--: returns()
			local failed_peer, had_reported = peer, has_reported
			-- fail_pending_calls() can call this function again, without knowing the reason. Therefore the state is updated first.
			peer, has_reported = nil, true
			if failed_peer then failed_peer.fail_pending_calls() end
			if had_reported then
				if failed_peer then on_lost(error_message) end
				return
			end
			on_opened(nil, error_message)
		end
		local info, instructions, capabilities = NO_FIELDS, "", NO_FIELDS
		-- Requests all pages of all lists that the server supports.
		local function list_operations(open_peer, on_listed)
			--: is(open_peer, json_rpc_peer.JsonRpcPeer)
			--: is(on_listed, Function({ services.Service }, {}))
			--: returns()
			local lists, items_by_list, list_index = {}, {}, 0
			--: is(lists, List({ String, String, String })); is(items_by_list, Map(String, List(Json)))
			if capabilities.tools ~= nil then lists[#lists + 1] = { "tools", "tools/list", "tools" } end
			if capabilities.resources ~= nil then
				lists[#lists + 1] = { "resources", "resources/list", "resources" }
				lists[#lists + 1] = { "templates", "resources/templates/list", "resourceTemplates" }
			end
			if capabilities.prompts ~= nil then lists[#lists + 1] = { "prompts", "prompts/list", "prompts" } end
			local function request_page(cursor, page)
				--: is(cursor, Optional(String))
				--: is(page, Number)
				--: returns()
				if not cursor then list_index = list_index + 1 end
				local current_list = lists[list_index]
				if not current_list then return on_listed(service_from_lists(info, instructions, items_by_list)) end
				local params = {}
				--: is(params, Fields)
				if cursor then params.cursor = cursor end
				open_peer.call(current_list[2], params, function(result)
					local items = items_by_list[current_list[1]] or {}
					local fields = fields_of(result) or NO_FIELDS
					for _, item in ipairs(items_of(fields[current_list[3]]) or {}) do items[#items + 1] = item end
					items_by_list[current_list[1]] = items
					local next_cursor = text_of(fields.nextCursor)
					request_page(page < MAX_LIST_PAGES and next_cursor or nil, page + 1)
				end)
			end
			request_page(nil, 1)
		end
		return transport.open(function(text)
			local open_peer = peer
			if open_peer then open_peer.handle_message(text) end
		end, function(link, error_message)
			if not link then return fail(error_message or "") end
			local new_peer
			new_peer = json_rpc_peer.create_peer(link.send_message_text, function(method, params)
				if method == "notifications/progress" then
					local progress_handlers = handlers_by_token[text_of(params.progressToken) or ""]
					if progress_handlers and progress_handlers.on_progress then progress_handlers.on_progress(schema.number_from_json(params.progress) or 0, schema.number_from_json(params.total)) end
				elseif method:find("/list_changed$") then
					local open_peer = peer
					if open_peer and session then list_operations(open_peer, function(service_description)
						if connection then connection.service_description = service_description end
						notify_change("operations", { discriminator = "null" })
					end) end
				else notify_change((method:gsub("^notifications/", "")), { discriminator = "object", fields = params }) end
			end, function(method)
				if method == "ping" then return { discriminator = "object", fields = {} } end
				return nil
			end)
			peer = new_peer
			local client = { discriminator = "object", fields = { name = "pdog", version = "0" } }
			--: is(client, Json)
			new_peer.call("initialize", { protocolVersion = PROTOCOL_VERSION, capabilities = { discriminator = "object", fields = {} }, clientInfo = client }, function(result, failure)
				if failure then return fail(failure.message) end
				local fields = fields_of(result)
				if not fields then return fail("no answer to the first message") end
				info, instructions, capabilities = fields_of(fields.serverInfo) or NO_FIELDS, text_of(fields.instructions) or "", fields_of(fields.capabilities) or NO_FIELDS
				new_peer.send_notification("notifications/initialized", {})
				list_operations(new_peer, function(service_description)
					session = { peer = new_peer, link = link, service_description = service_description }
					if has_reported then return end
					has_reported = true
					on_opened(session)
				end)
			end)
		end, fail)
	end

	local session_keeper = reconnecting_session.create_reconnecting_session(event_loop, function(on_session_opened, on_lost)
		return open(function(session, error_message) on_session_opened(session, error_message, nil) end, on_lost)
	end)
	notify_subscribers = session_keeper.notify_subscribers

	local function call(name, arguments, handlers)
		--: is(name, String)
		--: is(arguments, services.Arguments)
		--: is(handlers, services.CallHandlers)
		--: returns(results.Operation)
		local has_ended, cancel_request = false, nil
		--: is(cancel_request, Optional(Function({}, {})))
		last_token_number = last_token_number + 1
		local token = "p" .. last_token_number
		local function finish(outcome)
			--: is(outcome, services.CallOutcome)
			--: returns()
			if has_ended then return end
			has_ended = true
			handlers_by_token[token] = nil
			handlers.on_ended(outcome)
		end
		local problems = connection and services.check_arguments(connection.service_description, name, arguments)
		if problems then event_loop.schedule(function() finish({ discriminator = "wrong", problems = problems }) end, event_loop.now_ms())
		else session_keeper.with_session(function(session)
			--: is(session, McpSession)
			if has_ended then return end
			handlers_by_token[token] = handlers
			local arguments_json = { discriminator = "object", fields = arguments }
			--: is(arguments_json, Json)
			local request_metadata = { discriminator = "object", fields = { progressToken = token } }
			--: is(request_metadata, Json)
			local method, params = "tools/call", { name = name, arguments = arguments_json, _meta = request_metadata }
			--: is(params, Fields)
			local prompt = name:match("^prompt (.*)$")
			if name == "read resource" then method, params = "resources/read", { uri = arguments.uri or "", _meta = request_metadata }
			elseif prompt then method, params = "prompts/get", { name = prompt, arguments = arguments_json, _meta = request_metadata } end
			local operation = services.find_operation(session.service_description, name)
			local id = session.peer.call(method, params, function(result, failure)
				if failure then return finish({ discriminator = "refused", code = ("%d"):format(failure.code), error_message = failure.message, value = failure.data }) end
				if result == nil then return finish({ discriminator = "unclear", error_message = "the server went away" }) end
				local fields = fields_of(result) or NO_FIELDS
				if fields.isError == true then
					local texts = {}
					--: is(texts, List(String))
					for _, content_item in ipairs(items_of(fields.content) or {}) do texts[#texts + 1] = text_of((fields_of(content_item) or NO_FIELDS).text) end
					return finish({ discriminator = "refused", code = "isError", error_message = table.concat(texts, "\n"), value = result })
				end
				finish({ discriminator = "answer", value = result, deviations = operation and types.validate_value(result, operation.result_data_type, session.service_description.named_types) or {} })
			end)
			cancel_request = function()
				session.peer.forget_call(id)
				session.peer.send_notification("notifications/cancelled", { requestId = id })
			end
		end, function(error_message, retry_after_ms) finish({ discriminator = "not now", error_message = error_message, retry_after_ms = retry_after_ms }) end) end
		return { cancel = function()
			if has_ended then return end
			if cancel_request then cancel_request() end
			finish({ discriminator = "stopped", was_sent = cancel_request ~= nil })
		end }
	end

	session_keeper.with_session(function(session)
		--: is(session, McpSession)
		local new_connection = { service_description = session.service_description, call = call, subscribe_to_events = session_keeper.subscribe_to_session, close = function()
			session_keeper.close_session(function(last_session)
				--: is(last_session, McpSession)
				last_session.link.close()
				last_session.peer.fail_pending_calls()
			end)
		end }
		--: is(new_connection, services.Connection)
		connection = new_connection
		callback(new_connection)
	end, function(error_message)
		callback(nil, error_message)
	end)
end

return M
