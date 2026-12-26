-- butlerd: itch.io's butler as a service for programs, which keeps and runs the games of somebody's itch.io (https://docs.itch.zone/butlerd). JSON-RPC over TCP, as its
-- own description has it (data/net/butlerd.json).
--
--   butlerd.read(document) -> a Service (net.service), with what a program asks of it. document: Json
--   butlerd.connect(tools, reach, about, options) -> a Connection. reach: the address that it says when it starts. options: { secret, answer, hear }
--     secret: what it says besides, without which it answers nobody
--     answer(name, arguments) -> the value, or nil: what it asks in between, such as whether a license is accepted
--     hear(name, arguments): what it says in between
--     All calls go over one stream, so what is asked and said in between isn't told to belong to one of them.
local json = require("web.json")
local rpc = require("net.rpc")
local schema = require("net.schema")
local services = require("net.service")
local streams = require("net.streams")
local types = require("net.types")

local M = {}

--: local Json = json.Json
--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}) }
--: Options = { secret = String, answer = Function({ String, schema.Fields }, { Optional(Json) }), hear = Function({ String, schema.Fields }, {}) }

local SIMPLE = { string = { is = "text" }, number = { is = "number", is_whole = false }, boolean = { is = "boolean" }, any = { is = "anything", why = "" }, RFCDate = { is = "text", format = "date-time" },
	-- Named in it, but not described.
	Cursor = { is = "text" } }
--: is(SIMPLE, Map(String, types.Type))

local function type_of(text)
	--: is(text, String)
	local inner = text:match("^(.*)%[%]$")
	if inner then return { is = "list", of = type_of(inner) } end
	local value = text:match("^{ %[key: string%]: (.*) }$")
	if value then return { is = "record", fields = {}, others = type_of(value) } end
	return SIMPLE[text] or { is = "named", name = text }
end
--: is_function(type_of, { String }, { types.Type })

-- is_asked: what is missing in what it says is "" or 0, and left out by some of its versions.
local function record_of(value, is_asked)
	--: is(value, Optional(Json))
	--: is(is_asked, Boolean)
	local own = schema.fields(value)
	local all = {}
	--: is(all, List(types.Field))
	for _, one in ipairs(own and schema.items(own.fields) or {}) do
		local field = schema.fields(one)
		local name, kind = field and schema.text(field.name), field and schema.text(field.type)
		if field and name and kind then all[#all + 1] = { name = name, type = type_of(kind), is_required = is_asked and field.optional ~= true } end
	end
	return { is = "record", fields = all, others = { is = "anything", why = "" } }
end
--: is_function(record_of, { Optional(Json), Boolean }, { types.Record })

function M.read(document)
	--: is(document, Json)
	local all = schema.fields(document)
	if not all then error("this isn't butlerd's description", 0) end
	local names, operations = {}, {}
	--: is(names, types.Names); is(operations, List(services.Operation))
	for _, one in ipairs(schema.items(all.structTypes) or {}) do
		local own = schema.fields(one)
		local name = own and schema.text(own.name)
		if name then names[name] = record_of(one, false) end
	end
	for _, one in ipairs(schema.items(all.enumTypes) or {}) do
		local own = schema.fields(one)
		local name = own and schema.text(own.name)
		local is_number = false
		for _, each in ipairs(own and schema.items(own.values) or {}) do
			local value = schema.fields(each)
			if value and type(value.value) == "number" then is_number = true end
		end
		-- Which values there are grows with each version.
		if name then names[name] = is_number and { is = "number", is_whole = true } or { is = "text" } end
	end
	for _, one in ipairs(schema.items(all.requests) or {}) do
		local own = schema.fields(one)
		local name = own and schema.text(own.method)
		if own and name and own.caller == "client" then
			operations[#operations + 1] = { name = name, about = schema.text(own.doc) or "", takes = record_of(own.params, true), gives = record_of(own.result, false), effect = name:find("^Fetch%.") and "none" or "each", is_in_parts = false, is_old = false }
		end
	end
	return { name = "butlerd", about = "", operations = operations, names = names, gaps = {} }
end
--: is_function(M.read, { Json }, { services.Service })

function M.connect(tools, reach, about, options)
	--: is(tools, Tools)
	--: is(reach, streams.Reach)
	--: is(about, services.Service)
	--: is(options, Options)
	local link, peer, is_ready, waiting, cancel = nil, nil, false, {}, nil
	--: is(link, Optional(streams.Link)); is(peer, Optional(rpc.Peer)); is(waiting, Map(Number, Function({ Optional(rpc.Peer), String }, {}))); is(cancel, Optional(Function({}, {})))
	local count, is_closed = 0, false

	local function lose(why)
		--: is(why, String)
		local own, gone, some = link, peer, waiting
		link, peer, is_ready, waiting, cancel = nil, nil, false, {}, nil
		if own then own:close() end
		if gone then gone.fail() end
		for _, one in pairs(some) do one(nil, why) end
	end
	--: is_function(lose, { String }, {})
	local function open()
		if link or cancel then return end
		cancel = reach.open(function(stream, why)
			cancel = nil
			if not stream then return lose(why or "it can't be reached") end
			local push = nil
			--: is(push, Optional(Function({ String }, {})))
			local own = streams.link(stream, { got = function(bytes)
				local take = push
				if not take then return end
				local _, problem = attempt(function()
					take(bytes)
					return true
				end)
				if problem then lose("it said what isn't JSON-RPC") end
			end, ended = lose })
			local made = rpc.peer(function(text) own:send(text .. "\n") end, options.hear, options.answer)
			push = rpc.lines(function(line)
				--: is(line, String)
				if link == own then made.got(line) end
			end)
			link, peer = own, made
			made.ask("Meta.Authenticate", { secret = options.secret }, function(_, failure)
				if failure then return lose("it doesn't take the secret") end
				if link ~= own then return end
				is_ready = true
				local some = waiting
				waiting = {}
				for _, one in pairs(some) do one(made, "") end
			end)
		end)
	end
	--: is_function(open, {}, {})
	return { about = about, call = function(name, arguments, hearing)
		local id, is_over, was_sent, asked = count + 1, false, false, nil
		--: is(asked, Optional(Number))
		count = id
		local function ended(outcome)
			--: is(outcome, services.Outcome)
			if is_over then return end
			is_over = true
			waiting[id] = nil
			hearing.ended(outcome)
		end
		--: is_function(ended, { services.Outcome }, {})
		local problems = services.checked(about, name, arguments)
		if problems or is_closed then
			tools.wake(function() ended(problems and { is = "wrong", problems = problems } or { is = "not now", why = "the connection was closed" }) end, tools.now_ms())
		else
			local function send(own, why)
				--: is(own, Optional(rpc.Peer))
				--: is(why, String)
				if is_over then return end
				if not own then return ended({ is = "not now", why = why }) end
				was_sent = true
				asked = own.ask(name, arguments, function(value, failure)
					if failure then ended({ is = "refused", code = ("%d"):format(failure.code), why = failure.message, value = failure.data })
					elseif value ~= nil then ended({ is = "answer", value = value, notes = {} })
					else ended({ is = "unclear", why = "the connection broke off" }) end
				end)
			end
			--: is_function(send, { Optional(rpc.Peer), String }, {})
			local own = peer
			if own and is_ready then send(own, "") else
				waiting[id] = send
				tools.wake(open, tools.now_ms())
			end
		end
		return { stop = function()
			local own, number = peer, asked
			if own and number then own.forget(number) end
			ended({ is = "stopped", was_sent = was_sent })
		end }
	end, close = function()
		is_closed = true
		local stop = cancel
		if stop then stop() end
		lose("the connection was closed")
	end }
end
--: is_function(M.connect, { Tools, streams.Reach, services.Service, Options }, { services.Connection })

return M
