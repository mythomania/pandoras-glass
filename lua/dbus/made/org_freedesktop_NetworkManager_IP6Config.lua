-- org.freedesktop.NetworkManager.IP6Config, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.NetworkManager.IP6Config.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.NetworkManager.IP6Config"

--: Struct_ayuay = { item1 = String, item2 = Number, item3 = String }
--: Struct_ayuayu = { item1 = String, item2 = Number, item3 = String, item4 = Number }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Addresses = Optional(List(Struct_ayuay)),
--:     AddressData = Optional(List(Map(String, values.Variant))),
--:     Gateway = Optional(String),
--:     Routes = Optional(List(Struct_ayuayu)),
--:     RouteData = Optional(List(Map(String, values.Variant))),
--:     Nameservers = Optional(List(String)),
--:     Domains = Optional(List(String)),
--:     Searches = Optional(List(String)),
--:     DnsOptions = Optional(List(String)),
--:     DnsPriority = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}
local reading = {}

function reading.SayuayE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ayuay)
	from:struct()
	local struct = { item1 = from:ay(), item2 = from:u(), item3 = from:ay() }
	--: is(struct, Struct_ayuay)
	return struct
end

function reading.aSayuayE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ayuay))
	local list = wire.items(from, 8, reading.SayuayE)
	--: is(list, List(Struct_ayuay))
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

function reading.SayuayuE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ayuayu)
	from:struct()
	local struct = { item1 = from:ay(), item2 = from:u(), item3 = from:ay(), item4 = from:u() }
	--: is(struct, Struct_ayuayu)
	return struct
end

function reading.aSayuayuE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ayuayu))
	local list = wire.items(from, 8, reading.SayuayuE)
	--: is(list, List(Struct_ayuayu))
	return list
end

function reading.aay(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.ay)
	--: is(list, List(String))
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
	--: is(done, Function({ Optional(List(Struct_ayuay)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Addresses", "a(ayuay)", reading.aSayuayE, options, done)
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
	--: is(done, Function({ Optional(List(Struct_ayuayu)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Routes", "a(ayuayu)", reading.aSayuayuE, options, done)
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
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Nameservers", "aay", reading.aay, options, done)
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

local ROWS = {
	["Addresses"] = { signature = "a(ayuay)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Addresses = reading.aSayuayE(from)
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
	["Routes"] = { signature = "a(ayuayu)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Routes = reading.aSayuayuE(from)
	end },
	["RouteData"] = { signature = "aa{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RouteData = reading.aaDsvE(from)
	end },
	["Nameservers"] = { signature = "aay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Nameservers = reading.aay(from)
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
		Domains = calls.newer(all.Domains, old.Domains),
		Searches = calls.newer(all.Searches, old.Searches),
		DnsOptions = calls.newer(all.DnsOptions, old.DnsOptions),
		DnsPriority = calls.newer(all.DnsPriority, old.DnsPriority)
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
