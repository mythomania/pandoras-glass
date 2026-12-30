-- org.freedesktop.UDisks2.NVMe.Namespace, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.freedesktop.UDisks2.NVMe.Namespace.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.live")
local problems = require("dbus.problems")
local services = require("dbus.service")
local values = require("dbus.values")
local wire = require("dbus.wire")

local NAME = "org.freedesktop.UDisks2.NVMe.Namespace"

--: Struct_qqy = { item1 = Number, item2 = Number, item3 = Number }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { NSID = Optional(Number),
--:     NGUID = Optional(String),
--:     EUI64 = Optional(String),
--:     UUID = Optional(String),
--:     WWN = Optional(String),
--:     LBAFormats = Optional(List(Struct_qqy)),
--:     FormattedLBASize = Optional(Struct_qqy),
--:     NamespaceSize = Optional(wire.Whole),
--:     NamespaceCapacity = Optional(wire.Whole),
--:     NamespaceUtilization = Optional(wire.Whole),
--:     FormatPercentRemaining = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.SqqyE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_qqy)
	from:struct()
	local struct = { item1 = from:q(), item2 = from:q(), item3 = from:y() }
	--: is(struct, Struct_qqy)
	return struct
end

function reading.aSqqyE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_qqy))
	local list = wire.items(from, 8, reading.SqqyE)
	--: is(list, List(Struct_qqy))
	return list
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.FormatNamespace(object, options_, options, done)
	--: is(object, services.Object)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "FormatNamespace", signature = "a{sv}", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "", calls.nothing, done)
end

function read.NSID(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NSID", "u", calls.reading.u, options, done)
end

function read.NGUID(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NGUID", "s", calls.reading.s, options, done)
end

function read.EUI64(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EUI64", "s", calls.reading.s, options, done)
end

function read.UUID(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UUID", "s", calls.reading.s, options, done)
end

function read.WWN(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WWN", "s", calls.reading.s, options, done)
end

function read.LBAFormats(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_qqy)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LBAFormats", "a(qqy)", reading.aSqqyE, options, done)
end

function read.FormattedLBASize(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Struct_qqy), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FormattedLBASize", "(qqy)", reading.SqqyE, options, done)
end

function read.NamespaceSize(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NamespaceSize", "t", calls.reading.t, options, done)
end

function read.NamespaceCapacity(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NamespaceCapacity", "t", calls.reading.t, options, done)
end

function read.NamespaceUtilization(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NamespaceUtilization", "t", calls.reading.t, options, done)
end

function read.FormatPercentRemaining(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FormatPercentRemaining", "i", calls.reading.i, options, done)
end

local ROWS = {
	["NSID"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NSID = from:u()
	end },
	["NGUID"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NGUID = from:s()
	end },
	["EUI64"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EUI64 = from:s()
	end },
	["UUID"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UUID = from:s()
	end },
	["WWN"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WWN = from:s()
	end },
	["LBAFormats"] = { signature = "a(qqy)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LBAFormats = reading.aSqqyE(from)
	end },
	["FormattedLBASize"] = { signature = "(qqy)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FormattedLBASize = reading.SqqyE(from)
	end },
	["NamespaceSize"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NamespaceSize = from:t()
	end },
	["NamespaceCapacity"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NamespaceCapacity = from:t()
	end },
	["NamespaceUtilization"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NamespaceUtilization = from:t()
	end },
	["FormatPercentRemaining"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FormatPercentRemaining = from:i()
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
		NSID = calls.newer(all.NSID, old.NSID),
		NGUID = calls.newer(all.NGUID, old.NGUID),
		EUI64 = calls.newer(all.EUI64, old.EUI64),
		UUID = calls.newer(all.UUID, old.UUID),
		WWN = calls.newer(all.WWN, old.WWN),
		LBAFormats = calls.newer(all.LBAFormats, old.LBAFormats),
		FormattedLBASize = calls.newer(all.FormattedLBASize, old.FormattedLBASize),
		NamespaceSize = calls.newer(all.NamespaceSize, old.NamespaceSize),
		NamespaceCapacity = calls.newer(all.NamespaceCapacity, old.NamespaceCapacity),
		NamespaceUtilization = calls.newer(all.NamespaceUtilization, old.NamespaceUtilization),
		FormatPercentRemaining = calls.newer(all.FormatPercentRemaining, old.FormatPercentRemaining)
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
