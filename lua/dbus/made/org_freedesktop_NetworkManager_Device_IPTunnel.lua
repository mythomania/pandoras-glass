-- org.freedesktop.NetworkManager.Device.IPTunnel, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.NetworkManager.Device.IPTunnel.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.NetworkManager.Device.IPTunnel"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Mode = Optional(Number),
--:     Parent = Optional(String),
--:     Local = Optional(String),
--:     Remote = Optional(String),
--:     Ttl = Optional(Number),
--:     Tos = Optional(Number),
--:     PathMtuDiscovery = Optional(Boolean),
--:     InputKey = Optional(String),
--:     OutputKey = Optional(String),
--:     EncapsulationLimit = Optional(Number),
--:     FlowLabel = Optional(Number),
--:     FwMark = Optional(Number),
--:     Flags = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}

function read.Mode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Mode", "u", calls.readers.u, options, done)
end

function read.Parent(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Parent", "o", calls.readers.o, options, done)
end

function read.Local(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Local", "s", calls.readers.s, options, done)
end

function read.Remote(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Remote", "s", calls.readers.s, options, done)
end

function read.Ttl(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Ttl", "y", calls.readers.y, options, done)
end

function read.Tos(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Tos", "y", calls.readers.y, options, done)
end

function read.PathMtuDiscovery(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PathMtuDiscovery", "b", calls.readers.b, options, done)
end

function read.InputKey(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InputKey", "s", calls.readers.s, options, done)
end

function read.OutputKey(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OutputKey", "s", calls.readers.s, options, done)
end

function read.EncapsulationLimit(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EncapsulationLimit", "y", calls.readers.y, options, done)
end

function read.FlowLabel(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FlowLabel", "u", calls.readers.u, options, done)
end

function read.FwMark(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FwMark", "u", calls.readers.u, options, done)
end

function read.Flags(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Flags", "u", calls.readers.u, options, done)
end

local ROWS = {
	["Mode"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Mode = from:u()
	end },
	["Parent"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Parent = from:o()
	end },
	["Local"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Local = from:s()
	end },
	["Remote"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Remote = from:s()
	end },
	["Ttl"] = { signature = "y", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Ttl = from:y()
	end },
	["Tos"] = { signature = "y", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Tos = from:y()
	end },
	["PathMtuDiscovery"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PathMtuDiscovery = from:b()
	end },
	["InputKey"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InputKey = from:s()
	end },
	["OutputKey"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OutputKey = from:s()
	end },
	["EncapsulationLimit"] = { signature = "y", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EncapsulationLimit = from:y()
	end },
	["FlowLabel"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FlowLabel = from:u()
	end },
	["FwMark"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FwMark = from:u()
	end },
	["Flags"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Flags = from:u()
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
		Parent = calls.newer(all.Parent, old.Parent),
		Local = calls.newer(all.Local, old.Local),
		Remote = calls.newer(all.Remote, old.Remote),
		Ttl = calls.newer(all.Ttl, old.Ttl),
		Tos = calls.newer(all.Tos, old.Tos),
		PathMtuDiscovery = calls.newer(all.PathMtuDiscovery, old.PathMtuDiscovery),
		InputKey = calls.newer(all.InputKey, old.InputKey),
		OutputKey = calls.newer(all.OutputKey, old.OutputKey),
		EncapsulationLimit = calls.newer(all.EncapsulationLimit, old.EncapsulationLimit),
		FlowLabel = calls.newer(all.FlowLabel, old.FlowLabel),
		FwMark = calls.newer(all.FwMark, old.FwMark),
		Flags = calls.newer(all.Flags, old.Flags)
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
