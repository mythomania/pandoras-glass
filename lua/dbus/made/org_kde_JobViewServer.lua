-- org.kde.JobViewServer, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.kde.JobViewServer.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.kde.JobViewServer"

--: requestViewAnswer = { trackerPath = String }

local call = {}

function call.requestView(object, appName, appIconName, capabilities, options, done)
	--: is(object, services.ObjectProxy)
	--: is(appName, String)
	--: is(appIconName, String)
	--: is(capabilities, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(requestViewAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "requestView", signature = "ssi", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(appName)
		to:s(appIconName)
		to:i(capabilities)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { trackerPath = from:o() }
		--: is(all, requestViewAnswer)
		return all
	end, done)
end

return { call = call, NAME = NAME }
