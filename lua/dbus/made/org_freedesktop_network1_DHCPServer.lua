-- org.freedesktop.network1.DHCPServer, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.freedesktop.network1.DHCPServer.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.live")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "org.freedesktop.network1.DHCPServer"

--: Struct_uayayayayt = { item1 = Number, item2 = String, item3 = String, item4 = String, item5 = String, item6 = wire.Whole }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Leases = Optional(List(Struct_uayayayayt)),
--:     PoolSize = Optional(Number),
--:     PoolOffset = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}
local reading = {}

function reading.SuayayayaytE(from)
	--: is(from, wire.Reader)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:ay(), item3 = from:ay(), item4 = from:ay(), item5 = from:ay(), item6 = from:t() }
	--: is(struct, Struct_uayayayayt)
	return struct
end
--: is_function(reading.SuayayayaytE, { wire.Reader }, { Struct_uayayayayt })

function reading.aSuayayayaytE(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 8, reading.SuayayayaytE)
	--: is(list, List(Struct_uayayayayt))
	return list
end
--: is_function(reading.aSuayayayaytE, { wire.Reader }, { List(Struct_uayayayayt) })

function read.Leases(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_uayayayayt)), Optional(problems.Problem) }, {}))
	return calls.read(object, NAME, "Leases", "a(uayayayayt)", reading.aSuayayayaytE, options, done)
end

function read.PoolSize(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	return calls.read(object, NAME, "PoolSize", "u", calls.reading.u, options, done)
end

function read.PoolOffset(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	return calls.read(object, NAME, "PoolOffset", "u", calls.reading.u, options, done)
end

local ROWS = {
	["Leases"] = { signature = "a(uayayayayt)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Leases = reading.aSuayayayaytE(from)
	end },
	["PoolSize"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PoolSize = from:u()
	end },
	["PoolOffset"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PoolOffset = from:u()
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
		Leases = calls.newer(all.Leases, old.Leases),
		PoolSize = calls.newer(all.PoolSize, old.PoolSize),
		PoolOffset = calls.newer(all.PoolOffset, old.PoolOffset)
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
