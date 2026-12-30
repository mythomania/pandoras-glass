-- org.freedesktop.UDisks2.Drive, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.UDisks2.Drive.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.UDisks2.Drive"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Vendor = Optional(String),
--:     Model = Optional(String),
--:     Revision = Optional(String),
--:     Serial = Optional(String),
--:     WWN = Optional(String),
--:     Id = Optional(String),
--:     Configuration = Optional(Map(String, values.Variant)),
--:     Media = Optional(String),
--:     MediaCompatibility = Optional(List(String)),
--:     MediaRemovable = Optional(Boolean),
--:     MediaAvailable = Optional(Boolean),
--:     MediaChangeDetected = Optional(Boolean),
--:     Size = Optional(wire.Integer64),
--:     TimeDetected = Optional(wire.Integer64),
--:     TimeMediaDetected = Optional(wire.Integer64),
--:     Optical = Optional(Boolean),
--:     OpticalBlank = Optional(Boolean),
--:     OpticalNumTracks = Optional(Number),
--:     OpticalNumAudioTracks = Optional(Number),
--:     OpticalNumDataTracks = Optional(Number),
--:     OpticalNumSessions = Optional(Number),
--:     RotationRate = Optional(Number),
--:     ConnectionBus = Optional(String),
--:     Seat = Optional(String),
--:     Removable = Optional(Boolean),
--:     Ejectable = Optional(Boolean),
--:     SortKey = Optional(String),
--:     CanPowerOff = Optional(Boolean),
--:     SiblingId = Optional(String) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.Eject(object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Eject", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.SetConfiguration(object, value, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Map(String, values.Variant))
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetConfiguration", signature = "a{sv}a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, value)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.PowerOff(object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PowerOff", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function read.Vendor(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Vendor", "s", calls.readers.s, options, done)
end

function read.Model(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Model", "s", calls.readers.s, options, done)
end

function read.Revision(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Revision", "s", calls.readers.s, options, done)
end

function read.Serial(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Serial", "s", calls.readers.s, options, done)
end

function read.WWN(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WWN", "s", calls.readers.s, options, done)
end

function read.Id(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Id", "s", calls.readers.s, options, done)
end

function read.Configuration(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(String, values.Variant)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Configuration", "a{sv}", reading.aDsvE, options, done)
end

function read.Media(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Media", "s", calls.readers.s, options, done)
end

function read.MediaCompatibility(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MediaCompatibility", "as", reading.as, options, done)
end

function read.MediaRemovable(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MediaRemovable", "b", calls.readers.b, options, done)
end

function read.MediaAvailable(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MediaAvailable", "b", calls.readers.b, options, done)
end

function read.MediaChangeDetected(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MediaChangeDetected", "b", calls.readers.b, options, done)
end

function read.Size(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Size", "t", calls.readers.t, options, done)
end

function read.TimeDetected(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimeDetected", "t", calls.readers.t, options, done)
end

function read.TimeMediaDetected(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimeMediaDetected", "t", calls.readers.t, options, done)
end

function read.Optical(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Optical", "b", calls.readers.b, options, done)
end

function read.OpticalBlank(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OpticalBlank", "b", calls.readers.b, options, done)
end

function read.OpticalNumTracks(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OpticalNumTracks", "u", calls.readers.u, options, done)
end

function read.OpticalNumAudioTracks(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OpticalNumAudioTracks", "u", calls.readers.u, options, done)
end

function read.OpticalNumDataTracks(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OpticalNumDataTracks", "u", calls.readers.u, options, done)
end

function read.OpticalNumSessions(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OpticalNumSessions", "u", calls.readers.u, options, done)
end

function read.RotationRate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RotationRate", "i", calls.readers.i, options, done)
end

function read.ConnectionBus(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ConnectionBus", "s", calls.readers.s, options, done)
end

function read.Seat(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Seat", "s", calls.readers.s, options, done)
end

function read.Removable(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Removable", "b", calls.readers.b, options, done)
end

function read.Ejectable(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Ejectable", "b", calls.readers.b, options, done)
end

function read.SortKey(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SortKey", "s", calls.readers.s, options, done)
end

function read.CanPowerOff(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanPowerOff", "b", calls.readers.b, options, done)
end

function read.SiblingId(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SiblingId", "s", calls.readers.s, options, done)
end

local ROWS = {
	["Vendor"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Vendor = from:s()
	end },
	["Model"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Model = from:s()
	end },
	["Revision"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Revision = from:s()
	end },
	["Serial"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Serial = from:s()
	end },
	["WWN"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WWN = from:s()
	end },
	["Id"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Id = from:s()
	end },
	["Configuration"] = { signature = "a{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Configuration = reading.aDsvE(from)
	end },
	["Media"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Media = from:s()
	end },
	["MediaCompatibility"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MediaCompatibility = reading.as(from)
	end },
	["MediaRemovable"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MediaRemovable = from:b()
	end },
	["MediaAvailable"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MediaAvailable = from:b()
	end },
	["MediaChangeDetected"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MediaChangeDetected = from:b()
	end },
	["Size"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Size = from:t()
	end },
	["TimeDetected"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimeDetected = from:t()
	end },
	["TimeMediaDetected"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimeMediaDetected = from:t()
	end },
	["Optical"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Optical = from:b()
	end },
	["OpticalBlank"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OpticalBlank = from:b()
	end },
	["OpticalNumTracks"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OpticalNumTracks = from:u()
	end },
	["OpticalNumAudioTracks"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OpticalNumAudioTracks = from:u()
	end },
	["OpticalNumDataTracks"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OpticalNumDataTracks = from:u()
	end },
	["OpticalNumSessions"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OpticalNumSessions = from:u()
	end },
	["RotationRate"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RotationRate = from:i()
	end },
	["ConnectionBus"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ConnectionBus = from:s()
	end },
	["Seat"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Seat = from:s()
	end },
	["Removable"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Removable = from:b()
	end },
	["Ejectable"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Ejectable = from:b()
	end },
	["SortKey"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SortKey = from:s()
	end },
	["CanPowerOff"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanPowerOff = from:b()
	end },
	["SiblingId"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SiblingId = from:s()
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
		Vendor = calls.newer(all.Vendor, old.Vendor),
		Model = calls.newer(all.Model, old.Model),
		Revision = calls.newer(all.Revision, old.Revision),
		Serial = calls.newer(all.Serial, old.Serial),
		WWN = calls.newer(all.WWN, old.WWN),
		Id = calls.newer(all.Id, old.Id),
		Configuration = calls.newer(all.Configuration, old.Configuration),
		Media = calls.newer(all.Media, old.Media),
		MediaCompatibility = calls.newer(all.MediaCompatibility, old.MediaCompatibility),
		MediaRemovable = calls.newer(all.MediaRemovable, old.MediaRemovable),
		MediaAvailable = calls.newer(all.MediaAvailable, old.MediaAvailable),
		MediaChangeDetected = calls.newer(all.MediaChangeDetected, old.MediaChangeDetected),
		Size = calls.newer(all.Size, old.Size),
		TimeDetected = calls.newer(all.TimeDetected, old.TimeDetected),
		TimeMediaDetected = calls.newer(all.TimeMediaDetected, old.TimeMediaDetected),
		Optical = calls.newer(all.Optical, old.Optical),
		OpticalBlank = calls.newer(all.OpticalBlank, old.OpticalBlank),
		OpticalNumTracks = calls.newer(all.OpticalNumTracks, old.OpticalNumTracks),
		OpticalNumAudioTracks = calls.newer(all.OpticalNumAudioTracks, old.OpticalNumAudioTracks),
		OpticalNumDataTracks = calls.newer(all.OpticalNumDataTracks, old.OpticalNumDataTracks),
		OpticalNumSessions = calls.newer(all.OpticalNumSessions, old.OpticalNumSessions),
		RotationRate = calls.newer(all.RotationRate, old.RotationRate),
		ConnectionBus = calls.newer(all.ConnectionBus, old.ConnectionBus),
		Seat = calls.newer(all.Seat, old.Seat),
		Removable = calls.newer(all.Removable, old.Removable),
		Ejectable = calls.newer(all.Ejectable, old.Ejectable),
		SortKey = calls.newer(all.SortKey, old.SortKey),
		CanPowerOff = calls.newer(all.CanPowerOff, old.CanPowerOff),
		SiblingId = calls.newer(all.SiblingId, old.SiblingId)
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
