-- org.freedesktop.UPower, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.UPower.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.UPower"

--: EnumerateDevicesAnswer = { devices = List(String) }
--: EnumerateKbdBacklightsAnswer = { KbdBacklight = List(String) }
--: GetDisplayDeviceAnswer = { device = String }
--: GetCriticalActionAnswer = { action = String }
--: DeviceAddedSignal = { device = String }
--: DeviceRemovedSignal = { device = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { DaemonVersion = Optional(String),
--:     OnBattery = Optional(Boolean),
--:     LidIsClosed = Optional(Boolean),
--:     LidIsPresent = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}

function reading.ao(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.o)
	--: is(list, List(String))
	return list
end

function call.EnumerateDevices(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(EnumerateDevicesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EnumerateDevices", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ao", function(from)
		--: is(from, wire.Reader)
		local all = { devices = reading.ao(from) }
		--: is(all, EnumerateDevicesAnswer)
		return all
	end, done)
end

function call.EnumerateKbdBacklights(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(EnumerateKbdBacklightsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EnumerateKbdBacklights", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ao", function(from)
		--: is(from, wire.Reader)
		local all = { KbdBacklight = reading.ao(from) }
		--: is(all, EnumerateKbdBacklightsAnswer)
		return all
	end, done)
end

function call.GetDisplayDevice(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetDisplayDeviceAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetDisplayDevice", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { device = from:o() }
		--: is(all, GetDisplayDeviceAnswer)
		return all
	end, done)
end

function call.GetCriticalAction(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetCriticalActionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetCriticalAction", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { action = from:s() }
		--: is(all, GetCriticalActionAnswer)
		return all
	end, done)
end

function hear.DeviceAdded(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(DeviceAddedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "DeviceAdded", "o", function(from)
		--: is(from, wire.Reader)
		local all = { device = from:o() }
		--: is(all, DeviceAddedSignal)
		return all
	end, heard)
end

function hear.DeviceRemoved(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(DeviceRemovedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "DeviceRemoved", "o", function(from)
		--: is(from, wire.Reader)
		local all = { device = from:o() }
		--: is(all, DeviceRemovedSignal)
		return all
	end, heard)
end

function read.DaemonVersion(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DaemonVersion", "s", calls.readers.s, options, done)
end

function read.OnBattery(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OnBattery", "b", calls.readers.b, options, done)
end

function read.LidIsClosed(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LidIsClosed", "b", calls.readers.b, options, done)
end

function read.LidIsPresent(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LidIsPresent", "b", calls.readers.b, options, done)
end

local ROWS = {
	["DaemonVersion"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DaemonVersion = from:s()
	end },
	["OnBattery"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OnBattery = from:b()
	end },
	["LidIsClosed"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LidIsClosed = from:b()
	end },
	["LidIsPresent"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LidIsPresent = from:b()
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
		DaemonVersion = calls.newer(all.DaemonVersion, old.DaemonVersion),
		OnBattery = calls.newer(all.OnBattery, old.OnBattery),
		LidIsClosed = calls.newer(all.LidIsClosed, old.LidIsClosed),
		LidIsPresent = calls.newer(all.LidIsPresent, old.LidIsPresent)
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

return { call = call, read = read, hear = hear, NAME = NAME, follow = follow }
