-- org.freedesktop.ReserveDevice1, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.ReserveDevice1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.ReserveDevice1"

--: RequestReleaseAnswer = { result = Boolean }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Priority = Optional(Number),
--:     ApplicationName = Optional(String),
--:     ApplicationDeviceName = Optional(String) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}

function call.RequestRelease(object, priority, options, done)
	--: is(object, services.ObjectProxy)
	--: is(priority, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RequestReleaseAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RequestRelease", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(priority)
	end }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:b() }
		--: is(all, RequestReleaseAnswer)
		return all
	end, done)
end

function read.Priority(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Priority", "i", calls.readers.i, options, done)
end

function read.ApplicationName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ApplicationName", "s", calls.readers.s, options, done)
end

function read.ApplicationDeviceName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ApplicationDeviceName", "s", calls.readers.s, options, done)
end

local ROWS = {
	["Priority"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Priority = from:i()
	end },
	["ApplicationName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ApplicationName = from:s()
	end },
	["ApplicationDeviceName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ApplicationDeviceName = from:s()
	end },
}
--: is(ROWS, Map(String, Row))

local function read_onto(old, from)
	--: is(old, Properties)
	--: is(from, wire.Reader)
	--: returns(Properties)
	local all = {}
	--: is(all, Properties)
	calls.each_property(from, function(name, signature)
		local row = ROWS[name]
		if not row or row.signature ~= signature then return false end
		row.read(from, all)
		return true
	end)
	return {
		Priority = calls.newer(all.Priority, old.Priority),
		ApplicationName = calls.newer(all.ApplicationName, old.ApplicationName),
		ApplicationDeviceName = calls.newer(all.ApplicationDeviceName, old.ApplicationDeviceName)
	}
end

-- All of its properties, now and whenever some change (dbus.mirrored_objects).
local function follow(object, options, tell)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(tell, Function({ Optional(Properties), Optional(problems.Problem) }, {}))
	--: returns(live.MirrorSubscription)
	local none = {}
	--: is(none, Properties)
	return live.mirror_typed_properties(object, NAME, options, none, read_onto, tell)
end

return { call = call, read = read, NAME = NAME, follow = follow }
