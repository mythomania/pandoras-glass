-- org.freedesktop.NetworkManager.Device.Ipvlan, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.NetworkManager.Device.Ipvlan.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.NetworkManager.Device.Ipvlan"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Parent = Optional(String),
--:     Vepa = Optional(Boolean),
--:     Mode = Optional(String),
--:     Private = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}

function read.Parent(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Parent", "o", calls.readers.o, options, done)
end

function read.Vepa(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Vepa", "b", calls.readers.b, options, done)
end

function read.Mode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Mode", "s", calls.readers.s, options, done)
end

function read.Private(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Private", "b", calls.readers.b, options, done)
end

local ROWS = {
	["Parent"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Parent = from:o()
	end },
	["Vepa"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Vepa = from:b()
	end },
	["Mode"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Mode = from:s()
	end },
	["Private"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Private = from:b()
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
		Parent = calls.newer(all.Parent, old.Parent),
		Vepa = calls.newer(all.Vepa, old.Vepa),
		Mode = calls.newer(all.Mode, old.Mode),
		Private = calls.newer(all.Private, old.Private)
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
