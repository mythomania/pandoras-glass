-- A connection (net.service) to a service that speaks JSON-RPC in lines. It's opened by the first call, and again by the next call after it
-- was lost.
local json = require("web.json")
local json_rpc_peer = require("net.json_rpc_peer")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")
local streams = require("net.streams")

local M = {}

--: local Json = json.Json
-- Introduces this client to the server. The callback gets nil once calls can be sent, or an error message.
--: InitializeSession = Function({ json_rpc_peer.JsonRpcPeer, Function({ Optional(String) }, {}) }, {})
-- answer_request, on_notification: For what the server sends. All calls share a stream, so nothing tells which call it belongs to.
-- answer_request returns nil for an unknown method. on_disconnected: Called when an open connection was lost or closed.
--: JsonRpcConnectionOptions = { initialize_session = InitializeSession, answer_request = Function({ String, schema.Fields }, { Optional(Json) }), on_deferred_request = Optional(Function({ json_rpc_peer.DeferredRequest }, { Boolean })), on_notification = Function({ String, schema.Fields }, {}), on_disconnected = Function({ String }, {}) }
--: is_data_type(JsonRpcConnectionOptions)

function M.connect(event_loop, connector, service_description, options)
	--: is(event_loop, results.EventLoop)
	--: is(connector, streams.Connector)
	--: is(service_description, services.Service)
	--: is(options, JsonRpcConnectionOptions)
	--: returns(services.Connection)
	local link, peer, is_session_ready, pending_sends, cancel_opening = nil, nil, false, {}, nil
	--: is(link, Optional(streams.Link)); is(peer, Optional(json_rpc_peer.JsonRpcPeer)); is(pending_sends, Map(Number, Function({ Optional(json_rpc_peer.JsonRpcPeer), String }, {}))); is(cancel_opening, Optional(Function({}, {})))
	local last_call_number, is_closed = 0, false

	local function disconnect(error_message)
		--: is(error_message, String)
		--: returns()
		local open_link, old_peer, sends = link, peer, pending_sends
		link, peer, is_session_ready, pending_sends, cancel_opening = nil, nil, false, {}, nil
		if open_link then open_link:close() end
		if old_peer then old_peer.fail_pending_calls() end
		for _, send in pairs(sends) do send(nil, error_message) end
		if open_link then options.on_disconnected(error_message) end
	end
	local function open()
		--: returns()
		if link or cancel_opening then return end
		cancel_opening = connector.open(function(stream, error_message)
			cancel_opening = nil
			if not stream then return disconnect(error_message or "it can't be reached") end
			local feed_bytes = nil
			--: is(feed_bytes, Optional(Function({ String }, {})))
			local opened_link = streams.create_link(stream, { on_data = function(bytes)
				local feed = feed_bytes
				if not feed then return end
				if not pcall(function() feed(bytes) end) then disconnect("it said what isn't JSON-RPC") end
			end, on_ended = disconnect })
			local new_peer = json_rpc_peer.create_peer(function(text) opened_link:send(text .. "\n") end, options.on_notification, options.answer_request, options.on_deferred_request)
			feed_bytes = json_rpc_peer.create_line_splitter(function(line)
				--: is(line, String)
				if link == opened_link then new_peer.handle_message(line) end
			end)
			link, peer = opened_link, new_peer
			options.initialize_session(new_peer, function(session_error)
				if link ~= opened_link then return end
				if session_error then return disconnect(session_error) end
				is_session_ready = true
				local sends = pending_sends
				pending_sends = {}
				for _, send in pairs(sends) do send(new_peer, "") end
			end)
		end)
	end
	return { service_description = service_description, call = function(name, arguments, handlers)
		local call_number, has_ended, was_sent, request_id = last_call_number + 1, false, false, nil
		--: is(request_id, Optional(Number))
		last_call_number = call_number
		local function finish(outcome)
			--: is(outcome, services.CallOutcome)
			--: returns()
			if has_ended then return end
			has_ended = true
			pending_sends[call_number] = nil
			handlers.on_ended(outcome)
		end
		local problems = services.check_arguments(service_description, name, arguments)
		if problems or is_closed then
			event_loop.schedule(function() finish(problems and { discriminator = "wrong", problems = problems } or { discriminator = "not now", error_message = "the connection was closed" }) end, event_loop.now_ms())
		else
			local function send(ready_peer, error_message)
				--: is(ready_peer, Optional(json_rpc_peer.JsonRpcPeer))
				--: is(error_message, String)
				--: returns()
				if has_ended then return end
				if not ready_peer then return finish({ discriminator = "not now", error_message = error_message }) end
				was_sent = true
				request_id = ready_peer.call(name, arguments, function(value, error_object)
					if error_object then finish({ discriminator = "refused", code = ("%d"):format(error_object.code), error_message = error_object.message, value = error_object.data })
					elseif value ~= nil then finish({ discriminator = "answer", value = value, deviations = {} })
					else finish({ discriminator = "unclear", error_message = "the connection broke off" }) end
				end)
			end
			local ready_peer = peer
			if ready_peer and is_session_ready then send(ready_peer, "") else
				pending_sends[call_number] = send
				event_loop.schedule(open, event_loop.now_ms())
			end
		end
		return { cancel = function()
			local current_peer, current_request = peer, request_id
			if current_peer and current_request then current_peer.forget_call(current_request) end
			finish({ discriminator = "stopped", was_sent = was_sent })
		end }
	end, close = function()
		is_closed = true
		local cancel_now = cancel_opening
		if cancel_now then cancel_now() end
		disconnect("the connection was closed")
	end }
end

return M
