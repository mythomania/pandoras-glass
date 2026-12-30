-- org.freedesktop.NetworkManager.IP4Config, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.NetworkManager.IP4Config.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.NetworkManager.IP4Config"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Addresses = Optional(List(List(Number))),
--:     AddressData = Optional(List(Map(String, values.Variant))),
--:     Gateway = Optional(String),
--:     Routes = Optional(List(List(Number))),
--:     RouteData = Optional(List(Map(String, values.Variant))),
--:     Nameservers = Optional(List(Number)),
--:     NameserverData = Optional(List(Map(String, values.Variant))),
--:     Domains = Optional(List(String)),
--:     Searches = Optional(List(String)),
--:     DnsOptions = Optional(List(String)),
--:     DnsPriority = Optional(Number),
--:     WinsServers = Optional(List(Number)),
--:     WinsServerData = Optional(List(String)) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}
local reading = {}

function reading.au(from)
	--: is(from, wire.Reader)
	--: returns(List(Number))
	local list = wire.items(from, 4, calls.readers.u)
	--: is(list, List(Number))
	return list
end

function reading.aau(from)
	--: is(from, wire.Reader)
	--: returns(List(List(Number)))
	local list = wire.items(from, 4, reading.au)
	--: is(list, List(List(Number)))
	return list
end

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function reading.aaDsvE(from)
	--: is(from, wire.Reader)
	--: returns(List(Map(String, values.Variant)))
	local list = wire.items(from, 4, reading.aDsvE)
	--: is(list, List(Map(String, values.Variant)))
	return list
end

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function read.Addresses(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(List(Number))), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Addresses", "aau", reading.aau, options, done)
end

function read.AddressData(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Map(String, values.Variant))), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AddressData", "aa{sv}", reading.aaDsvE, options, done)
end

function read.Gateway(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Gateway", "s", calls.readers.s, options, done)
end

function read.Routes(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(List(Number))), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Routes", "aau", reading.aau, options, done)
end

function read.RouteData(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Map(String, values.Variant))), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RouteData", "aa{sv}", reading.aaDsvE, options, done)
end

function read.Nameservers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Number)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Nameservers", "au", reading.au, options, done)
end

function read.NameserverData(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Map(String, values.Variant))), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NameserverData", "aa{sv}", reading.aaDsvE, options, done)
end

function read.Domains(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Domains", "as", reading.as, options, done)
end

function read.Searches(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Searches", "as", reading.as, options, done)
end

function read.DnsOptions(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DnsOptions", "as", reading.as, options, done)
end

function read.DnsPriority(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DnsPriority", "i", calls.readers.i, options, done)
end

function read.WinsServers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Number)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WinsServers", "au", reading.au, options, done)
end

function read.WinsServerData(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WinsServerData", "as", reading.as, options, done)
end

local ROWS = {
	["Addresses"] = { signature = "aau", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Addresses = reading.aau(from)
	end },
	["AddressData"] = { signature = "aa{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AddressData = reading.aaDsvE(from)
	end },
	["Gateway"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Gateway = from:s()
	end },
	["Routes"] = { signature = "aau", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Routes = reading.aau(from)
	end },
	["RouteData"] = { signature = "aa{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RouteData = reading.aaDsvE(from)
	end },
	["Nameservers"] = { signature = "au", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Nameservers = reading.au(from)
	end },
	["NameserverData"] = { signature = "aa{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NameserverData = reading.aaDsvE(from)
	end },
	["Domains"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Domains = reading.as(from)
	end },
	["Searches"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Searches = reading.as(from)
	end },
	["DnsOptions"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DnsOptions = reading.as(from)
	end },
	["DnsPriority"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DnsPriority = from:i()
	end },
	["WinsServers"] = { signature = "au", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WinsServers = reading.au(from)
	end },
	["WinsServerData"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WinsServerData = reading.as(from)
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
		Addresses = calls.newer(all.Addresses, old.Addresses),
		AddressData = calls.newer(all.AddressData, old.AddressData),
		Gateway = calls.newer(all.Gateway, old.Gateway),
		Routes = calls.newer(all.Routes, old.Routes),
		RouteData = calls.newer(all.RouteData, old.RouteData),
		Nameservers = calls.newer(all.Nameservers, old.Nameservers),
		NameserverData = calls.newer(all.NameserverData, old.NameserverData),
		Domains = calls.newer(all.Domains, old.Domains),
		Searches = calls.newer(all.Searches, old.Searches),
		DnsOptions = calls.newer(all.DnsOptions, old.DnsOptions),
		DnsPriority = calls.newer(all.DnsPriority, old.DnsPriority),
		WinsServers = calls.newer(all.WinsServers, old.WinsServers),
		WinsServerData = calls.newer(all.WinsServerData, old.WinsServerData)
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
