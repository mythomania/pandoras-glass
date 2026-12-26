-- What every connection looks like, whatever is behind it: what can be asked, and what becomes of it. A Connection is all that
-- is needed to use a service, and it reaches that service alone. Whoever should do less with it gets what service.only gives.
--
--   Connection:
--     about: a Service, the description: what can be called, with types. Another table takes its place when that changes over there,
--       which a Happening "changed" of "operations" tells
--     call(name, arguments, hearing) -> a Call at once; everything else arrives through hearing, while the program waits for
--       something. arguments: by name, as the operation's `takes` has them
--     follow(hear) -> stop(), or nil if the service has no way to say by itself that something happened. hear(Happening)
--     close(): ends what is open for it, if it keeps something open. Nothing can be called afterwards
--   Hearing: ended(Outcome) is called exactly once, and never before call has returned. part(value): a piece of the answer that is
--     already there, if the operation is one with is_in_parts. progress(done, all): bytes or whatever the service counts; all: nil if
--     nobody knows
--   Outcome.is:
--     "answer": value; notes: where it differs from the description; more: the arguments that give what follows, if this was a part
--     "refused": the other side got it and said no, or that it failed. code: its own word for it; value: all that it said
--     "not now": nothing was done, but it can be tried again as it is. after_ms: when the other side wants that, if it said so
--     "unclear": it may have been done or not, as the connection ended before the answer. Only what is harmless twice can just be
--       tried again (Operation.effect)
--     "broken": an answer that isn't one by the rules of the protocol
--     "wrong": the arguments don't fit, so nothing was sent
--     "stopped": by Call.stop. was_sent: then it can still have been done
--   Happening.is: "there" and "away": the connection itself, which comes back by itself, after again_ms if it's known. "changed": what,
--     with value: all that was said of it
--   Operation.effect: "none": only looks. "once": as good once as many times. "each": every call does something. "unknown"
--
--   service.only(connection, names) -> a Connection with these operations alone
--   service.operation(service, name) -> an Operation, or nil
--   service.checked(service, name, arguments) -> what is wrong with a call, or nil
local json = require("web.json")
local results = require("results")
local schema = require("net.schema")
local types = require("net.types")

local M = {}

--: local Json = json.Json
--: Arguments = Map(String, Json)
--: Operation = { name = String, about = String, takes = types.Record, gives = types.Type, effect = OneOf("none", "once", "each", "unknown"), is_in_parts = Boolean, is_old = Boolean }
-- gaps: what couldn't be understood of the description, or is missing in it.
--: local Gap = schema.Gap
--: Service = { name = String, about = String, operations = List(Operation), names = types.Names, gaps = List(Gap) }
--: Answer = { is = "answer", value = Json, notes = List(String), more = Optional(Arguments) }
--: Refused = { is = "refused", code = String, why = String, value = Json }
--: NotNow = { is = "not now", why = String, after_ms = Optional(Number) }
--: Unclear = { is = "unclear", why = String }
--: Broken = { is = "broken", why = String }
--: Wrong = { is = "wrong", problems = List(String) }
--: Stopped = { is = "stopped", was_sent = Boolean }
--: Outcome = OneOf(Answer, Refused, NotNow, Unclear, Broken, Wrong, Stopped)
--: Hearing = { ended = Function({ Outcome }, {}), part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
-- follow_progress: never there, as `progress` of Hearing tells it. So that a Call is a Running.
--: Call = { stop = Function({}, {}), follow_progress = Optional(Function({ results.HearProgress }, {})) }
--: There = { is = "there" }
--: Away = { is = "away", why = String, again_ms = Optional(Number) }
--: Changed = { is = "changed", what = String, value = Json }
--: Happening = OneOf(There, Away, Changed)
--: Follow = Function({ Function({ Happening }, {}) }, { Function({}, {}) })
--: Connection = { about = Service, call = Function({ String, Arguments, Hearing }, { Call }), follow = Optional(Follow), close = Optional(Function({}, {})) }

function M.operation(service, name)
	--: is(service, Service)
	--: is(name, String)
	for _, each in ipairs(service.operations) do
		if each.name == name then return each end
	end
	return nil
end
--: is_function(M.operation, { Service, String }, { Optional(Operation) })

function M.checked(service, name, arguments)
	--: is(service, Service)
	--: is(name, String)
	--: is(arguments, Arguments)
	local operation = M.operation(service, name)
	if not operation then return { "there is no " .. name } end
	local problems = types.check({ is = "object", fields = arguments }, operation.takes, service.names)
	return #problems > 0 and problems or nil
end
--: is_function(M.checked, { Service, String, Arguments }, { Optional(List(String)) })

function M.only(connection, names)
	--: is(connection, Connection)
	--: is(names, List(String))
	local whole = connection.about
	local allowed, operations = {}, {}
	--: is(allowed, Set(String))
	--: is(operations, List(Operation))
	for _, name in ipairs(names) do
		local operation = M.operation(whole, name)
		if not operation then error("there is no " .. name) end
		allowed[name] = true
		operations[#operations + 1] = operation
	end
	return {
		about = { name = whole.name, about = whole.about, operations = operations, names = whole.names, gaps = whole.gaps },
		call = function(name, arguments, hearing)
			if not allowed[name] then error("this connection doesn't have " .. name) end
			return connection.call(name, arguments, hearing)
		end,
	}
end
--: is_function(M.only, { Connection, List(String) }, { Connection })

return M
