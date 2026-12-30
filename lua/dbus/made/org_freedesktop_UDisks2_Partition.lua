-- org.freedesktop.UDisks2.Partition, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.freedesktop.UDisks2.Partition.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.live")
local problems = require("dbus.problems")
local services = require("dbus.service")
local values = require("dbus.values")
local wire = require("dbus.wire")

local NAME = "org.freedesktop.UDisks2.Partition"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Number = Optional(Number),
--:     Type = Optional(String),
--:     Flags = Optional(wire.Whole),
--:     Offset = Optional(wire.Whole),
--:     Size = Optional(wire.Whole),
--:     Name = Optional(String),
--:     UUID = Optional(String),
--:     Table = Optional(String),
--:     IsContainer = Optional(Boolean),
--:     IsContained = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local writing = {}

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.SetType(object, type_, options_, options, done)
	--: is(object, services.Object)
	--: is(type_, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetType", signature = "sa{sv}", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(type_)
		writing.aDsvE(to, options_)
	end }, "", calls.nothing, done)
end

function call.SetName(object, name, options_, options, done)
	--: is(object, services.Object)
	--: is(name, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetName", signature = "sa{sv}", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		writing.aDsvE(to, options_)
	end }, "", calls.nothing, done)
end

function call.SetUUID(object, uuid, options_, options, done)
	--: is(object, services.Object)
	--: is(uuid, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetUUID", signature = "sa{sv}", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(uuid)
		writing.aDsvE(to, options_)
	end }, "", calls.nothing, done)
end

function call.SetFlags(object, flags, options_, options, done)
	--: is(object, services.Object)
	--: is(flags, wire.Whole)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetFlags", signature = "ta{sv}", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(flags)
		writing.aDsvE(to, options_)
	end }, "", calls.nothing, done)
end

function call.Resize(object, size, options_, options, done)
	--: is(object, services.Object)
	--: is(size, wire.Whole)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Resize", signature = "ta{sv}", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(size)
		writing.aDsvE(to, options_)
	end }, "", calls.nothing, done)
end

function call.Delete(object, options_, options, done)
	--: is(object, services.Object)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Delete", signature = "a{sv}", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "", calls.nothing, done)
end

function read.Number(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Number", "u", calls.reading.u, options, done)
end

function read.Type(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Type", "s", calls.reading.s, options, done)
end

function read.Flags(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Flags", "t", calls.reading.t, options, done)
end

function read.Offset(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Offset", "t", calls.reading.t, options, done)
end

function read.Size(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Size", "t", calls.reading.t, options, done)
end

function read.Name(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Name", "s", calls.reading.s, options, done)
end

function read.UUID(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UUID", "s", calls.reading.s, options, done)
end

function read.Table(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Table", "o", calls.reading.o, options, done)
end

function read.IsContainer(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IsContainer", "b", calls.reading.b, options, done)
end

function read.IsContained(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IsContained", "b", calls.reading.b, options, done)
end

local ROWS = {
	["Number"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Number = from:u()
	end },
	["Type"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Type = from:s()
	end },
	["Flags"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Flags = from:t()
	end },
	["Offset"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Offset = from:t()
	end },
	["Size"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Size = from:t()
	end },
	["Name"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Name = from:s()
	end },
	["UUID"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UUID = from:s()
	end },
	["Table"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Table = from:o()
	end },
	["IsContainer"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IsContainer = from:b()
	end },
	["IsContained"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IsContained = from:b()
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
		Number = calls.newer(all.Number, old.Number),
		Type = calls.newer(all.Type, old.Type),
		Flags = calls.newer(all.Flags, old.Flags),
		Offset = calls.newer(all.Offset, old.Offset),
		Size = calls.newer(all.Size, old.Size),
		Name = calls.newer(all.Name, old.Name),
		UUID = calls.newer(all.UUID, old.UUID),
		Table = calls.newer(all.Table, old.Table),
		IsContainer = calls.newer(all.IsContainer, old.IsContainer),
		IsContained = calls.newer(all.IsContained, old.IsContained)
	}
end

-- All of its properties, now and whenever some change (dbus.live).
local function follow(object, options, tell)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(tell, Function({ Optional(Properties), Optional(problems.Problem) }, {}))
	--: returns(live.Live)
	local none = {}
	--: is(none, Properties)
	return live.kept(object, NAME, options, none, read_onto, tell)
end

return { call = call, read = read, NAME = NAME, follow = follow }
