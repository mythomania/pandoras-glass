-- org.freedesktop.NetworkManager.Device.WireGuard, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.NetworkManager.Device.WireGuard.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.NetworkManager.Device.WireGuard"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { PublicKey = Optional(String),
--:     ListenPort = Optional(Number),
--:     FwMark = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}

function read.PublicKey(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PublicKey", "ay", calls.readers.ay, options, done)
end

function read.ListenPort(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ListenPort", "q", calls.readers.q, options, done)
end

function read.FwMark(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FwMark", "u", calls.readers.u, options, done)
end

local ROWS = {
	["PublicKey"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PublicKey = from:ay()
	end },
	["ListenPort"] = { signature = "q", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ListenPort = from:q()
	end },
	["FwMark"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FwMark = from:u()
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
		PublicKey = calls.newer(all.PublicKey, old.PublicKey),
		ListenPort = calls.newer(all.ListenPort, old.ListenPort),
		FwMark = calls.newer(all.FwMark, old.FwMark)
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
