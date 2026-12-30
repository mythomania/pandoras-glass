-- org.freedesktop.NetworkManager.Device.Tun, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.NetworkManager.Device.Tun.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.NetworkManager.Device.Tun"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Owner = Optional(wire.Integer64),
--:     Group = Optional(wire.Integer64),
--:     Mode = Optional(String),
--:     NoPi = Optional(Boolean),
--:     VnetHdr = Optional(Boolean),
--:     MultiQueue = Optional(Boolean),
--:     HwAddress = Optional(String) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}

function read.Owner(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Owner", "x", calls.readers.x, options, done)
end

function read.Group(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Group", "x", calls.readers.x, options, done)
end

function read.Mode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Mode", "s", calls.readers.s, options, done)
end

function read.NoPi(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NoPi", "b", calls.readers.b, options, done)
end

function read.VnetHdr(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "VnetHdr", "b", calls.readers.b, options, done)
end

function read.MultiQueue(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MultiQueue", "b", calls.readers.b, options, done)
end

function read.HwAddress(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HwAddress", "s", calls.readers.s, options, done)
end

local ROWS = {
	["Owner"] = { signature = "x", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Owner = from:x()
	end },
	["Group"] = { signature = "x", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Group = from:x()
	end },
	["Mode"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Mode = from:s()
	end },
	["NoPi"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NoPi = from:b()
	end },
	["VnetHdr"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.VnetHdr = from:b()
	end },
	["MultiQueue"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MultiQueue = from:b()
	end },
	["HwAddress"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HwAddress = from:s()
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
		Owner = calls.newer(all.Owner, old.Owner),
		Group = calls.newer(all.Group, old.Group),
		Mode = calls.newer(all.Mode, old.Mode),
		NoPi = calls.newer(all.NoPi, old.NoPi),
		VnetHdr = calls.newer(all.VnetHdr, old.VnetHdr),
		MultiQueue = calls.newer(all.MultiQueue, old.MultiQueue),
		HwAddress = calls.newer(all.HwAddress, old.HwAddress)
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
