-- org.freedesktop.portal.Usb, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.portal.Usb.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.portal.Usb"

--: CreateSessionAnswer = { session_handle = String }
--: Struct_saDsvE = { item1 = String, item2 = Map(String, values.Variant) }
--: EnumerateDevicesAnswer = { devices = List(Struct_saDsvE) }
--: AcquireDevicesAnswer = { handle = String }
--: FinishAcquireDevicesAnswer = { results = List(Struct_saDsvE), finished = Boolean }
--: Struct_ssaDsvE = { item1 = String, item2 = String, item3 = Map(String, values.Variant) }
--: DeviceEventsSignal = { session_handle = String, events = List(Struct_ssaDsvE) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { version = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}
local writing = {}

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function reading.SsaDsvEE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_saDsvE)
	from:struct()
	local struct = { item1 = from:s(), item2 = reading.aDsvE(from) }
	--: is(struct, Struct_saDsvE)
	return struct
end

function reading.aSsaDsvEE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_saDsvE))
	local list = wire.items(from, 8, reading.SsaDsvEE)
	--: is(list, List(Struct_saDsvE))
	return list
end

function reading.SssaDsvEE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ssaDsvE)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = reading.aDsvE(from) }
	--: is(struct, Struct_ssaDsvE)
	return struct
end

function reading.aSssaDsvEE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ssaDsvE))
	local list = wire.items(from, 8, reading.SssaDsvEE)
	--: is(list, List(Struct_ssaDsvE))
	return list
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function writing.SsaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_saDsvE)
	--: returns()
	to:struct()
	to:s(value.item1)
	writing.aDsvE(to, value.item2)
end

function writing.aSsaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_saDsvE))
	--: returns()
	wire.write_items(to, 8, value, writing.SsaDsvEE)
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function call.CreateSession(object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CreateSessionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreateSession", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { session_handle = from:o() }
		--: is(all, CreateSessionAnswer)
		return all
	end, done)
end

function call.EnumerateDevices(object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(EnumerateDevicesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EnumerateDevices", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "a(sa{sv})", function(from)
		--: is(from, wire.Reader)
		local all = { devices = reading.aSsaDsvEE(from) }
		--: is(all, EnumerateDevicesAnswer)
		return all
	end, done)
end

function call.AcquireDevices(object, parent_window, devices, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(parent_window, String)
	--: is(devices, List(Struct_saDsvE))
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AcquireDevicesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AcquireDevices", signature = "sa(sa{sv})a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(parent_window)
		writing.aSsaDsvEE(to, devices)
		writing.aDsvE(to, options_)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { handle = from:o() }
		--: is(all, AcquireDevicesAnswer)
		return all
	end, done)
end

function call.FinishAcquireDevices(object, handle, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(FinishAcquireDevicesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "FinishAcquireDevices", signature = "oa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		writing.aDsvE(to, options_)
	end }, "a(sa{sv})b", function(from)
		--: is(from, wire.Reader)
		local all = { results = reading.aSsaDsvEE(from), finished = from:b() }
		--: is(all, FinishAcquireDevicesAnswer)
		return all
	end, done)
end

function call.ReleaseDevices(object, devices, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(devices, List(String))
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReleaseDevices", signature = "asa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, devices)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function hear.DeviceEvents(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(DeviceEventsSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "DeviceEvents", "oa(ssa{sv})", function(from)
		--: is(from, wire.Reader)
		local all = { session_handle = from:o(), events = reading.aSssaDsvEE(from) }
		--: is(all, DeviceEventsSignal)
		return all
	end, heard)
end

function read.version(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "version", "u", calls.readers.u, options, done)
end

local ROWS = {
	["version"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.version = from:u()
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
		version = calls.newer(all.version, old.version)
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
