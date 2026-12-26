-- A service that is asked with JSON-RPC over lines (net.rpc), as a net.service Connection.
--
--   rpc_connection.connect(tools, reach, about, options) -> a Connection. It's opened when something is called, and again after it was lost. options:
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
		if own then options.lost(why) end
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
			local made = rpc.peer(function(text) own:send(text .. "\n") end, options.hear, options.answer, options.answer_slowly)
			push = rpc.lines(function(line)
				--: is(line, String)
				if link == own then made.got(line) end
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
