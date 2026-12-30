-- org.freedesktop.NetworkManager.Device.Hsr, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.NetworkManager.Device.Hsr.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.NetworkManager.Device.Hsr"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Port1 = Optional(String),
--:     Port2 = Optional(String),
--:     SupervisionAddress = Optional(String),
--:     MulticastSpec = Optional(Number),
--:     Prp = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}

function read.Port1(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Port1", "o", calls.readers.o, options, done)
end

function read.Port2(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Port2", "o", calls.readers.o, options, done)
end

function read.SupervisionAddress(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupervisionAddress", "s", calls.readers.s, options, done)
end

function read.MulticastSpec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MulticastSpec", "y", calls.readers.y, options, done)
end

function read.Prp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Prp", "b", calls.readers.b, options, done)
end

local ROWS = {
	["Port1"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Port1 = from:o()
	end },
	["Port2"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Port2 = from:o()
	end },
	["SupervisionAddress"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupervisionAddress = from:s()
	end },
	["MulticastSpec"] = { signature = "y", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MulticastSpec = from:y()
	end },
	["Prp"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Prp = from:b()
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
		Port1 = calls.newer(all.Port1, old.Port1),
		Port2 = calls.newer(all.Port2, old.Port2),
		SupervisionAddress = calls.newer(all.SupervisionAddress, old.SupervisionAddress),
		MulticastSpec = calls.newer(all.MulticastSpec, old.MulticastSpec),
		Prp = calls.newer(all.Prp, old.Prp)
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
