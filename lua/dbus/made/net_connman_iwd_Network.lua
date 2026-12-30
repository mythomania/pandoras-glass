-- net.connman.iwd.Network, made by lua/dbus/from_descriptions/write.lua from data/dbus/net.connman.iwd.Network.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.live")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "net.connman.iwd.Network"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Name = Optional(String),
--:     Connected = Optional(Boolean),
--:     Device = Optional(String),
--:     Type = Optional(String),
--:     KnownNetwork = Optional(String),
--:     ExtendedServiceSet = Optional(List(String)) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}

function reading.ao(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.reading.o)
	--: is(list, List(String))
	return list
end

function call.Connect(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Connect", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.nothing, done)
end

function read.Name(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Name", "s", calls.reading.s, options, done)
end

function read.Connected(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Connected", "b", calls.reading.b, options, done)
end

function read.Device(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Device", "o", calls.reading.o, options, done)
end

function read.Type(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Type", "s", calls.reading.s, options, done)
end

function read.KnownNetwork(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "KnownNetwork", "o", calls.reading.o, options, done)
end

function read.ExtendedServiceSet(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExtendedServiceSet", "ao", reading.ao, options, done)
end

local ROWS = {
	["Name"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Name = from:s()
	end },
	["Connected"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Connected = from:b()
	end },
	["Device"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Device = from:o()
	end },
	["Type"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Type = from:s()
	end },
	["KnownNetwork"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.KnownNetwork = from:o()
	end },
	["ExtendedServiceSet"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExtendedServiceSet = reading.ao(from)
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
		Name = calls.newer(all.Name, old.Name),
		Connected = calls.newer(all.Connected, old.Connected),
		Device = calls.newer(all.Device, old.Device),
		Type = calls.newer(all.Type, old.Type),
		KnownNetwork = calls.newer(all.KnownNetwork, old.KnownNetwork),
		ExtendedServiceSet = calls.newer(all.ExtendedServiceSet, old.ExtendedServiceSet)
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
