-- org.kde.BalooWatcherApplication, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.kde.BalooWatcherApplication.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.kde.BalooWatcherApplication"

local call = {}
local writing = {}

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function call.renamedFiles(object, from_, to_, listFiles, options, done)
	--: is(object, services.ObjectProxy)
	--: is(from_, String)
	--: is(to_, String)
	--: is(listFiles, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "renamedFiles", signature = "ssas", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(from_)
		to:s(to_)
		writing.as(to, listFiles)
	end }, "", calls.read_empty_reply, done)
end

return { call = call, NAME = NAME }
