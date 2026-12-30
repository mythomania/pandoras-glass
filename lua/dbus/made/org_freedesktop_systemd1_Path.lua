-- org.freedesktop.systemd1.Path, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.systemd1.Path.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.systemd1.Path"

--: Struct_ss = { item1 = String, item2 = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Unit = Optional(String),
--:     Paths = Optional(List(Struct_ss)),
--:     MakeDirectory = Optional(Boolean),
--:     DirectoryMode = Optional(Number),
--:     Result = Optional(String),
--:     TriggerLimitIntervalUSec = Optional(wire.Integer64),
--:     TriggerLimitBurst = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}
local reading = {}

function reading.SssE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ss)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s() }
	--: is(struct, Struct_ss)
	return struct
end

function reading.aSssE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ss))
	local list = wire.items(from, 8, reading.SssE)
	--: is(list, List(Struct_ss))
	return list
end

function read.Unit(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Unit", "s", calls.readers.s, options, done)
end

function read.Paths(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_ss)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Paths", "a(ss)", reading.aSssE, options, done)
end

function read.MakeDirectory(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MakeDirectory", "b", calls.readers.b, options, done)
end

function read.DirectoryMode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DirectoryMode", "u", calls.readers.u, options, done)
end

function read.Result(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Result", "s", calls.readers.s, options, done)
end

function read.TriggerLimitIntervalUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TriggerLimitIntervalUSec", "t", calls.readers.t, options, done)
end

function read.TriggerLimitBurst(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TriggerLimitBurst", "u", calls.readers.u, options, done)
end

local ROWS = {
	["Unit"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Unit = from:s()
	end },
	["Paths"] = { signature = "a(ss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Paths = reading.aSssE(from)
	end },
	["MakeDirectory"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MakeDirectory = from:b()
	end },
	["DirectoryMode"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DirectoryMode = from:u()
	end },
	["Result"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Result = from:s()
	end },
	["TriggerLimitIntervalUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TriggerLimitIntervalUSec = from:t()
	end },
	["TriggerLimitBurst"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TriggerLimitBurst = from:u()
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
		Unit = calls.newer(all.Unit, old.Unit),
		Paths = calls.newer(all.Paths, old.Paths),
		MakeDirectory = calls.newer(all.MakeDirectory, old.MakeDirectory),
		DirectoryMode = calls.newer(all.DirectoryMode, old.DirectoryMode),
		Result = calls.newer(all.Result, old.Result),
		TriggerLimitIntervalUSec = calls.newer(all.TriggerLimitIntervalUSec, old.TriggerLimitIntervalUSec),
		TriggerLimitBurst = calls.newer(all.TriggerLimitBurst, old.TriggerLimitBurst)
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
