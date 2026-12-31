-- A question to a service that answers with server-sent events (https://html.spec.whatwg.org/multipage/server-sent-events.html) with JSON in each, for the impls here.
--
--   events.ask(options, body, understand, told) -> a Running: tells Pieces in parts. options: { tools, reach, path, headers, silent_ms }: net.http's
--     understand(fields) -> a Heard: what an event says: { text, ending, trouble }, all nil if it's nothing of interest
--   events.get(options, path, told): tells the fields of a JSON answer
--   Both services say what is wrong as { error = { type, message } }.
local http = require("net.http")
local json = require("web.json")
local model = require("language_models.model")
local results = require("results")
local schema = require("net.json_schema")
local streams = require("net.streams")

local M = {}

--: local Running = results.Operation
--: local Fields = schema.Fields
--: Options = { tools = http.HttpClientDependencies, reach = streams.Connector, path = String, headers = List(http.HeaderField), silent_ms = Number }
--: Heard = { text = Optional(String), ending = Optional(OneOf("finished", "too long", "refused")), trouble = Optional(results.ErrorResult) }
--: local Told = results.ResultCallback(results.ListPage(model.Piece))

local function read(text)
	--: is(text, String)
	--: returns(Optional(Fields))
	local worked, value = pcall(function() return json.parse(text) end)
	if not worked then value = nil end
	return value ~= nil and schema.fields_from_json(value) or nil
end

function M.error_result_from_response(status, fields, headers)
	--: is(status, Number)
	--: is(fields, Optional(Fields))
	--: is(headers, Map(String, String))
	--: returns(results.ErrorResult)
	local problem = fields and schema.fields_from_json(fields.error)
	local why = problem and schema.text_from_json(problem.message) or ("it answered %d"):format(status)
	if status == 429 or status == 408 or status >= 500 then return { discriminator = "not now", error_message = why, retry_after_ms = http.retry_after_ms_from_headers(headers, 0) } end
	return results.failed(why)
end

function M.get_json(options, path, told)
	--: is(options, Options)
	--: is(path, String)
	--: is(told, results.ResultCallback(Fields))
	--: returns(Running)
	local steps, status, headers, parts = results.create_operation_sequence(), 0, {}, {}
	--: is(headers, Map(String, String)); is(parts, List(String))
	local stop = http.send_request(options.tools, options.reach, { method = "GET", target = path, headers = options.headers, body = "", idle_timeout_ms = options.silent_ms }, { on_head = function(head) status, headers = head.status, head.headers end, on_body_bytes = function(piece) parts[#parts + 1] = piece end,
		on_ended = function(ending)
			if ending.discriminator ~= "complete" then return told({ discriminator = "not now", error_message = ending.error_message }) end
			local fields = read(table.concat(parts))
			if status ~= 200 then return told(M.error_result_from_response(status, fields, headers)) end
			if fields then told(results.success(fields)) else told(results.failed("the answer can't be understood")) end
		end })
	steps.set_current_operation({ cancel = function()
		stop()
		options.tools.schedule(function() told({ discriminator = "stopped" }) end, options.tools.now_ms())
	end })
	return steps.operation
end

function M.ask(options, body, understand, told)
	--: is(options, Options)
	--: is(body, Fields)
	--: is(understand, Function({ Fields }, { Heard }))
	--: is(told, Told)
	--: returns(Running)
	local tools = options.tools
	-- Who waits for the next part, what came while nobody did, and how it ended.
	local waiting, pieces, over, headers, status, buffer, is_done = told, {}, nil, {}, 0, "", false
	--: is(waiting, Optional(Told)); is(pieces, List(model.Piece)); is(over, Optional(results.ErrorResult)); is(headers, Map(String, String))
	local running = nil
	--: is(running, Optional(Running))
	local function tell()
		--: returns()
		local own, trouble = waiting, over
		if not own then return end
		if #pieces == 0 and not is_done and not trouble then return end
		waiting = nil
		if #pieces == 0 and trouble then return own(trouble) end
		local some = pieces --: is(some, List(model.Piece))
		pieces = {}
		if is_done then return own(results.success_with_list_page(some, nil)) end
		own(results.success_with_list_page(some, function(told_more)
			waiting = told_more
			tools.schedule(tell, tools.now_ms())
			return { cancel = function()
				local going = running
				if going then going.cancel() end
			end }
		end))
	end
	local function hear(text)
		--: is(text, String)
		--: returns()
		local fields = read(text)
		if not fields or over or is_done then return end
		local heard = understand(fields)
		local more, ending = heard.text, heard.ending
		if more and more ~= "" then
			local last = pieces[#pieces]
			-- What nobody has taken yet is one piece.
			local own = { discriminator = "text", text = more } --: is(own, model.Piece)
			if last and last.discriminator == "text" then last.text = last.text .. more else pieces[#pieces + 1] = own end
		end
		if heard.trouble then over = heard.trouble end
		if ending then
			local own = { discriminator = "end", why = ending } --: is(own, model.Piece)
			pieces[#pieces + 1] = own
			is_done = true
		end
		tell()
	end
	local sent = { { "Content-Type", "application/json" }, { "Accept", "text/event-stream" } }
	--: is(sent, List(http.HeaderField))
	for _, one in ipairs(options.headers) do sent[#sent + 1] = one end
	local stop = http.send_request(tools, options.reach, { method = "POST", target = options.path, headers = sent, body = json.serialize({ discriminator = "object", fields = body }), idle_timeout_ms = options.silent_ms }, { on_head = function(head) status, headers = head.status, head.headers end, on_body_bytes = function(bytes)
		buffer = buffer .. bytes
		if status ~= 200 then return end
		while true do
			local line, rest = buffer:match("^([^\n]*)\n(.*)$")
			if not line or not rest then break end
			buffer = rest
			-- Each has its JSON in one line.
			local data = line:match("^data: ?(.-)\r?$")
			if data then hear(data) end
		end
	end, on_ended = function(ending)
		if is_done or over then return end
		if status ~= 0 and status ~= 200 and ending.discriminator == "complete" then over = M.error_result_from_response(status, read(buffer), headers) else over = { discriminator = "not now", error_message = ending.error_message ~= "" and ending.error_message or "the answer broke off" } end
		tell()
	end })
	local own = { cancel = function()
		if is_done or over then return end
		stop()
		over, pieces = { discriminator = "stopped" }, {}
		tools.schedule(tell, tools.now_ms())
	end } --: is(own, Running)
	running = own
	return own
end

return M
