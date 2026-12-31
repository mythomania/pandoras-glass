-- A service that is asked with JSON-RPC over lines (net.rpc), as a net.service Connection.
--
--   rpc_connection.connect(tools, reach, service_description, options) -> a Connection. It's opened when something is called, and again after it was lost. options:
--     begin(peer, done): says who one is. done(why): nil: it can be used; else why not
--     answer(name, arguments) -> the value, or nil: what it asks in between
--     answer_slowly: net.rpc's on_slow_question, or nil
--     hear(name, arguments): what it says in between
--     lost(why): it was open and isn't any more, also after close
--     All calls go over one stream, so what is asked and said in between isn't told to belong to one of them.
local json = require("web.json")
local rpc = require("net.rpc")
local schema = require("net.schema")
local services = require("net.service")
local streams = require("net.streams")

local M = {}

--: local Json = json.Json
--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}) }
--: Begin = Function({ rpc.Peer, Function({ Optional(String) }, {}) }, {})
--: Options = { begin = Begin, answer = Function({ String, schema.Fields }, { Optional(Json) }), answer_slowly = Optional(Function({ rpc.SlowQuestion }, { Boolean })), hear = Function({ String, schema.Fields }, {}), lost = Function({ String }, {}) }

function M.connect(tools, reach, service_description, options)
	--: is(tools, Tools)
	--: is(reach, streams.Connector)
	--: is(service_description, services.Service)
	--: is(options, Options)
	--: returns(services.Connection)
	local link, peer, is_ready, waiting, cancel = nil, nil, false, {}, nil
	--: is(link, Optional(streams.Link)); is(peer, Optional(rpc.Peer)); is(waiting, Map(Number, Function({ Optional(rpc.Peer), String }, {}))); is(cancel, Optional(Function({}, {})))
	local count, is_closed = 0, false

	local function lose(why)
		--: is(why, String)
		--: returns()
		local own, gone, some = link, peer, waiting
		link, peer, is_ready, waiting, cancel = nil, nil, false, {}, nil
		if own then own:close() end
		if gone then gone.fail() end
		for _, one in pairs(some) do one(nil, why) end
		if own then options.lost(why) end
	end
	local function open()
		--: returns()
		if link or cancel then return end
		cancel = reach.open(function(stream, why)
			cancel = nil
			if not stream then return lose(why or "it can't be reached") end
			local push = nil
			--: is(push, Optional(Function({ String }, {})))
			local own = streams.create_link(stream, { on_data = function(bytes)
				local take = push
				if not take then return end
				if not pcall(function() take(bytes) end) then lose("it said what isn't JSON-RPC") end
			end, on_ended = lose })
			local made = rpc.peer(function(text) own:send(text .. "\n") end, options.hear, options.answer, options.answer_slowly)
			push = rpc.lines(function(line)
				--: is(line, String)
				if link == own then made.handle_message(line) end
			end)
			link, peer = own, made
			options.begin(made, function(problem)
				if link ~= own then return end
				if problem then return lose(problem) end
				is_ready = true
				local some = waiting
				waiting = {}
				for _, one in pairs(some) do one(made, "") end
			end)
		end)
	end
	return { service_description = service_description, call = function(name, arguments, hearing)
		local id, is_over, was_sent, asked = count + 1, false, false, nil
		--: is(asked, Optional(Number))
		count = id
		local function ended(outcome)
			--: is(outcome, services.CallOutcome)
			--: returns()
			if is_over then return end
			is_over = true
			waiting[id] = nil
			hearing.on_ended(outcome)
		end
		local problems = services.check_arguments(service_description, name, arguments)
		if problems or is_closed then
			tools.wake(function() ended(problems and { discriminator = "wrong", problems = problems } or { discriminator = "not now", error_message = "the connection was closed" }) end, tools.now_ms())
		else
			local function send(own, why)
				--: is(own, Optional(rpc.Peer))
				--: is(why, String)
				--: returns()
				if is_over then return end
				if not own then return ended({ discriminator = "not now", error_message = why }) end
				was_sent = true
				asked = own.ask(name, arguments, function(value, failure)
					if failure then ended({ discriminator = "refused", code = ("%d"):format(failure.code), error_message = failure.message, value = failure.data })
					elseif value ~= nil then ended({ discriminator = "answer", value = value, notes = {} })
					else ended({ discriminator = "unclear", error_message = "the connection broke off" }) end
				end)
			end
			local own = peer
			if own and is_ready then send(own, "") else
				waiting[id] = send
				tools.wake(open, tools.now_ms())
			end
		end
		return { cancel = function()
			local own, number = peer, asked
			if own and number then own.forget(number) end
			ended({ discriminator = "stopped", was_sent = was_sent })
		end }
	end, close = function()
		is_closed = true
		local stop = cancel
		if stop then stop() end
		lose("the connection was closed")
	end }
end

return M
