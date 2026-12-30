-- org.freedesktop.NetworkManager.DnsManager, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.NetworkManager.DnsManager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.NetworkManager.DnsManager"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Mode = Optional(String),
--:     RcManager = Optional(String),
--:     Configuration = Optional(List(Map(String, values.Variant))) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}
local reading = {}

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

function read.Mode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Mode", "s", calls.readers.s, options, done)
end

function read.RcManager(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RcManager", "s", calls.readers.s, options, done)
end

function read.Configuration(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Map(String, values.Variant))), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Configuration", "aa{sv}", reading.aaDsvE, options, done)
end

local ROWS = {
	["Mode"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Mode = from:s()
	end },
	["RcManager"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RcManager = from:s()
	end },
	["Configuration"] = { signature = "aa{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Configuration = reading.aaDsvE(from)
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
		Mode = calls.newer(all.Mode, old.Mode),
		RcManager = calls.newer(all.RcManager, old.RcManager),
		Configuration = calls.newer(all.Configuration, old.Configuration)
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

return { read = read, NAME = NAME, follow = follow }
