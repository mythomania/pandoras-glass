-- org.freedesktop.resolve1.DnsDelegate, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.freedesktop.resolve1.DnsDelegate.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: DNS CurrentDNSServer Domains DefaultRoute
local calls = require("dbus.calls")
local live = require("dbus.live")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "org.freedesktop.resolve1.DnsDelegate"

--: Struct_iiayqs = { item1 = Number, item2 = Number, item3 = String, item4 = Number, item5 = String }
--: Struct_sb = { item1 = String, item2 = Boolean }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { DNS = Optional(List(Struct_iiayqs)),
--:     CurrentDNSServer = Optional(Struct_iiayqs),
--:     Domains = Optional(List(Struct_sb)),
--:     DefaultRoute = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}
local reading = {}

function reading.SiiayqsE(from)
	--: is(from, wire.Reader)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:i(), item3 = from:ay(), item4 = from:q(), item5 = from:s() }
	--: is(struct, Struct_iiayqs)
	return struct
end
--: is_function(reading.SiiayqsE, { wire.Reader }, { Struct_iiayqs })

function reading.aSiiayqsE(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 8, reading.SiiayqsE)
	--: is(list, List(Struct_iiayqs))
	return list
end
--: is_function(reading.aSiiayqsE, { wire.Reader }, { List(Struct_iiayqs) })

function reading.SsbE(from)
	--: is(from, wire.Reader)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:b() }
	--: is(struct, Struct_sb)
	return struct
end
--: is_function(reading.SsbE, { wire.Reader }, { Struct_sb })

function reading.aSsbE(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 8, reading.SsbE)
	--: is(list, List(Struct_sb))
	return list
end
--: is_function(reading.aSsbE, { wire.Reader }, { List(Struct_sb) })

function read.DNS(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_iiayqs)), Optional(problems.Problem) }, {}))
	return calls.read(object, NAME, "DNS", "a(iiayqs)", reading.aSiiayqsE, options, done)
end

function read.CurrentDNSServer(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Struct_iiayqs), Optional(problems.Problem) }, {}))
	return calls.read(object, NAME, "CurrentDNSServer", "(iiayqs)", reading.SiiayqsE, options, done)
end

function read.Domains(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_sb)), Optional(problems.Problem) }, {}))
	return calls.read(object, NAME, "Domains", "a(sb)", reading.aSsbE, options, done)
end

function read.DefaultRoute(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	return calls.read(object, NAME, "DefaultRoute", "b", calls.reading.b, options, done)
end

local ROWS = {
	["DNS"] = { signature = "a(iiayqs)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DNS = reading.aSiiayqsE(from)
	end },
	["CurrentDNSServer"] = { signature = "(iiayqs)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CurrentDNSServer = reading.SiiayqsE(from)
	end },
	["Domains"] = { signature = "a(sb)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Domains = reading.aSsbE(from)
	end },
	["DefaultRoute"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultRoute = from:b()
	end },
}
--: is(ROWS, Map(String, Row))

local function read_onto(old, from)
	--: is(old, Properties)
	--: is(from, wire.Reader)
	local all = {}
	--: is(all, Properties)
	calls.each_property(from, function(name, signature)
		local row = ROWS[name]
		if not row or row.signature ~= signature then return false end
		row.read(from, all)
		return true
	end)
	return {
		DNS = calls.newer(all.DNS, old.DNS),
		CurrentDNSServer = calls.newer(all.CurrentDNSServer, old.CurrentDNSServer),
		Domains = calls.newer(all.Domains, old.Domains),
		DefaultRoute = calls.newer(all.DefaultRoute, old.DefaultRoute)
	}
end
--: is_function(read_onto, { Properties, wire.Reader }, { Properties })

-- All of its properties, now and whenever some change (dbus.live).
local function follow(object, options, tell)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(tell, Function({ Optional(Properties), Optional(problems.Problem) }, {}))
	local none = {}
	--: is(none, Properties)
	return live.kept(object, NAME, options, none, read_onto, tell)
end

return { read = read, NAME = NAME, follow = follow }
