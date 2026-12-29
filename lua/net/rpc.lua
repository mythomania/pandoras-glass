-- JSON-RPC 2.0 in both directions, over lines of JSON or whatever else carries whole messages.
--
--   rpc.peer(send, on_note, on_question, on_slow_question) -> { ask, note, got, fail }
--     send(text): carries one message. on_note(method, params): a notification came. on_question(method, params) -> the result, or nil
--       for one that isn't answered here
--     on_slow_question(question) -> whether it's answered later, such as by a person; on_question isn't asked then. nil: none is. question: { id, method, params, answer }
--       answer(result) or fail_with(code, message): once. answer(nil): it isn't answered here
--     ask(method, params, done) -> its id. done(result, failure) once: failure: { code, message, data } from the other side; both nil: it never came
--     note(method, params): a notification
--     got(text): a message came, or a list of them. An error if it isn't one
--     fail(): the other side is gone, so nothing that is still open will be answered
--     forget(id): it won't be told of the answer
--   rpc.lines(emit) -> push(data): calls emit(line) for each whole line
local json = require("web.json")
local schema = require("net.schema")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: Failure = { code = Number, message = String, data = Json }
--: Done = Function({ Optional(Json), Optional(Failure) }, {})
--: SlowQuestion = { id = Json, method = String, params = Fields, answer = Function({ Optional(Json) }, {}), fail_with = Function({ Number, String }, {}) }
--: Peer = { ask = Function({ String, Fields, Done }, { Number }), note = Function({ String, Fields }, {}), got = Function({ String }, {}), fail = Function({}, {}), forget = Function({ Number }, {}) }

local DEEPEST = 256
local NONE = { is = "null" }
--: is(NONE, Json)
local fields_of, text_of = schema.fields, schema.text

function M.peer(send, on_note, on_question, on_slow_question)
	--: is(send, Function({ String }, {}))
	--: is(on_note, Function({ String, Fields }, {}))
	--: is(on_question, Function({ String, Fields }, { Optional(Json) }))
	--: is(on_slow_question, Optional(Function({ SlowQuestion }, { Boolean })))
	local open, last = {}, 0
	--: is(open, Map(Number, Done))
	local function write(fields)
		--: is(fields, Fields)
		fields.jsonrpc = "2.0"
		send(json.write({ is = "object", fields = fields }))
	end
	local function one(message)
		--: is(message, Json)
		local fields = fields_of(message) or error("a message that isn't a record", 0)
		local method, id = text_of(fields.method), fields.id
		if method then
			local params = fields_of(fields.params) or {}
			if id == nil then return on_note(method, params) end
			local function refuse(code, why)
				--: is(code, Number); is(why, String)
				local failure = { is = "object", fields = { code = code, message = why } }
				--: is(failure, Json)
				write({ id = id, error = failure })
			end
			local function reply(answer)
				--: is(answer, Optional(Json))
				if answer ~= nil then return write({ id = id, result = answer }) end
				-- Section 5.1.
				refuse(-32601, "there is no " .. method)
			end
			--: is_function(reply, { Optional(Json) }, {})
			if on_slow_question and on_slow_question({ id = id, method = method, params = params, answer = reply, fail_with = refuse }) then return end
			return reply(on_question(method, params))
		end
		local number = type(id) == "number" and id or 0
		local done = open[number]
		if not done then return end
		open[number] = nil
		local failure = fields_of(fields.error)
		if failure then
			done(nil, { code = schema.number(failure.code) or 0, message = text_of(failure.message) or "", data = failure.data or NONE })
		elseif fields.result == nil then done(NONE)
		else done(fields.result) end
	end
	--: is_function(one, { Json }, {})
	return {
		ask = function(method, params, done)
			--: is(method, String)
			--: is(params, Fields)
			last = last + 1
			open[last] = done
			local id = last
			write({ id = id, method = method, params = { is = "object", fields = params } })
			return id
		end,
		note = function(method, params)
			--: is(method, String)
			--: is(params, Fields)
			write({ method = method, params = { is = "object", fields = params } })
		end,
		got = function(text)
			--: is(text, String)
			local message, why = json.read(text, DEEPEST)
			if message == nil then error(why or "not JSON", 0) end
			local list = schema.items(message)
			for _, each in ipairs(list or { message }) do one(each) end
		end,
		fail = function()
			local all = open
			open = {}
			for _, done in pairs(all) do done(nil, nil) end
		end,
		forget = function(id)
			--: is(id, Number)
			open[id] = nil
		end,
	}
end
--: is_function(M.peer, { Function({ String }, {}), Function({ String, Fields }, {}), Function({ String, Fields }, { Optional(Json) }), Optional(Function({ SlowQuestion }, { Boolean })) }, { Peer })

function M.lines(emit)
	--: is(emit, Function({ String }, {}))
	local parts = {}
	--: is(parts, List(String))
	return function(data)
		--: is(data, String)
		local at = 1
		while true do
			local stop = data:find("\n", at, true)
			if not stop then
				if at <= #data then parts[#parts + 1] = data:sub(at) end
				return
			end
			parts[#parts + 1] = data:sub(at, stop - 1)
			local line = table.concat(parts):gsub("\r$", "")
			parts, at = {}, stop + 1
			if line:find("%S") then emit(line) end
		end
	end
end

return M
