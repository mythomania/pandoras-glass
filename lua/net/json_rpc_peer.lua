-- A JSON-RPC 2.0 peer that both sends and answers requests, over any transport that carries whole messages.
local json = require("web.json")
local schema = require("net.json_schema")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: ErrorObject = { code = Number, message = String, data = Json }
-- Gets the result, or the error from the other side. Both are nil if no response will come, because the connection is lost. Called at most
-- once.
--: JsonRpcResponseCallback = Function({ Optional(Json), Optional(ErrorObject) }, {})
-- A request that is answered later, for example after asking the user. Call send_result or send_error once. send_result(nil) reports that
-- the method doesn't exist here.
--: DeferredRequest = { id = Json, method = String, params = Fields, send_result = Function({ Optional(Json) }, {}), send_error = Function({ Number, String }, {}) }
-- call: Returns the ID of the request. handle_message: Takes a message or a batch, and raises an error if it's neither. fail_pending_calls:
-- Call it when the connection is lost. forget_call: The callback of this request isn't called anymore.
--: JsonRpcPeer = { call = Function({ String, Fields, JsonRpcResponseCallback }, { Number }), send_notification = Function({ String, Fields }, {}), handle_message = Function({ String }, {}), fail_pending_calls = Function({}, {}), forget_call = Function({ Number }, {}) }

local MAX_NESTING_DEPTH = 256
local JSON_NULL = { discriminator = "null" }
--: is(JSON_NULL, Json)
local fields_of, text_of = schema.fields_from_json, schema.text_from_json

-- send: Sends one message. on_request: Returns the result, or nil if the method doesn't exist here. on_deferred_request: Returns whether it
-- answers the request itself; if not, or without this function, on_request does.
function M.create_peer(send, on_notification, on_request, on_deferred_request)
	--: is(send, Function({ String }, {}))
	--: is(on_notification, Function({ String, Fields }, {}))
	--: is(on_request, Function({ String, Fields }, { Optional(Json) }))
	--: is(on_deferred_request, Optional(Function({ DeferredRequest }, { Boolean })))
	--: returns(JsonRpcPeer)
	local pending_callbacks, last_id = {}, 0
	--: is(pending_callbacks, Map(Number, JsonRpcResponseCallback))
	local function send_object(fields)
		--: is(fields, Fields)
		--: returns()
		fields.jsonrpc = "2.0"
		send(json.serialize({ discriminator = "object", fields = fields }))
	end
	local function handle_object(message)
		--: is(message, Json)
		--: returns()
		local fields = fields_of(message) or error("a message that isn't a record", 0)
		local method, id = text_of(fields.method), fields.id
		if method then
			local params = fields_of(fields.params) or {}
			if id == nil then return on_notification(method, params) end
			local function respond_with_error(code, error_message)
				--: is(code, Number); is(error_message, String)
				--: returns()
				local error_object = { discriminator = "object", fields = { code = code, message = error_message } }
				--: is(error_object, Json)
				send_object({ id = id, error = error_object })
			end
			local function respond(result)
				--: is(result, Optional(Json))
				--: returns()
				if result ~= nil then return send_object({ id = id, result = result }) end
				-- Section 5.1: method not found.
				respond_with_error(-32601, "there is no " .. method)
			end
			if on_deferred_request and on_deferred_request({ id = id, method = method, params = params, send_result = respond, send_error = respond_with_error }) then return end
			return respond(on_request(method, params))
		end
		local request_id = type(id) == "number" and id or 0
		local callback = pending_callbacks[request_id]
		if not callback then return end
		pending_callbacks[request_id] = nil
		local error_fields = fields_of(fields.error)
		if error_fields then
			callback(nil, { code = schema.number_from_json(error_fields.code) or 0, message = text_of(error_fields.message) or "", data = error_fields.data or JSON_NULL })
		elseif fields.result == nil then callback(JSON_NULL)
		else callback(fields.result) end
	end
	return {
		call = function(method, params, callback)
			--: is(method, String)
			--: is(params, Fields)
			last_id = last_id + 1
			pending_callbacks[last_id] = callback
			local id = last_id
			send_object({ id = id, method = method, params = { discriminator = "object", fields = params } })
			return id
		end,
		send_notification = function(method, params)
			--: is(method, String)
			--: is(params, Fields)
			send_object({ method = method, params = { discriminator = "object", fields = params } })
		end,
		handle_message = function(text)
			--: is(text, String)
			local message, error_message = json.parse(text, MAX_NESTING_DEPTH)
			if message == nil then error(error_message or "not JSON", 0) end
			local batch = schema.items_from_json(message)
			for _, object in ipairs(batch or { message }) do handle_object(object) end
		end,
		fail_pending_calls = function()
			local callbacks = pending_callbacks
			pending_callbacks = {}
			for _, callback in pairs(callbacks) do callback(nil, nil) end
		end,
		forget_call = function(id)
			--: is(id, Number)
			pending_callbacks[id] = nil
		end,
	}
end

-- Returns a function that takes pieces of data and calls on_line for each complete line that isn't blank, without its line ending.
function M.create_line_splitter(on_line)
	--: is(on_line, Function({ String }, {}))
	--: returns(Function({ String }, {}))
	local line_parts = {}
	--: is(line_parts, List(String))
	return function(data)
		--: is(data, String)
		local position = 1
		while true do
			local line_end = data:find("\n", position, true)
			if not line_end then
				if position <= #data then line_parts[#line_parts + 1] = data:sub(position) end
				return
			end
			line_parts[#line_parts + 1] = data:sub(position, line_end - 1)
			local line = table.concat(line_parts):gsub("\r$", "")
			line_parts, position = {}, line_end + 1
			if line:find("%S") then on_line(line) end
		end
	end
end

return M
