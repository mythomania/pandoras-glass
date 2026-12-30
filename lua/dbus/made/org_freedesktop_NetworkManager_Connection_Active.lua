-- org.freedesktop.NetworkManager.Connection.Active, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.NetworkManager.Connection.Active.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.NetworkManager.Connection.Active"

--: StateChangedSignal = { state = Number, reason = Number }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Connection = Optional(String),
--:     SpecificObject = Optional(String),
--:     Id = Optional(String),
--:     Uuid = Optional(String),
--:     Type = Optional(String),
--:     Devices = Optional(List(String)),
--:     State = Optional(Number),
--:     StateFlags = Optional(Number),
--:     Default = Optional(Boolean),
--:     Ip4Config = Optional(String),
--:     Dhcp4Config = Optional(String),
--:     Default6 = Optional(Boolean),
--:     Ip6Config = Optional(String),
--:     Dhcp6Config = Optional(String),
--:     Vpn = Optional(Boolean),
--:     Controller = Optional(String),
--:     Master = Optional(String) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}
local hear = {}
local reading = {}

function reading.ao(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.o)
	--: is(list, List(String))
	return list
end

function hear.StateChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(StateChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "StateChanged", "uu", function(from)
		--: is(from, wire.Reader)
		local all = { state = from:u(), reason = from:u() }
		--: is(all, StateChangedSignal)
		return all
	end, heard)
end

function read.Connection(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Connection", "o", calls.readers.o, options, done)
end

function read.SpecificObject(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SpecificObject", "o", calls.readers.o, options, done)
end

function read.Id(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Id", "s", calls.readers.s, options, done)
end

function read.Uuid(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Uuid", "s", calls.readers.s, options, done)
end

function read.Type(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Type", "s", calls.readers.s, options, done)
end

function read.Devices(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Devices", "ao", reading.ao, options, done)
end

function read.State(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "State", "u", calls.readers.u, options, done)
end

function read.StateFlags(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StateFlags", "u", calls.readers.u, options, done)
end

function read.Default(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Default", "b", calls.readers.b, options, done)
end

function read.Ip4Config(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Ip4Config", "o", calls.readers.o, options, done)
end

function read.Dhcp4Config(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Dhcp4Config", "o", calls.readers.o, options, done)
end

function read.Default6(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Default6", "b", calls.readers.b, options, done)
end

function read.Ip6Config(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Ip6Config", "o", calls.readers.o, options, done)
end

function read.Dhcp6Config(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Dhcp6Config", "o", calls.readers.o, options, done)
end

function read.Vpn(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Vpn", "b", calls.readers.b, options, done)
end

function read.Controller(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Controller", "o", calls.readers.o, options, done)
end

function read.Master(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Master", "o", calls.readers.o, options, done)
end

local ROWS = {
	["Connection"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Connection = from:o()
	end },
	["SpecificObject"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SpecificObject = from:o()
	end },
	["Id"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Id = from:s()
	end },
	["Uuid"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Uuid = from:s()
	end },
	["Type"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Type = from:s()
	end },
	["Devices"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Devices = reading.ao(from)
	end },
	["State"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.State = from:u()
	end },
	["StateFlags"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StateFlags = from:u()
	end },
	["Default"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Default = from:b()
	end },
	["Ip4Config"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Ip4Config = from:o()
	end },
	["Dhcp4Config"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Dhcp4Config = from:o()
	end },
	["Default6"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Default6 = from:b()
	end },
	["Ip6Config"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Ip6Config = from:o()
	end },
	["Dhcp6Config"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Dhcp6Config = from:o()
	end },
	["Vpn"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Vpn = from:b()
	end },
	["Controller"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Controller = from:o()
	end },
	["Master"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Master = from:o()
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
		Connection = calls.newer(all.Connection, old.Connection),
		SpecificObject = calls.newer(all.SpecificObject, old.SpecificObject),
		Id = calls.newer(all.Id, old.Id),
		Uuid = calls.newer(all.Uuid, old.Uuid),
		Type = calls.newer(all.Type, old.Type),
		Devices = calls.newer(all.Devices, old.Devices),
		State = calls.newer(all.State, old.State),
		StateFlags = calls.newer(all.StateFlags, old.StateFlags),
		Default = calls.newer(all.Default, old.Default),
		Ip4Config = calls.newer(all.Ip4Config, old.Ip4Config),
		Dhcp4Config = calls.newer(all.Dhcp4Config, old.Dhcp4Config),
		Default6 = calls.newer(all.Default6, old.Default6),
		Ip6Config = calls.newer(all.Ip6Config, old.Ip6Config),
		Dhcp6Config = calls.newer(all.Dhcp6Config, old.Dhcp6Config),
		Vpn = calls.newer(all.Vpn, old.Vpn),
		Controller = calls.newer(all.Controller, old.Controller),
		Master = calls.newer(all.Master, old.Master)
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

return { read = read, hear = hear, NAME = NAME, follow = follow }
