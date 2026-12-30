-- org.freedesktop.ModemManager1.Modem.Modem3gpp, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.ModemManager1.Modem.Modem3gpp.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.ModemManager1.Modem.Modem3gpp"

--: ScanAnswer = { results = List(Map(String, values.Variant)) }
--: Struct_us = { item1 = Number, item2 = String }
--: Struct_ubay = { item1 = Number, item2 = Boolean, item3 = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Imei = Optional(String),
--:     RegistrationState = Optional(Number),
--:     NetworkRejection = Optional(Map(String, values.Variant)),
--:     OperatorCode = Optional(String),
--:     OperatorName = Optional(String),
--:     EnabledFacilityLocks = Optional(Number),
--:     SubscriptionState = Optional(Number),
--:     EpsUeModeOperation = Optional(Number),
--:     Pco = Optional(List(Struct_ubay)),
--:     InitialEpsBearer = Optional(String),
--:     InitialEpsBearerSettings = Optional(Map(String, values.Variant)),
--:     PacketServiceState = Optional(Number),
--:     Nr5gRegistrationSettings = Optional(Map(String, values.Variant)) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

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

function reading.SubayE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ubay)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:b(), item3 = from:ay() }
	--: is(struct, Struct_ubay)
	return struct
end

function reading.aSubayE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ubay))
	local list = wire.items(from, 8, reading.SubayE)
	--: is(list, List(Struct_ubay))
	return list
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function writing.SusE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_us)
	--: returns()
	to:struct()
	to:u(value.item1)
	to:s(value.item2)
end

function call.Register(object, operator_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(operator_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Register", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(operator_id)
	end }, "", calls.read_empty_reply, done)
end

function call.Scan(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ScanAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Scan", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "aa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { results = reading.aaDsvE(from) }
		--: is(all, ScanAnswer)
		return all
	end, done)
end

function call.SetEpsUeModeOperation(object, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(mode, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetEpsUeModeOperation", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(mode)
	end }, "", calls.read_empty_reply, done)
end

function call.SetInitialEpsBearerSettings(object, settings, options, done)
	--: is(object, services.ObjectProxy)
	--: is(settings, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetInitialEpsBearerSettings", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, settings)
	end }, "", calls.read_empty_reply, done)
end

function call.SetNr5gRegistrationSettings(object, properties, options, done)
	--: is(object, services.ObjectProxy)
	--: is(properties, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetNr5gRegistrationSettings", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, properties)
	end }, "", calls.read_empty_reply, done)
end

function call.DisableFacilityLock(object, properties, options, done)
	--: is(object, services.ObjectProxy)
	--: is(properties, Struct_us)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DisableFacilityLock", signature = "(us)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.SusE(to, properties)
	end }, "", calls.read_empty_reply, done)
end

function call.SetCarrierLock(object, data, options, done)
	--: is(object, services.ObjectProxy)
	--: is(data, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetCarrierLock", signature = "ay", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:ay(data)
	end }, "", calls.read_empty_reply, done)
end

function call.SetPacketServiceState(object, state, options, done)
	--: is(object, services.ObjectProxy)
	--: is(state, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetPacketServiceState", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(state)
	end }, "", calls.read_empty_reply, done)
end

function read.Imei(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Imei", "s", calls.readers.s, options, done)
end

function read.RegistrationState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RegistrationState", "u", calls.readers.u, options, done)
end

function read.NetworkRejection(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(String, values.Variant)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NetworkRejection", "a{sv}", reading.aDsvE, options, done)
end

function read.OperatorCode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OperatorCode", "s", calls.readers.s, options, done)
end

function read.OperatorName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OperatorName", "s", calls.readers.s, options, done)
end

function read.EnabledFacilityLocks(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EnabledFacilityLocks", "u", calls.readers.u, options, done)
end

function read.SubscriptionState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SubscriptionState", "u", calls.readers.u, options, done)
end

function read.EpsUeModeOperation(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EpsUeModeOperation", "u", calls.readers.u, options, done)
end

function read.Pco(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_ubay)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Pco", "a(ubay)", reading.aSubayE, options, done)
end

function read.InitialEpsBearer(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InitialEpsBearer", "o", calls.readers.o, options, done)
end

function read.InitialEpsBearerSettings(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(String, values.Variant)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "InitialEpsBearerSettings", "a{sv}", reading.aDsvE, options, done)
end

function read.PacketServiceState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PacketServiceState", "u", calls.readers.u, options, done)
end

function read.Nr5gRegistrationSettings(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(String, values.Variant)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Nr5gRegistrationSettings", "a{sv}", reading.aDsvE, options, done)
end

local ROWS = {
	["Imei"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Imei = from:s()
	end },
	["RegistrationState"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RegistrationState = from:u()
	end },
	["NetworkRejection"] = { signature = "a{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NetworkRejection = reading.aDsvE(from)
	end },
	["OperatorCode"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OperatorCode = from:s()
	end },
	["OperatorName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OperatorName = from:s()
	end },
	["EnabledFacilityLocks"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EnabledFacilityLocks = from:u()
	end },
	["SubscriptionState"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SubscriptionState = from:u()
	end },
	["EpsUeModeOperation"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EpsUeModeOperation = from:u()
	end },
	["Pco"] = { signature = "a(ubay)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Pco = reading.aSubayE(from)
	end },
	["InitialEpsBearer"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InitialEpsBearer = from:o()
	end },
	["InitialEpsBearerSettings"] = { signature = "a{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.InitialEpsBearerSettings = reading.aDsvE(from)
	end },
	["PacketServiceState"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PacketServiceState = from:u()
	end },
	["Nr5gRegistrationSettings"] = { signature = "a{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Nr5gRegistrationSettings = reading.aDsvE(from)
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
		Imei = calls.newer(all.Imei, old.Imei),
		RegistrationState = calls.newer(all.RegistrationState, old.RegistrationState),
		NetworkRejection = calls.newer(all.NetworkRejection, old.NetworkRejection),
		OperatorCode = calls.newer(all.OperatorCode, old.OperatorCode),
		OperatorName = calls.newer(all.OperatorName, old.OperatorName),
		EnabledFacilityLocks = calls.newer(all.EnabledFacilityLocks, old.EnabledFacilityLocks),
		SubscriptionState = calls.newer(all.SubscriptionState, old.SubscriptionState),
		EpsUeModeOperation = calls.newer(all.EpsUeModeOperation, old.EpsUeModeOperation),
		Pco = calls.newer(all.Pco, old.Pco),
		InitialEpsBearer = calls.newer(all.InitialEpsBearer, old.InitialEpsBearer),
		InitialEpsBearerSettings = calls.newer(all.InitialEpsBearerSettings, old.InitialEpsBearerSettings),
		PacketServiceState = calls.newer(all.PacketServiceState, old.PacketServiceState),
		Nr5gRegistrationSettings = calls.newer(all.Nr5gRegistrationSettings, old.Nr5gRegistrationSettings)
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

return { call = call, read = read, NAME = NAME, follow = follow }
