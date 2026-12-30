-- org.freedesktop.systemd1.Timer, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.systemd1.Timer.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.systemd1.Timer"

--: Struct_stt = { item1 = String, item2 = wire.Integer64, item3 = wire.Integer64 }
--: Struct_sst = { item1 = String, item2 = String, item3 = wire.Integer64 }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Unit = Optional(String),
--:     TimersMonotonic = Optional(List(Struct_stt)),
--:     TimersCalendar = Optional(List(Struct_sst)),
--:     OnClockChange = Optional(Boolean),
--:     OnTimezoneChange = Optional(Boolean),
--:     NextElapseUSecRealtime = Optional(wire.Integer64),
--:     NextElapseUSecMonotonic = Optional(wire.Integer64),
--:     LastTriggerUSec = Optional(wire.Integer64),
--:     LastTriggerUSecMonotonic = Optional(wire.Integer64),
--:     Result = Optional(String),
--:     AccuracyUSec = Optional(wire.Integer64),
--:     RandomizedDelayUSec = Optional(wire.Integer64),
--:     RandomizedOffsetUSec = Optional(wire.Integer64),
--:     FixedRandomDelay = Optional(Boolean),
--:     Persistent = Optional(Boolean),
--:     WakeSystem = Optional(Boolean),
--:     RemainAfterElapse = Optional(Boolean),
--:     DeferReactivation = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}
local reading = {}

function reading.SsttE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_stt)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:t(), item3 = from:t() }
	--: is(struct, Struct_stt)
	return struct
end

function reading.aSsttE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_stt))
	local list = wire.items(from, 8, reading.SsttE)
	--: is(list, List(Struct_stt))
	return list
end

function reading.SsstE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sst)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:t() }
	--: is(struct, Struct_sst)
	return struct
end

function reading.aSsstE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_sst))
	local list = wire.items(from, 8, reading.SsstE)
	--: is(list, List(Struct_sst))
	return list
end

function read.Unit(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Unit", "s", calls.readers.s, options, done)
end

function read.TimersMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_stt)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimersMonotonic", "a(stt)", reading.aSsttE, options, done)
end

function read.TimersCalendar(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sst)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimersCalendar", "a(sst)", reading.aSsstE, options, done)
end

function read.OnClockChange(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OnClockChange", "b", calls.readers.b, options, done)
end

function read.OnTimezoneChange(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OnTimezoneChange", "b", calls.readers.b, options, done)
end

function read.NextElapseUSecRealtime(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NextElapseUSecRealtime", "t", calls.readers.t, options, done)
end

function read.NextElapseUSecMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NextElapseUSecMonotonic", "t", calls.readers.t, options, done)
end

function read.LastTriggerUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LastTriggerUSec", "t", calls.readers.t, options, done)
end

function read.LastTriggerUSecMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LastTriggerUSecMonotonic", "t", calls.readers.t, options, done)
end

function read.Result(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Result", "s", calls.readers.s, options, done)
end

function read.AccuracyUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AccuracyUSec", "t", calls.readers.t, options, done)
end

function read.RandomizedDelayUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RandomizedDelayUSec", "t", calls.readers.t, options, done)
end

function read.RandomizedOffsetUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RandomizedOffsetUSec", "t", calls.readers.t, options, done)
end

function read.FixedRandomDelay(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FixedRandomDelay", "b", calls.readers.b, options, done)
end

function read.Persistent(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Persistent", "b", calls.readers.b, options, done)
end

function read.WakeSystem(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WakeSystem", "b", calls.readers.b, options, done)
end

function read.RemainAfterElapse(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RemainAfterElapse", "b", calls.readers.b, options, done)
end

function read.DeferReactivation(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DeferReactivation", "b", calls.readers.b, options, done)
end

local ROWS = {
	["Unit"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Unit = from:s()
	end },
	["TimersMonotonic"] = { signature = "a(stt)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimersMonotonic = reading.aSsttE(from)
	end },
	["TimersCalendar"] = { signature = "a(sst)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimersCalendar = reading.aSsstE(from)
	end },
	["OnClockChange"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OnClockChange = from:b()
	end },
	["OnTimezoneChange"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OnTimezoneChange = from:b()
	end },
	["NextElapseUSecRealtime"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NextElapseUSecRealtime = from:t()
	end },
	["NextElapseUSecMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NextElapseUSecMonotonic = from:t()
	end },
	["LastTriggerUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LastTriggerUSec = from:t()
	end },
	["LastTriggerUSecMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LastTriggerUSecMonotonic = from:t()
	end },
	["Result"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Result = from:s()
	end },
	["AccuracyUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AccuracyUSec = from:t()
	end },
	["RandomizedDelayUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RandomizedDelayUSec = from:t()
	end },
	["RandomizedOffsetUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RandomizedOffsetUSec = from:t()
	end },
	["FixedRandomDelay"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FixedRandomDelay = from:b()
	end },
	["Persistent"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Persistent = from:b()
	end },
	["WakeSystem"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WakeSystem = from:b()
	end },
	["RemainAfterElapse"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RemainAfterElapse = from:b()
	end },
	["DeferReactivation"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DeferReactivation = from:b()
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
		TimersMonotonic = calls.newer(all.TimersMonotonic, old.TimersMonotonic),
		TimersCalendar = calls.newer(all.TimersCalendar, old.TimersCalendar),
		OnClockChange = calls.newer(all.OnClockChange, old.OnClockChange),
		OnTimezoneChange = calls.newer(all.OnTimezoneChange, old.OnTimezoneChange),
		NextElapseUSecRealtime = calls.newer(all.NextElapseUSecRealtime, old.NextElapseUSecRealtime),
		NextElapseUSecMonotonic = calls.newer(all.NextElapseUSecMonotonic, old.NextElapseUSecMonotonic),
		LastTriggerUSec = calls.newer(all.LastTriggerUSec, old.LastTriggerUSec),
		LastTriggerUSecMonotonic = calls.newer(all.LastTriggerUSecMonotonic, old.LastTriggerUSecMonotonic),
		Result = calls.newer(all.Result, old.Result),
		AccuracyUSec = calls.newer(all.AccuracyUSec, old.AccuracyUSec),
		RandomizedDelayUSec = calls.newer(all.RandomizedDelayUSec, old.RandomizedDelayUSec),
		RandomizedOffsetUSec = calls.newer(all.RandomizedOffsetUSec, old.RandomizedOffsetUSec),
		FixedRandomDelay = calls.newer(all.FixedRandomDelay, old.FixedRandomDelay),
		Persistent = calls.newer(all.Persistent, old.Persistent),
		WakeSystem = calls.newer(all.WakeSystem, old.WakeSystem),
		RemainAfterElapse = calls.newer(all.RemainAfterElapse, old.RemainAfterElapse),
		DeferReactivation = calls.newer(all.DeferReactivation, old.DeferReactivation)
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
