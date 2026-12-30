-- org.freedesktop.GeoClue2.Location, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.GeoClue2.Location.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.GeoClue2.Location"

--: Struct_tt = { item1 = wire.Integer64, item2 = wire.Integer64 }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Latitude = Optional(Number),
--:     Longitude = Optional(Number),
--:     Accuracy = Optional(Number),
--:     Altitude = Optional(Number),
--:     Speed = Optional(Number),
--:     Heading = Optional(Number),
--:     Description = Optional(String),
--:     Timestamp = Optional(Struct_tt) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}
local reading = {}

function reading.SttE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_tt)
	from:struct()
	local struct = { item1 = from:t(), item2 = from:t() }
	--: is(struct, Struct_tt)
	return struct
end

function read.Latitude(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Latitude", "d", calls.readers.d, options, done)
end

function read.Longitude(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Longitude", "d", calls.readers.d, options, done)
end

function read.Accuracy(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Accuracy", "d", calls.readers.d, options, done)
end

function read.Altitude(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Altitude", "d", calls.readers.d, options, done)
end

function read.Speed(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Speed", "d", calls.readers.d, options, done)
end

function read.Heading(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Heading", "d", calls.readers.d, options, done)
end

function read.Description(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Description", "s", calls.readers.s, options, done)
end

function read.Timestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_tt), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Timestamp", "(tt)", reading.SttE, options, done)
end

local ROWS = {
	["Latitude"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Latitude = from:d()
	end },
	["Longitude"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Longitude = from:d()
	end },
	["Accuracy"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Accuracy = from:d()
	end },
	["Altitude"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Altitude = from:d()
	end },
	["Speed"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Speed = from:d()
	end },
	["Heading"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Heading = from:d()
	end },
	["Description"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Description = from:s()
	end },
	["Timestamp"] = { signature = "(tt)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Timestamp = reading.SttE(from)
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
		Latitude = calls.newer(all.Latitude, old.Latitude),
		Longitude = calls.newer(all.Longitude, old.Longitude),
		Accuracy = calls.newer(all.Accuracy, old.Accuracy),
		Altitude = calls.newer(all.Altitude, old.Altitude),
		Speed = calls.newer(all.Speed, old.Speed),
		Heading = calls.newer(all.Heading, old.Heading),
		Description = calls.newer(all.Description, old.Description),
		Timestamp = calls.newer(all.Timestamp, old.Timestamp)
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
