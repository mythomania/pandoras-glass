-- org.freedesktop.impl.portal.Usb, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.impl.portal.Usb.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.impl.portal.Usb"

--: Struct_saDsvEaDsvE = { item1 = String, item2 = Map(String, values.Variant), item3 = Map(String, values.Variant) }
--: AcquireDevicesAnswer = { response = Number, results = Map(String, values.Variant) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { version = Optional(Number) }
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

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function writing.SsaDsvEaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_saDsvEaDsvE)
	--: returns()
	to:struct()
	to:s(value.item1)
	writing.aDsvE(to, value.item2)
	writing.aDsvE(to, value.item3)
end

function writing.aSsaDsvEaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_saDsvEaDsvE))
	--: returns()
	wire.write_items(to, 8, value, writing.SsaDsvEaDsvEE)
end

function call.AcquireDevices(object, handle, parent_window, app_id, devices, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(parent_window, String)
	--: is(app_id, String)
	--: is(devices, List(Struct_saDsvEaDsvE))
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AcquireDevicesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AcquireDevices", signature = "ossa(sa{sv}a{sv})a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:s(parent_window)
		to:s(app_id)
		writing.aSsaDsvEaDsvEE(to, devices)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, AcquireDevicesAnswer)
		return all
	end, done)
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

return { call = call, read = read, NAME = NAME, follow = follow }
