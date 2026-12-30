-- org.bluez.LEAdvertisingManager1, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.bluez.LEAdvertisingManager1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.bluez.LEAdvertisingManager1"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { ActiveInstances = Optional(Number),
--:     SupportedInstances = Optional(Number),
--:     SupportedIncludes = Optional(List(String)),
--:     SupportedSecondaryChannels = Optional(List(String)),
--:     SupportedFeatures = Optional(List(String)),
--:     SupportedCapabilities = Optional(Map(String, values.Variant)) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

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

function call.RegisterAdvertisement(object, advertisement, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(advertisement, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterAdvertisement", signature = "oa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(advertisement)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.UnregisterAdvertisement(object, service, options, done)
	--: is(object, services.ObjectProxy)
	--: is(service, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnregisterAdvertisement", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(service)
	end }, "", calls.read_empty_reply, done)
end

function read.ActiveInstances(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ActiveInstances", "y", calls.readers.y, options, done)
end

function read.SupportedInstances(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupportedInstances", "y", calls.readers.y, options, done)
end

function read.SupportedIncludes(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupportedIncludes", "as", reading.as, options, done)
end

function read.SupportedSecondaryChannels(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupportedSecondaryChannels", "as", reading.as, options, done)
end

function read.SupportedFeatures(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupportedFeatures", "as", reading.as, options, done)
end

function read.SupportedCapabilities(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(String, values.Variant)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupportedCapabilities", "a{sv}", reading.aDsvE, options, done)
end

local ROWS = {
	["ActiveInstances"] = { signature = "y", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ActiveInstances = from:y()
	end },
	["SupportedInstances"] = { signature = "y", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupportedInstances = from:y()
	end },
	["SupportedIncludes"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupportedIncludes = reading.as(from)
	end },
	["SupportedSecondaryChannels"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupportedSecondaryChannels = reading.as(from)
	end },
	["SupportedFeatures"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupportedFeatures = reading.as(from)
	end },
	["SupportedCapabilities"] = { signature = "a{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupportedCapabilities = reading.aDsvE(from)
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
		ActiveInstances = calls.newer(all.ActiveInstances, old.ActiveInstances),
		SupportedInstances = calls.newer(all.SupportedInstances, old.SupportedInstances),
		SupportedIncludes = calls.newer(all.SupportedIncludes, old.SupportedIncludes),
		SupportedSecondaryChannels = calls.newer(all.SupportedSecondaryChannels, old.SupportedSecondaryChannels),
		SupportedFeatures = calls.newer(all.SupportedFeatures, old.SupportedFeatures),
		SupportedCapabilities = calls.newer(all.SupportedCapabilities, old.SupportedCapabilities)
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
