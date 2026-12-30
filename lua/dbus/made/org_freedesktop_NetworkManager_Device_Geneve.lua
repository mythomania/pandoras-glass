-- org.freedesktop.NetworkManager.Device.Geneve, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.freedesktop.NetworkManager.Device.Geneve.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.live")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "org.freedesktop.NetworkManager.Device.Geneve"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Id = Optional(Number),
--:     Remote = Optional(String),
--:     Tos = Optional(Number),
--:     Ttl = Optional(Number),
--:     Df = Optional(Number),
--:     DstPort = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}

function read.Id(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Id", "u", calls.reading.u, options, done)
end

function read.Remote(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Remote", "s", calls.reading.s, options, done)
end

function read.Tos(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Tos", "y", calls.reading.y, options, done)
end

function read.Ttl(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Ttl", "i", calls.reading.i, options, done)
end

function read.Df(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Df", "y", calls.reading.y, options, done)
end

function read.DstPort(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DstPort", "q", calls.reading.q, options, done)
end

local ROWS = {
	["Id"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Id = from:u()
	end },
	["Remote"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Remote = from:s()
	end },
	["Tos"] = { signature = "y", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Tos = from:y()
	end },
	["Ttl"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Ttl = from:i()
	end },
	["Df"] = { signature = "y", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Df = from:y()
	end },
	["DstPort"] = { signature = "q", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DstPort = from:q()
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
		Id = calls.newer(all.Id, old.Id),
		Remote = calls.newer(all.Remote, old.Remote),
		Tos = calls.newer(all.Tos, old.Tos),
		Ttl = calls.newer(all.Ttl, old.Ttl),
		Df = calls.newer(all.Df, old.Df),
		DstPort = calls.newer(all.DstPort, old.DstPort)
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

return { read = read, NAME = NAME, follow = follow }
