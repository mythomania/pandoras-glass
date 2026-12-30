-- org.freedesktop.NetworkManager.Device.Macvlan, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.NetworkManager.Device.Macvlan.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.NetworkManager.Device.Macvlan"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Parent = Optional(String),
--:     Mode = Optional(String),
--:     NoPromisc = Optional(Boolean),
--:     Tap = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}

function read.Parent(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Parent", "o", calls.readers.o, options, done)
end

function read.Mode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Mode", "s", calls.readers.s, options, done)
end

function read.NoPromisc(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NoPromisc", "b", calls.readers.b, options, done)
end

function read.Tap(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Tap", "b", calls.readers.b, options, done)
end

local ROWS = {
	["Parent"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Parent = from:o()
	end },
	["Mode"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Mode = from:s()
	end },
	["NoPromisc"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NoPromisc = from:b()
	end },
	["Tap"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Tap = from:b()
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
		Mode = calls.newer(all.Mode, old.Mode),
		NoPromisc = calls.newer(all.NoPromisc, old.NoPromisc),
		Tap = calls.newer(all.Tap, old.Tap)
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
