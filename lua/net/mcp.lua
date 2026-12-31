-- Servers of the Model Context Protocol (2025-06-18 and before), which say themselves what they can do.
--
--   mcp.connect(tools, carrier, done): done(connection, why) once it's known what the server has, or nil and why. tools: { now_ms, wake }
--   mcp.over_stream(tools, reach) -> a Carrier: one message a line, as a program that is started for it speaks (linux.stdio_stream)
--   mcp.over_http(tools, reach, path, headers) -> a Carrier: "Streamable HTTP". tools: net.http's. headers: what proves who is asking
--
-- Its tools are operations, by their names. Besides them, if it has any: "read resource" { uri }, with those that are listed as choices to
-- pick from in the service_description's names["resource"], and "prompt NAME" for each prompt. What a tool gives is
-- { content = a list of { type, text | data | resource ... }, structuredContent }, and one that says isError was refused.
--
-- The server can ask back for a language model's answer, directories, or something from the person. None of it is offered here, which
-- it's told when it begins, so it doesn't.
local http = require("net.http")
local json = require("web.json")
local keeping = require("net.reconnecting_session")
local routes = require("net.routes")
local rpc = require("net.json_rpc_peer")
local results = require("results")
local schema = require("net.schema")
local services = require("net.service")
local streams = require("net.streams")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: Link = { send = Function({ String }, {}), close = Function({}, {}) }
-- open(got, opened, lost): got(text): a message. opened(link) or opened(nil, why). lost(why). begun: once it's agreed on a version
--: Carrier = { open = Function({ Function({ String }, {}), Function({ Optional(Link), Optional(String) }, {}), Function({ String }, {}) }, { Function({}, {}) }) }
--: Session = { peer = rpc.JsonRpcPeer, link = Link, service_description = services.Service }

local VERSION = "2025-06-18"
-- A list comes in pages; this is where a server that never ends one is left (pages).
local MOST_PAGES = 1000
local fields_of, items_of, text_of = schema.fields, schema.items, schema.text
local NONE = {}
--: is(NONE, Fields)

function M.over_stream(reach)
	--: is(reach, streams.Connector)
	--: returns(Carrier)
	return { open = function(got, opened, lost)
		--: is(got, Function({ String }, {}))
		return reach.open(function(stream, why)
			if not stream then return opened(nil, why) end
			local link
			link = streams.create_link(stream, { on_data = rpc.create_line_splitter(got), on_ended = function(reason) lost(reason == "closed" and "the server ended" or reason) end })
			local own = link
			opened({ send = function(text) own:send(text .. "\n") end, close = function() own:close() end })
		end)
	end }
end

function M.over_http(tools, reach, path, headers)
	--: is(tools, http.HttpClientDependencies)
	--: is(reach, streams.Connector)
	--: is(path, String)
	--: is(headers, List(http.HeaderField))
	--: returns(Carrier)
	return { open = function(got, opened, lost)
		--: is(got, Function({ String }, {}))
		--: is(lost, Function({ String }, {}))
		local session, is_over, stops = nil, false, {}
		--: is(session, Optional(String)); is(stops, Set(Function({}, { Boolean })))
		local function ask(method, body, on_head)
			--: is(method, String)
			--: is(body, String)
			--: is(on_head, Function({ http.ResponseHead }, { Boolean }))
			--: returns()
			local own = { { "Accept", "application/json, text/event-stream" }, { "Content-Type", "application/json" }, { "MCP-Protocol-Version", VERSION } }
			--: is(own, List(http.HeaderField))
			for _, header in ipairs(headers) do own[#own + 1] = header end
			if session then own[#own + 1] = { "Mcp-Session-Id", session } end
			local parts, items, is_wanted = {}, nil, true
			--: is(parts, List(String)); is(items, Optional(Function({ String }, {})))
			local stop = nil
			--: is(stop, Optional(Function({}, { Boolean })))
			stop = http.send_request(tools, reach, { method = method, target = path, headers = own, body = body, idle_timeout_ms = method == "GET" and 24 * 3600 * 1000 or 600000 }, {
				on_head = function(head)
					session = head.headers["mcp-session-id"] or session
					is_wanted = on_head(head)
					local media = head.headers["content-type"] or ""
					if routes.is_stream(media) then items = routes.items(media, function(value) got(json.serialize(value)) end) end
				end,
				on_body_bytes = function(piece)
					if not is_wanted then return end
					if items then items(piece) else parts[#parts + 1] = piece end
				end,
				on_ended = function(ending)
					if stop then stops[stop] = nil end
					if is_over then return end
					local whole = table.concat(parts)
					if ending.discriminator ~= "complete" and method == "POST" then return lost(ending.error_message) end
					if whole:find("%S") and is_wanted then got(whole) end
				end,
			})
			local own_stop = stop
			if own_stop then stops[own_stop] = true end
		end
		opened({
			send = function(text)
				--: is(text, String)
				ask("POST", text, function(head)
					if head.status >= 200 and head.status < 300 then return true end
					-- A session that the server doesn't know any more begins anew.
					lost(head.status .. " " .. head.reason)
					return false
				end)
				if text:find('"method":"notifications/initialized"', 1, true) then
					-- What the server says by itself. Not every server has that, and says so with 405.
					ask("GET", "", function(head) return head.status == 200 end)
				end
			end,
			close = function()
				is_over = true
				for stop in pairs(stops) do stop() end
			end,
		})
		return function() is_over = true end
	end }
end

-- What the server's lists say, as operations.
local function describe(info, instructions, all)
	--: is(info, Fields)
	--: is(instructions, String)
	--: is(all, Map(String, List(Json)))
	--: returns(services.Service)
	local operations, names, gaps = {}, {}, {}
	--: is(operations, List(services.Operation)); is(names, types.Names); is(gaps, List(schema.Gap))
	for _, one in ipairs(all.tools or {}) do
		local tool = fields_of(one) or NONE
		local name = text_of(tool.name) or "?"
		local function read(value)
			--: is(value, Json)
			--: returns(types.Type)
			local reader = schema.reader(value, gaps)
			local type_ = reader.read_type(value, name)
			reader.finish()
			-- Each tool has names of its own.
			local function rename(own)
				--: is(own, types.Type)
				--: returns(types.Type)
				if own.discriminator == "named" then return { discriminator = "named", name = name .. "." .. own.name } end
				return own
			end
			for inner, each in pairs(reader.names) do names[name .. "." .. inner] = each end
			local renamed = types.map(type_, rename)
			for inner in pairs(reader.names) do
				local each = names[name .. "." .. inner]
				if each then names[name .. "." .. inner] = types.map(each, rename) end
			end
			return renamed
		end
		local input = types.as_record(types.flat(read(tool.inputSchema or { discriminator = "object", fields = NONE }), names))
		local marks = fields_of(tool.annotations) or NONE
		local content = { discriminator = "list", element_type = types.anything("what a tool gives has no other type") }
		--: is(content, types.Type)
		local gives = { { name = "content", data_type = content, is_required = true } }
		--: is(gives, List(types.Field))
		if tool.outputSchema ~= nil then gives[2] = { name = "structuredContent", data_type = read(tool.outputSchema or false), is_required = true }
		else gaps[#gaps + 1] = { place = name, what = "it doesn't say what it gives" } end
		operations[#operations + 1] = { name = name, about = text_of(tool.description) or text_of(tool.title) or "", takes = input or { discriminator = "record", fields = {}, additional_fields_type = types.anything("it doesn't say") },
			gives = { discriminator = "record", fields = gives, additional_fields_type = types.anything("") },
			effect = marks.readOnlyHint == true and "none" or marks.idempotentHint == true and "once" or marks.readOnlyHint == false and "each" or "unknown", is_in_parts = false, is_old = false }
	end
	if all.resources or all.templates then
		local uris = {}
		--: is(uris, List(String))
		for _, one in ipairs(all.resources or {}) do uris[#uris + 1] = text_of((fields_of(one) or NONE).uri) end
		names.resource = { discriminator = "text", format = "uri", choices = #uris > 0 and uris or nil }
		operations[#operations + 1] = { name = "read resource", about = "", takes = { discriminator = "record", fields = { { name = "uri", data_type = { discriminator = "text", format = "uri" }, is_required = true } } },
			gives = types.anything("contents: a list of { uri, mimeType, text or blob }"), effect = "none", is_in_parts = false, is_old = false }
	end
	for _, one in ipairs(all.prompts or {}) do
		local prompt = fields_of(one) or NONE
		local fields = {}
		--: is(fields, List(types.Field))
		for _, each in ipairs(items_of(prompt.arguments) or {}) do
			local own = fields_of(each) or NONE
			fields[#fields + 1] = { name = text_of(own.name) or "?", data_type = types.text(), is_required = own.required == true, description = text_of(own.description) }
		end
		operations[#operations + 1] = { name = "prompt " .. (text_of(prompt.name) or "?"), about = text_of(prompt.description) or "", takes = { discriminator = "record", fields = fields },
			gives = types.anything("messages: a list of { role, content }"), effect = "none", is_in_parts = false, is_old = false }
	end
	return { name = text_of(info.title) or text_of(info.name) or "", description = instructions, operations = operations, names = names, gaps = gaps }
end

function M.connect(tools, carrier, done)
	--: is(tools, results.EventLoop)
	--: is(carrier, Carrier)
	--: is(done, Function({ Optional(services.Connection), Optional(String) }, {}))
	--: returns()
	local connection = nil
	--: is(connection, Optional(services.Connection))
	local hearings, tokens = {}, 0
	--: is(hearings, Map(String, services.Hearing))
	local tell = nil
	--: is(tell, Optional(Function({ services.ServiceEvent }, {})))
	local function changed(what, value)
		--: is(what, String)
		--: is(value, Json)
		--: returns()
		if tell then tell({ discriminator = "changed", event_name = what, value = value }) end
	end

	local function open(opened, lost)
		--: is(opened, Function({ Optional(Session), Optional(String) }, {}))
		--: is(lost, Function({ String }, {}))
		--: returns(Function({}, {}))
		local peer, session, is_done = nil, nil, false
		--: is(peer, Optional(rpc.JsonRpcPeer)); is(session, Optional(Session))
		local function fail(why)
			--: is(why, String)
			--: returns()
			local own, was_done = peer, is_done
			-- Whoever still waits for an answer calls this as well, and doesn't know why.
			peer, is_done = nil, true
			if own then own.fail_pending_calls() end
			if was_done then
				if own then lost(why) end
				return
			end
			opened(nil, why)
		end
		local info, instructions, able = NONE, "", NONE
		-- All pages of all lists that the server says it has.
		local function look(own, then_do)
			--: is(own, rpc.JsonRpcPeer)
			--: is(then_do, Function({ services.Service }, {}))
			--: returns()
			local wanted, all, at = {}, {}, 0
			--: is(wanted, List({ String, String, String })); is(all, Map(String, List(Json)))
			if able.tools ~= nil then wanted[#wanted + 1] = { "tools", "tools/list", "tools" } end
			if able.resources ~= nil then
				wanted[#wanted + 1] = { "resources", "resources/list", "resources" }
				wanted[#wanted + 1] = { "templates", "resources/templates/list", "resourceTemplates" }
			end
			if able.prompts ~= nil then wanted[#wanted + 1] = { "prompts", "prompts/list", "prompts" } end
			local function step(cursor, page)
				--: is(cursor, Optional(String))
				--: is(page, Number)
				--: returns()
				if not cursor then at = at + 1 end
				local one = wanted[at]
				if not one then return then_do(describe(info, instructions, all)) end
				local params = {}
				--: is(params, Fields)
				if cursor then params.cursor = cursor end
				own.call(one[2], params, function(result)
					local list = all[one[1]] or {}
					local fields = fields_of(result) or NONE
					for _, each in ipairs(items_of(fields[one[3]]) or {}) do list[#list + 1] = each end
					all[one[1]] = list
					local following = text_of(fields.nextCursor)
					step(page < MOST_PAGES and following or nil, page + 1)
				end)
			end
			step(nil, 1)
		end
		return carrier.open(function(text)
			local own = peer
			if own then own.handle_message(text) end
		end, function(link, why)
			if not link then return fail(why or "") end
			local own
			own = rpc.create_peer(link.send, function(method, params)
				if method == "notifications/progress" then
					local hearing = hearings[text_of(params.progressToken) or ""]
					if hearing and hearing.progress then hearing.progress(schema.number(params.progress) or 0, schema.number(params.total)) end
				elseif method:find("/list_changed$") then
					local same = peer
					if same and session then look(same, function(service_description)
						if connection then connection.service_description = service_description end
						changed("operations", { discriminator = "null" })
					end) end
				else changed((method:gsub("^notifications/", "")), { discriminator = "object", fields = params }) end
			end, function(method)
				if method == "ping" then return { discriminator = "object", fields = {} } end
				return nil
			end)
			peer = own
			local client = { discriminator = "object", fields = { name = "pdog", version = "0" } }
			--: is(client, Json)
			own.call("initialize", { protocolVersion = VERSION, capabilities = { discriminator = "object", fields = {} }, clientInfo = client }, function(result, failure)
				if failure then return fail(failure.message) end
				local fields = fields_of(result)
				if not fields then return fail("no answer to the first message") end
				info, instructions, able = fields_of(fields.serverInfo) or NONE, text_of(fields.instructions) or "", fields_of(fields.capabilities) or NONE
				own.send_notification("notifications/initialized", {})
				look(own, function(service_description)
					session = { peer = own, link = link, service_description = service_description }
					if is_done then return end
					is_done = true
					opened(session)
				end)
			end)
		end, fail)
	end

	local keeper = keeping.create_reconnecting_session(tools, function(done_opening, lost)
		return open(function(session, why) done_opening(session, why, nil) end, lost)
	end)
	tell = keeper.notify_subscribers

	local function call(name, arguments, hearing)
		--: is(name, String)
		--: is(arguments, services.Arguments)
		--: is(hearing, services.Hearing)
		--: returns(services.Call)
		local is_over, stop_it = false, nil
		--: is(stop_it, Optional(Function({}, {})))
		tokens = tokens + 1
		local token = "p" .. tokens
		local function finish(outcome)
			--: is(outcome, services.CallOutcome)
			--: returns()
			if is_over then return end
			is_over = true
			hearings[token] = nil
			hearing.on_ended(outcome)
		end
		local problems = connection and services.check_arguments(connection.service_description, name, arguments)
		if problems then tools.schedule(function() finish({ discriminator = "wrong", problems = problems }) end, tools.now_ms())
		else keeper.with_session(function(session)
			--: is(session, Session)
			if is_over then return end
			hearings[token] = hearing
			local given = { discriminator = "object", fields = arguments }
			--: is(given, Json)
			local mark = { discriminator = "object", fields = { progressToken = token } }
			--: is(mark, Json)
			local method, params = "tools/call", { name = name, arguments = given, _meta = mark }
			--: is(params, Fields)
			local prompt = name:match("^prompt (.*)$")
			if name == "read resource" then method, params = "resources/read", { uri = arguments.uri or "", _meta = mark }
			elseif prompt then method, params = "prompts/get", { name = prompt, arguments = given, _meta = mark } end
			local operation = services.operation(session.service_description, name)
			local id = session.peer.call(method, params, function(result, failure)
				if failure then return finish({ discriminator = "refused", code = ("%d"):format(failure.code), error_message = failure.message, value = failure.data }) end
				if result == nil then return finish({ discriminator = "unclear", error_message = "the server went away" }) end
				local fields = fields_of(result) or NONE
				if fields.isError == true then
					local texts = {}
					--: is(texts, List(String))
					for _, one in ipairs(items_of(fields.content) or {}) do texts[#texts + 1] = text_of((fields_of(one) or NONE).text) end
					return finish({ discriminator = "refused", code = "isError", error_message = table.concat(texts, "\n"), value = result })
				end
				finish({ discriminator = "answer", value = result, notes = operation and types.validate_value(result, operation.gives, session.service_description.names) or {} })
			end)
			stop_it = function()
				session.peer.forget_call(id)
				session.peer.send_notification("notifications/cancelled", { requestId = id })
			end
		end, function(why, again_ms) finish({ discriminator = "not now", error_message = why, after_ms = again_ms }) end) end
		return { cancel = function()
			if is_over then return end
			if stop_it then stop_it() end
			finish({ discriminator = "stopped", was_sent = stop_it ~= nil })
		end }
	end

	keeper.with_session(function(session)
		--: is(session, Session)
		local own = { service_description = session.service_description, call = call, follow = keeper.subscribe_to_session, close = function()
			keeper.close_session(function(last)
				--: is(last, Session)
				last.link.close()
				last.peer.fail_pending_calls()
			end)
		end }
		--: is(own, services.Connection)
		connection = own
		done(own)
	end, function(why)
		done(nil, why)
	end)
end

return M
