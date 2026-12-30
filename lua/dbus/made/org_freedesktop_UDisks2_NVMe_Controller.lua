-- org.freedesktop.UDisks2.NVMe.Controller, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.UDisks2.NVMe.Controller.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.UDisks2.NVMe.Controller"

--: SmartGetAttributesAnswer = { attributes = Map(String, values.Variant) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { State = Optional(String),
--:     ControllerID = Optional(Number),
--:     SubsystemNQN = Optional(String),
--:     FGUID = Optional(String),
--:     NVMeRevision = Optional(String),
--:     UnallocatedCapacity = Optional(wire.Integer64),
--:     SmartUpdated = Optional(wire.Integer64),
--:     SmartCriticalWarning = Optional(List(String)),
--:     SmartPowerOnHours = Optional(wire.Integer64),
--:     SmartTemperature = Optional(Number),
--:     SmartSelftestStatus = Optional(String),
--:     SmartSelftestPercentRemaining = Optional(Number),
--:     SanitizeStatus = Optional(String),
--:     SanitizePercentRemaining = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.SmartUpdate(object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SmartUpdate", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.SmartGetAttributes(object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(SmartGetAttributesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SmartGetAttributes", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { attributes = reading.aDsvE(from) }
		--: is(all, SmartGetAttributesAnswer)
		return all
	end, done)
end

function call.SmartSelftestStart(object, type_, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(type_, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SmartSelftestStart", signature = "sa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(type_)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.SmartSelftestAbort(object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SmartSelftestAbort", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.SanitizeStart(object, action, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(action, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SanitizeStart", signature = "sa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(action)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function read.State(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "State", "s", calls.readers.s, options, done)
end

function read.ControllerID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ControllerID", "q", calls.readers.q, options, done)
end

function read.SubsystemNQN(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SubsystemNQN", "ay", calls.readers.ay, options, done)
end

function read.FGUID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FGUID", "s", calls.readers.s, options, done)
end

function read.NVMeRevision(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NVMeRevision", "s", calls.readers.s, options, done)
end

function read.UnallocatedCapacity(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UnallocatedCapacity", "t", calls.readers.t, options, done)
end

function read.SmartUpdated(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SmartUpdated", "t", calls.readers.t, options, done)
end

function read.SmartCriticalWarning(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SmartCriticalWarning", "as", reading.as, options, done)
end

function read.SmartPowerOnHours(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SmartPowerOnHours", "t", calls.readers.t, options, done)
end

function read.SmartTemperature(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SmartTemperature", "q", calls.readers.q, options, done)
end

function read.SmartSelftestStatus(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SmartSelftestStatus", "s", calls.readers.s, options, done)
end

function read.SmartSelftestPercentRemaining(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SmartSelftestPercentRemaining", "i", calls.readers.i, options, done)
end

function read.SanitizeStatus(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SanitizeStatus", "s", calls.readers.s, options, done)
end

function read.SanitizePercentRemaining(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SanitizePercentRemaining", "i", calls.readers.i, options, done)
end

local ROWS = {
	["State"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.State = from:s()
	end },
	["ControllerID"] = { signature = "q", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ControllerID = from:q()
	end },
	["SubsystemNQN"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SubsystemNQN = from:ay()
	end },
	["FGUID"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FGUID = from:s()
	end },
	["NVMeRevision"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NVMeRevision = from:s()
	end },
	["UnallocatedCapacity"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UnallocatedCapacity = from:t()
	end },
	["SmartUpdated"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SmartUpdated = from:t()
	end },
	["SmartCriticalWarning"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SmartCriticalWarning = reading.as(from)
	end },
	["SmartPowerOnHours"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SmartPowerOnHours = from:t()
	end },
	["SmartTemperature"] = { signature = "q", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SmartTemperature = from:q()
	end },
	["SmartSelftestStatus"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SmartSelftestStatus = from:s()
	end },
	["SmartSelftestPercentRemaining"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SmartSelftestPercentRemaining = from:i()
	end },
	["SanitizeStatus"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SanitizeStatus = from:s()
	end },
	["SanitizePercentRemaining"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SanitizePercentRemaining = from:i()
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
		State = calls.newer(all.State, old.State),
		ControllerID = calls.newer(all.ControllerID, old.ControllerID),
		SubsystemNQN = calls.newer(all.SubsystemNQN, old.SubsystemNQN),
		FGUID = calls.newer(all.FGUID, old.FGUID),
		NVMeRevision = calls.newer(all.NVMeRevision, old.NVMeRevision),
		UnallocatedCapacity = calls.newer(all.UnallocatedCapacity, old.UnallocatedCapacity),
		SmartUpdated = calls.newer(all.SmartUpdated, old.SmartUpdated),
		SmartCriticalWarning = calls.newer(all.SmartCriticalWarning, old.SmartCriticalWarning),
		SmartPowerOnHours = calls.newer(all.SmartPowerOnHours, old.SmartPowerOnHours),
		SmartTemperature = calls.newer(all.SmartTemperature, old.SmartTemperature),
		SmartSelftestStatus = calls.newer(all.SmartSelftestStatus, old.SmartSelftestStatus),
		SmartSelftestPercentRemaining = calls.newer(all.SmartSelftestPercentRemaining, old.SmartSelftestPercentRemaining),
		SanitizeStatus = calls.newer(all.SanitizeStatus, old.SanitizeStatus),
		SanitizePercentRemaining = calls.newer(all.SanitizePercentRemaining, old.SanitizePercentRemaining)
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
