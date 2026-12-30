-- org.bluez.Device1, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.bluez.Device1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.bluez.Device1"

--: DisconnectedSignal = { name = String, message = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Address = Optional(String),
--:     AddressType = Optional(String),
--:     Name = Optional(String),
--:     Alias = Optional(String),
--:     Class = Optional(Number),
--:     Appearance = Optional(Number),
--:     Icon = Optional(String),
--:     Paired = Optional(Boolean),
--:     Bonded = Optional(Boolean),
--:     Trusted = Optional(Boolean),
--:     Blocked = Optional(Boolean),
--:     LegacyPairing = Optional(Boolean),
--:     CablePairing = Optional(Boolean),
--:     RSSI = Optional(Number),
--:     Connected = Optional(Boolean),
--:     UUIDs = Optional(List(String)),
--:     Modalias = Optional(String),
--:     Adapter = Optional(String),
--:     ManufacturerData = Optional(Map(Number, values.Variant)),
--:     ServiceData = Optional(Map(String, values.Variant)),
--:     TxPower = Optional(Number),
--:     ServicesResolved = Optional(Boolean),
--:     AdvertisingFlags = Optional(String),
--:     AdvertisingData = Optional(Map(Number, values.Variant)),
--:     WakeAllowed = Optional(Boolean),
--:     Sets = Optional(Map(String, Map(String, values.Variant))) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local write = {}
local hear = {}
local reading = {}

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function reading.aDqvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(Number, values.Variant))
	local map = wire.map(from, calls.readers.q, values.read_variant)
	--: is(map, Map(Number, values.Variant))
	return map
end

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function reading.aDyvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(Number, values.Variant))
	local map = wire.map(from, calls.readers.y, values.read_variant)
	--: is(map, Map(Number, values.Variant))
	return map
end

function reading.aDoaDsvEE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, Map(String, values.Variant)))
	local map = wire.map(from, calls.readers.o, reading.aDsvE)
	--: is(map, Map(String, Map(String, values.Variant)))
	return map
end

function call.Disconnect(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Disconnect", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Connect(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Connect", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.ConnectProfile(object, UUID, options, done)
	--: is(object, services.ObjectProxy)
	--: is(UUID, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ConnectProfile", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(UUID)
	end }, "", calls.read_empty_reply, done)
end

function call.DisconnectProfile(object, UUID, options, done)
	--: is(object, services.ObjectProxy)
	--: is(UUID, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DisconnectProfile", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(UUID)
	end }, "", calls.read_empty_reply, done)
end

function call.Pair(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Pair", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.CancelPairing(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CancelPairing", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function hear.Disconnected(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(DisconnectedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Disconnected", "ss", function(from)
		--: is(from, wire.Reader)
		local all = { name = from:s(), message = from:s() }
		--: is(all, DisconnectedSignal)
		return all
	end, heard)
end

function read.Address(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Address", "s", calls.readers.s, options, done)
end

function read.AddressType(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AddressType", "s", calls.readers.s, options, done)
end

function read.Name(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Name", "s", calls.readers.s, options, done)
end

function read.Alias(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Alias", "s", calls.readers.s, options, done)
end

function write.Alias(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "Alias", "s", function(to)
		--: is(to, wire.Writer)
		to:s(value)
	end, options, done)
end

function read.Class(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Class", "u", calls.readers.u, options, done)
end

function read.Appearance(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Appearance", "q", calls.readers.q, options, done)
end

function read.Icon(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Icon", "s", calls.readers.s, options, done)
end

function read.Paired(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Paired", "b", calls.readers.b, options, done)
end

function read.Bonded(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Bonded", "b", calls.readers.b, options, done)
end

function read.Trusted(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Trusted", "b", calls.readers.b, options, done)
end

function write.Trusted(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "Trusted", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

function read.Blocked(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Blocked", "b", calls.readers.b, options, done)
end

function write.Blocked(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "Blocked", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

function read.LegacyPairing(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LegacyPairing", "b", calls.readers.b, options, done)
end

function read.CablePairing(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CablePairing", "b", calls.readers.b, options, done)
end

function read.RSSI(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RSSI", "n", calls.readers.n, options, done)
end

function read.Connected(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Connected", "b", calls.readers.b, options, done)
end

function read.UUIDs(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UUIDs", "as", reading.as, options, done)
end

function read.Modalias(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Modalias", "s", calls.readers.s, options, done)
end

function read.Adapter(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Adapter", "o", calls.readers.o, options, done)
end

function read.ManufacturerData(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(Number, values.Variant)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ManufacturerData", "a{qv}", reading.aDqvE, options, done)
end

function read.ServiceData(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(String, values.Variant)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ServiceData", "a{sv}", reading.aDsvE, options, done)
end

function read.TxPower(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TxPower", "n", calls.readers.n, options, done)
end

function read.ServicesResolved(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ServicesResolved", "b", calls.readers.b, options, done)
end

function read.AdvertisingFlags(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AdvertisingFlags", "ay", calls.readers.ay, options, done)
end

function read.AdvertisingData(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(Number, values.Variant)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AdvertisingData", "a{yv}", reading.aDyvE, options, done)
end

function read.WakeAllowed(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WakeAllowed", "b", calls.readers.b, options, done)
end

function write.WakeAllowed(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "WakeAllowed", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

function read.Sets(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(String, Map(String, values.Variant))), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Sets", "a{oa{sv}}", reading.aDoaDsvEE, options, done)
end

local ROWS = {
	["Address"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Address = from:s()
	end },
	["AddressType"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AddressType = from:s()
	end },
	["Name"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Name = from:s()
	end },
	["Alias"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Alias = from:s()
	end },
	["Class"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Class = from:u()
	end },
	["Appearance"] = { signature = "q", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Appearance = from:q()
	end },
	["Icon"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Icon = from:s()
	end },
	["Paired"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Paired = from:b()
	end },
	["Bonded"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Bonded = from:b()
	end },
	["Trusted"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Trusted = from:b()
	end },
	["Blocked"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Blocked = from:b()
	end },
	["LegacyPairing"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LegacyPairing = from:b()
	end },
	["CablePairing"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CablePairing = from:b()
	end },
	["RSSI"] = { signature = "n", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RSSI = from:n()
	end },
	["Connected"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Connected = from:b()
	end },
	["UUIDs"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UUIDs = reading.as(from)
	end },
	["Modalias"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Modalias = from:s()
	end },
	["Adapter"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Adapter = from:o()
	end },
	["ManufacturerData"] = { signature = "a{qv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ManufacturerData = reading.aDqvE(from)
	end },
	["ServiceData"] = { signature = "a{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ServiceData = reading.aDsvE(from)
	end },
	["TxPower"] = { signature = "n", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TxPower = from:n()
	end },
	["ServicesResolved"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ServicesResolved = from:b()
	end },
	["AdvertisingFlags"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AdvertisingFlags = from:ay()
	end },
	["AdvertisingData"] = { signature = "a{yv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AdvertisingData = reading.aDyvE(from)
	end },
	["WakeAllowed"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WakeAllowed = from:b()
	end },
	["Sets"] = { signature = "a{oa{sv}}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Sets = reading.aDoaDsvEE(from)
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
		Address = calls.newer(all.Address, old.Address),
		AddressType = calls.newer(all.AddressType, old.AddressType),
		Name = calls.newer(all.Name, old.Name),
		Alias = calls.newer(all.Alias, old.Alias),
		Class = calls.newer(all.Class, old.Class),
		Appearance = calls.newer(all.Appearance, old.Appearance),
		Icon = calls.newer(all.Icon, old.Icon),
		Paired = calls.newer(all.Paired, old.Paired),
		Bonded = calls.newer(all.Bonded, old.Bonded),
		Trusted = calls.newer(all.Trusted, old.Trusted),
		Blocked = calls.newer(all.Blocked, old.Blocked),
		LegacyPairing = calls.newer(all.LegacyPairing, old.LegacyPairing),
		CablePairing = calls.newer(all.CablePairing, old.CablePairing),
		RSSI = calls.newer(all.RSSI, old.RSSI),
		Connected = calls.newer(all.Connected, old.Connected),
		UUIDs = calls.newer(all.UUIDs, old.UUIDs),
		Modalias = calls.newer(all.Modalias, old.Modalias),
		Adapter = calls.newer(all.Adapter, old.Adapter),
		ManufacturerData = calls.newer(all.ManufacturerData, old.ManufacturerData),
		ServiceData = calls.newer(all.ServiceData, old.ServiceData),
		TxPower = calls.newer(all.TxPower, old.TxPower),
		ServicesResolved = calls.newer(all.ServicesResolved, old.ServicesResolved),
		AdvertisingFlags = calls.newer(all.AdvertisingFlags, old.AdvertisingFlags),
		AdvertisingData = calls.newer(all.AdvertisingData, old.AdvertisingData),
		WakeAllowed = calls.newer(all.WakeAllowed, old.WakeAllowed),
		Sets = calls.newer(all.Sets, old.Sets)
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
