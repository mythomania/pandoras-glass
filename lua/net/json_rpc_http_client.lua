-- A JSON-RPC 2.0 client that sends each call as an HTTP request.
local http = require("net.http")
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local streams = require("net.streams")

--: local Json = json.Json
-- token_header_name: The header with a token that the server demands. If it answers 409 with a new token, the call is repeated once with
-- that, as Transmission requires it.
--: JsonRpcOptions = { http_dependencies = http.HttpClientDependencies, connector = streams.Connector, request_target = String, headers = List(http.HeaderField), token_header_name = Optional(String) }
-- change: Calling the method twice could do it twice, so a call without a response ends as "unclear".
--: MethodEffect = OneOf("read_only", "change")
--: CallJsonRpcMethod = Function({ String, Json, MethodEffect, results.ResultCallback(Json) }, { results.Operation })

local M = {}

function M.create_client(options)
	--: is(options, JsonRpcOptions)
	--: returns(CallJsonRpcMethod)
	local current_token, request_count = nil, 0
	--: is(current_token, Optional(String))
	local function call_method(method, params, effect, callback)
		--: is(method, String)
		--: is(params, Json)
		--: is(effect, MethodEffect)
		--: is(callback, results.ResultCallback(Json))
		local dependencies, token_header_name = options.http_dependencies, options.token_header_name
		local operation_sequence, has_ended = results.create_operation_sequence(), false
		request_count = request_count + 1
		local body = json.serialize({ discriminator = "object", fields = { jsonrpc = "2.0", id = ("%d"):format(request_count), method = method, params = params } })
		local function finish(result)
			--: is(result, results.Result(Json))
			if has_ended then return end
			has_ended = true
			callback(result)
		end
		--: is(finish, results.ResultCallback(Json))
		local function send(is_retry)
			--: is(is_retry, Boolean)
			--: returns()
			local headers, status, body_parts, new_token = { { "Content-Type", "application/json" } }, 0, {}, nil
			--: is(headers, List(http.HeaderField)); is(body_parts, List(String)); is(new_token, Optional(String))
			for _, header in ipairs(options.headers) do headers[#headers + 1] = header end
			local sent_token = current_token
			if token_header_name and sent_token then headers[#headers + 1] = { token_header_name, sent_token } end
			local cancel_request = http.send_request(dependencies, options.connector, { method = "POST", target = options.request_target, headers = headers, body = body }, { on_head = function(head)
				status = head.status
				new_token = token_header_name and head.headers[token_header_name:lower()] or nil
			end, on_body_bytes = function(piece) body_parts[#body_parts + 1] = piece end, on_ended = function(ending)
				if ending.discriminator == "unreachable" then return finish({ discriminator = "not now", error_message = ending.error_message }) end
				if ending.discriminator ~= "complete" then return finish(effect == "change" and { discriminator = "unclear", error_message = ending.error_message } or { discriminator = "not now", error_message = ending.error_message }) end
				if status == 409 and new_token and not is_retry then
					current_token = new_token
					return send(true)
				end
				local ok, document = pcall(function() return json.parse(table.concat(body_parts)) end)
				if not ok then document = nil end
				local response = document ~= nil and schema.fields_from_json(document) or nil
				if not response then return finish(results.failed(("it answered %d without JSON"):format(status))) end
				local response_error = schema.fields_from_json(response.error)
				if response_error then
					local error_data = schema.fields_from_json(response_error.data)
					return finish(results.failed(error_data and schema.text_from_json(error_data.error_string) or schema.text_from_json(response_error.message) or "it refused"))
				end
				local value = response.result
				if value == nil then return finish(results.failed("it answered without a result")) end
				finish(results.success(value))
			end })
			operation_sequence.set_current_operation({ cancel = function()
				cancel_request()
				dependencies.schedule(function() finish(effect == "change" and { discriminator = "unclear", error_message = "it was stopped on the way" } or { discriminator = "stopped" }) end, dependencies.now_ms())
			end })
		end
		send(false)
		return operation_sequence.operation
	end
	--: is(call_method, CallJsonRpcMethod)
	return call_method
end

return M
