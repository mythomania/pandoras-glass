-- org.freedesktop.NetworkManager.Device, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.NetworkManager.Device.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.NetworkManager.Device"

--: GetAppliedConnectionAnswer = { connection = Map(String, Map(String, values.Variant)), version_id = wire.Integer64 }
--: StateChangedSignal = { new_state = Number, old_state = Number, reason = Number }
--: Struct_uu = { item1 = Number, item2 = Number }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Udi = Optional(String),
--:     Path = Optional(String),
--:     Interface = Optional(String),
--:     IpInterface = Optional(String),
--:     Driver = Optional(String),
--:     DriverVersion = Optional(String),
--:     FirmwareVersion = Optional(String),
--:     Capabilities = Optional(Number),
--:     Ip4Address = Optional(Number),
--:     State = Optional(Number),
--:     StateReason = Optional(Struct_uu),
--:     ActiveConnection = Optional(String),
--:     Ip4Config = Optional(String),
--:     Dhcp4Config = Optional(String),
--:     Ip6Config = Optional(String),
--:     Dhcp6Config = Optional(String),
--:     Managed = Optional(Boolean),
--:     Autoconnect = Optional(Boolean),
--:     FirmwareMissing = Optional(Boolean),
--:     NmPluginMissing = Optional(Boolean),
--:     DeviceType = Optional(Number),
--:     AvailableConnections = Optional(List(String)),
--:     PhysicalPortId = Optional(String),
--:     Mtu = Optional(Number),
--:     Metered = Optional(Number),
--:     LldpNeighbors = Optional(List(Map(String, values.Variant))),
--:     Real = Optional(Boolean),
--:     Ip4Connectivity = Optional(Number),
--:     Ip6Connectivity = Optional(Number),
--:     InterfaceFlags = Optional(Number),
--:     HwAddress = Optional(String),
--:     Ports = Optional(List(String)) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local write = {}
local hear = {}
local reading = {}
local writing = {}

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function reading.aDsaDsvEE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, Map(String, values.Variant)))
	local map = wire.map(from, calls.readers.s, reading.aDsvE)
	--: is(map, Map(String, Map(String, values.Variant)))
	return map
end

function reading.SuuE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_uu)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:u() }
	--: is(struct, Struct_uu)
	return struct
end

function reading.ao(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.o)
	--: is(list, List(String))
	return list
end

function reading.aaDsvE(from)
	--: is(from, wire.Reader)
	--: returns(List(Map(String, values.Variant)))
	local list = wire.items(from, 4, reading.aDsvE)
	--: is(list, List(Map(String, values.Variant)))
	return list
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function writing.aDsaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, Map(String, values.Variant)))
	--: returns()
	wire.write_map(to, value, calls.writing.s, writing.aDsvE)
end

function call.Reapply(object, connection, version_id, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(connection, Map(String, Map(String, values.Variant)))
	--: is(version_id, wire.Integer64)
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Reapply", signature = "a{sa{sv}}tu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsaDsvEE(to, connection)
		to:t(version_id)
		to:u(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.GetAppliedConnection(object, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetAppliedConnectionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetAppliedConnection", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(flags)
	end }, "a{sa{sv}}t", function(from)
		--: is(from, wire.Reader)
		local all = { connection = reading.aDsaDsvEE(from), version_id = from:t() }
		--: is(all, GetAppliedConnectionAnswer)
		return all
	end, done)
end

function call.Disconnect(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Disconnect", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Delete(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Delete", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.SetManaged(object, managed, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(managed, Number)
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetManaged", signature = "uu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(managed)
		to:u(flags)
	end }, "", calls.read_empty_reply, done)
end

function hear.StateChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(StateChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "StateChanged", "uuu", function(from)
		--: is(from, wire.Reader)
		local all = { new_state = from:u(), old_state = from:u(), reason = from:u() }
		--: is(all, StateChangedSignal)
		return all
	end, heard)
end

function read.Udi(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Udi", "s", calls.readers.s, options, done)
end

function read.Path(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Path", "s", calls.readers.s, options, done)
end

function read.Interface(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Interface", "s", calls.readers.s, options, done)
end

function read.IpInterface(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IpInterface", "s", calls.readers.s, options, done)
end

function read.Driver(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Driver", "s", calls.readers.s, options, done)
end

function read.DriverVersion(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DriverVersion", "s", calls.readers.s, options, done)
end

function read.FirmwareVersion(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FirmwareVersion", "s", calls.readers.s, options, done)
end

function read.Capabilities(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Capabilities", "u", calls.readers.u, options, done)
end

function read.Ip4Address(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Ip4Address", "u", calls.readers.u, options, done)
end

function read.State(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "State", "u", calls.readers.u, options, done)
end

function read.StateReason(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_uu), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StateReason", "(uu)", reading.SuuE, options, done)
end

function read.ActiveConnection(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ActiveConnection", "o", calls.readers.o, options, done)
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

function read.Managed(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Managed", "b", calls.readers.b, options, done)
end

function write.Managed(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "Managed", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

function read.Autoconnect(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Autoconnect", "b", calls.readers.b, options, done)
end

function write.Autoconnect(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "Autoconnect", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

function read.FirmwareMissing(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FirmwareMissing", "b", calls.readers.b, options, done)
end

function read.NmPluginMissing(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NmPluginMissing", "b", calls.readers.b, options, done)
end

function read.DeviceType(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DeviceType", "u", calls.readers.u, options, done)
end

function read.AvailableConnections(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AvailableConnections", "ao", reading.ao, options, done)
end

function read.PhysicalPortId(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PhysicalPortId", "s", calls.readers.s, options, done)
end

function read.Mtu(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Mtu", "u", calls.readers.u, options, done)
end

function read.Metered(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Metered", "u", calls.readers.u, options, done)
end

function read.LldpNeighbors(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Map(String, values.Variant))), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LldpNeighbors", "aa{sv}", reading.aaDsvE, options, done)
end

function read.Real(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Real", "b", calls.readers.b, options, done)
end

function read.Ip4Connectivity(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Ip4Connectivity", "u", calls.readers.u, options, done)
end

function read.Ip6Connectivity(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Ip6Connectivity", "u", calls.readers.u, options, done)
end

function read.InterfaceFlags(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InterfaceFlags", "u", calls.readers.u, options, done)
end

function read.HwAddress(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HwAddress", "s", calls.readers.s, options, done)
end

function read.Ports(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Ports", "ao", reading.ao, options, done)
end

local ROWS = {
	["Udi"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Udi = from:s()
	end },
	["Path"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Path = from:s()
	end },
	["Interface"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Interface = from:s()
	end },
	["IpInterface"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IpInterface = from:s()
	end },
	["Driver"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Driver = from:s()
	end },
	["DriverVersion"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DriverVersion = from:s()
	end },
	["FirmwareVersion"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FirmwareVersion = from:s()
	end },
	["Capabilities"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Capabilities = from:u()
	end },
	["Ip4Address"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Ip4Address = from:u()
	end },
	["State"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.State = from:u()
	end },
	["StateReason"] = { signature = "(uu)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StateReason = reading.SuuE(from)
	end },
	["ActiveConnection"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ActiveConnection = from:o()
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
	["Managed"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Managed = from:b()
	end },
	["Autoconnect"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Autoconnect = from:b()
	end },
	["FirmwareMissing"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FirmwareMissing = from:b()
	end },
	["NmPluginMissing"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NmPluginMissing = from:b()
	end },
	["DeviceType"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DeviceType = from:u()
	end },
	["AvailableConnections"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AvailableConnections = reading.ao(from)
	end },
	["PhysicalPortId"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PhysicalPortId = from:s()
	end },
	["Mtu"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Mtu = from:u()
	end },
	["Metered"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Metered = from:u()
	end },
	["LldpNeighbors"] = { signature = "aa{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LldpNeighbors = reading.aaDsvE(from)
	end },
	["Real"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Real = from:b()
	end },
	["Ip4Connectivity"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Ip4Connectivity = from:u()
	end },
	["Ip6Connectivity"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Ip6Connectivity = from:u()
	end },
	["InterfaceFlags"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InterfaceFlags = from:u()
	end },
	["HwAddress"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HwAddress = from:s()
	end },
	["Ports"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Ports = reading.ao(from)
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
		Udi = calls.newer(all.Udi, old.Udi),
		Path = calls.newer(all.Path, old.Path),
		Interface = calls.newer(all.Interface, old.Interface),
		IpInterface = calls.newer(all.IpInterface, old.IpInterface),
		Driver = calls.newer(all.Driver, old.Driver),
		DriverVersion = calls.newer(all.DriverVersion, old.DriverVersion),
		FirmwareVersion = calls.newer(all.FirmwareVersion, old.FirmwareVersion),
		Capabilities = calls.newer(all.Capabilities, old.Capabilities),
		Ip4Address = calls.newer(all.Ip4Address, old.Ip4Address),
		State = calls.newer(all.State, old.State),
		StateReason = calls.newer(all.StateReason, old.StateReason),
		ActiveConnection = calls.newer(all.ActiveConnection, old.ActiveConnection),
		Ip4Config = calls.newer(all.Ip4Config, old.Ip4Config),
		Dhcp4Config = calls.newer(all.Dhcp4Config, old.Dhcp4Config),
		Ip6Config = calls.newer(all.Ip6Config, old.Ip6Config),
		Dhcp6Config = calls.newer(all.Dhcp6Config, old.Dhcp6Config),
		Managed = calls.newer(all.Managed, old.Managed),
		Autoconnect = calls.newer(all.Autoconnect, old.Autoconnect),
		FirmwareMissing = calls.newer(all.FirmwareMissing, old.FirmwareMissing),
		NmPluginMissing = calls.newer(all.NmPluginMissing, old.NmPluginMissing),
		DeviceType = calls.newer(all.DeviceType, old.DeviceType),
		AvailableConnections = calls.newer(all.AvailableConnections, old.AvailableConnections),
		PhysicalPortId = calls.newer(all.PhysicalPortId, old.PhysicalPortId),
		Mtu = calls.newer(all.Mtu, old.Mtu),
		Metered = calls.newer(all.Metered, old.Metered),
		LldpNeighbors = calls.newer(all.LldpNeighbors, old.LldpNeighbors),
		Real = calls.newer(all.Real, old.Real),
		Ip4Connectivity = calls.newer(all.Ip4Connectivity, old.Ip4Connectivity),
		Ip6Connectivity = calls.newer(all.Ip6Connectivity, old.Ip6Connectivity),
		InterfaceFlags = calls.newer(all.InterfaceFlags, old.InterfaceFlags),
		HwAddress = calls.newer(all.HwAddress, old.HwAddress),
		Ports = calls.newer(all.Ports, old.Ports)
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

return { call = call, read = read, write = write, hear = hear, NAME = NAME, follow = follow }
