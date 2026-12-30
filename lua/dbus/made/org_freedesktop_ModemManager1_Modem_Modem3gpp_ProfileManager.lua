-- org.freedesktop.ModemManager1.Modem.Modem3gpp.ProfileManager, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.ModemManager1.Modem.Modem3gpp.ProfileManager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.ModemManager1.Modem.Modem3gpp.ProfileManager"

--: ListAnswer = { profiles = List(Map(String, values.Variant)) }
--: SetAnswer = { stored_properties = Map(String, values.Variant) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { IndexField = Optional(String) }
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

function reading.aaDsvE(from)
	--: is(from, wire.Reader)
	--: returns(List(Map(String, values.Variant)))
	local list = wire.items(from, 4, reading.aDsvE)
	--: is(list, List(Map(String, values.Variant)))
	return list
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.List(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "List", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "aa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { profiles = reading.aaDsvE(from) }
		--: is(all, ListAnswer)
		return all
	end, done)
end

function call.Set(object, requested_properties, options, done)
	--: is(object, services.ObjectProxy)
	--: is(requested_properties, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(SetAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Set", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, requested_properties)
	end }, "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { stored_properties = reading.aDsvE(from) }
		--: is(all, SetAnswer)
		return all
	end, done)
end

function call.Delete(object, properties, options, done)
	--: is(object, services.ObjectProxy)
	--: is(properties, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Delete", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, properties)
	end }, "", calls.read_empty_reply, done)
end

function hear.Updated(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Updated", "", calls.read_empty_reply, heard)
end

function read.IndexField(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IndexField", "s", calls.readers.s, options, done)
end

local ROWS = {
	["IndexField"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IndexField = from:s()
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
		IndexField = calls.newer(all.IndexField, old.IndexField)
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
