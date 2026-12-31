-- JSON-RPC 2.0, each question a request over HTTP.
--
--   json_rpc(options) -> ask(method, params, is_change, told) -> a Running: tells a Json. params: a list or fields, as the service wants
--     options: { tools, reach, path, headers, token_header }. token_header: a header without whose newest value the service answers 409 and says it, as Transmission does; or nil
--     is_change: whether asking again could do it twice, so that a lost answer is "unclear"
local http = require("net.http")
local json = require("web.json")
local results = require("results")
local schema = require("net.schema")
local streams = require("net.streams")

--: local Json = json.Json
--: Options = { tools = http.HttpClientDependencies, reach = streams.Connector, path = String, headers = List(http.Header), token_header = Optional(String) }
--: CallMethod = Function({ String, Json, Boolean, results.ResultCallback(Json) }, { results.Operation })

return function(options)
	--: is(options, Options)
	local token, count = nil, 0
	--: is(token, Optional(String))
	local function ask(method, params, is_change, told)
		--: is(method, String)
		--: is(params, Json)
		--: is(is_change, Boolean)
		--: is(told, results.ResultCallback(Json))
		local tools, name = options.tools, options.token_header
		local steps, is_over = results.create_operation_sequence(), false
		count = count + 1
		local body = json.serialize({ discriminator = "object", fields = { jsonrpc = "2.0", id = ("%d"):format(count), method = method, params = params } })
		local function finish(result)
			--: is(result, results.Result(Json))
			if is_over then return end
			is_over = true
			told(result)
		end
		--: is(finish, results.ResultCallback(Json))
		local function go(is_again)
			--: is(is_again, Boolean)
			--: returns()
			local headers, status, parts, fresh = { { "Content-Type", "application/json" } }, 0, {}, nil
			--: is(headers, List(http.Header)); is(parts, List(String)); is(fresh, Optional(String))
			for _, one in ipairs(options.headers) do headers[#headers + 1] = one end
			local own = token
			if name and own then headers[#headers + 1] = { name, own } end
			local stop = http.ask(tools, options.reach, { method = "POST", target = options.path, headers = headers, body = body }, { head = function(head)
				status = head.status
				fresh = name and head.headers[name:lower()] or nil
			end, body = function(piece) parts[#parts + 1] = piece end, on_ended = function(ending)
				if ending.discriminator == "unreachable" then return finish({ discriminator = "not now", error_message = ending.error_message }) end
				if ending.discriminator ~= "whole" then return finish(is_change and { discriminator = "unclear", error_message = ending.error_message } or { discriminator = "not now", error_message = ending.error_message }) end
				if status == 409 and fresh and not is_again then
					token = fresh
					return go(true)
				end
				local worked, read = pcall(function() return json.parse(table.concat(parts)) end)
				if not worked then read = nil end
				local answer = read ~= nil and schema.fields(read) or nil
				if not answer then return finish(results.failed(("it answered %d without JSON"):format(status))) end
				local problem = schema.fields(answer.error)
				if problem then
					local more = schema.fields(problem.data)
					return finish(results.failed(more and schema.text(more.error_string) or schema.text(problem.message) or "it refused"))
				end
				local value = answer.result
				if value == nil then return finish(results.failed("it answered without a result")) end
				finish(results.success(value))
			end })
			steps.set_current_operation({ cancel = function()
				stop()
				tools.schedule(function() finish(is_change and { discriminator = "unclear", error_message = "it was stopped on the way" } or { discriminator = "stopped" }) end, tools.now_ms())
			end })
		end
		go(false)
		return steps.operation
	end
	--: is(ask, CallMethod)
	return ask
end
