-- org.freedesktop.UPower.Device, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.UPower.Device.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.UPower.Device"

--: Struct_udu = { item1 = Number, item2 = Number, item3 = Number }
--: GetHistoryAnswer = { data = List(Struct_udu) }
--: Struct_dd = { item1 = Number, item2 = Number }
--: GetStatisticsAnswer = { data = List(Struct_dd) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { NativePath = Optional(String),
--:     Vendor = Optional(String),
--:     Model = Optional(String),
--:     Serial = Optional(String),
--:     UpdateTime = Optional(wire.Integer64),
--:     Type = Optional(Number),
--:     PowerSupply = Optional(Boolean),
--:     HasHistory = Optional(Boolean),
--:     HasStatistics = Optional(Boolean),
--:     Online = Optional(Boolean),
--:     Energy = Optional(Number),
--:     EnergyEmpty = Optional(Number),
--:     EnergyFull = Optional(Number),
--:     EnergyFullDesign = Optional(Number),
--:     EnergyRate = Optional(Number),
--:     Voltage = Optional(Number),
--:     ChargeCycles = Optional(Number),
--:     Luminosity = Optional(Number),
--:     TimeToEmpty = Optional(wire.Integer64),
--:     TimeToFull = Optional(wire.Integer64),
--:     Percentage = Optional(Number),
--:     Temperature = Optional(Number),
--:     IsPresent = Optional(Boolean),
--:     State = Optional(Number),
--:     IsRechargeable = Optional(Boolean),
--:     Capacity = Optional(Number),
--:     Technology = Optional(Number),
--:     WarningLevel = Optional(Number),
--:     BatteryLevel = Optional(Number),
--:     IconName = Optional(String),
--:     ChargeStartThreshold = Optional(Number),
--:     ChargeEndThreshold = Optional(Number),
--:     ChargeThresholdEnabled = Optional(Boolean),
--:     ChargeThresholdSupported = Optional(Boolean),
--:     ChargeThresholdSettingsSupported = Optional(Number),
--:     VoltageMinDesign = Optional(Number),
--:     VoltageMaxDesign = Optional(Number),
--:     CapacityLevel = Optional(String) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}

function reading.SuduE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_udu)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:d(), item3 = from:u() }
	--: is(struct, Struct_udu)
	return struct
end

function reading.aSuduE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_udu))
	local list = wire.items(from, 8, reading.SuduE)
	--: is(list, List(Struct_udu))
	return list
end

function reading.SddE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_dd)
	from:struct()
	local struct = { item1 = from:d(), item2 = from:d() }
	--: is(struct, Struct_dd)
	return struct
end

function reading.aSddE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_dd))
	local list = wire.items(from, 8, reading.SddE)
	--: is(list, List(Struct_dd))
	return list
end

function call.Refresh(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Refresh", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.GetHistory(object, type_, timespan, resolution, options, done)
	--: is(object, services.ObjectProxy)
	--: is(type_, String)
	--: is(timespan, Number)
	--: is(resolution, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetHistoryAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetHistory", signature = "suu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(type_)
		to:u(timespan)
		to:u(resolution)
	end }, "a(udu)", function(from)
		--: is(from, wire.Reader)
		local all = { data = reading.aSuduE(from) }
		--: is(all, GetHistoryAnswer)
		return all
	end, done)
end

function call.GetStatistics(object, type_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(type_, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetStatisticsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetStatistics", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(type_)
	end }, "a(dd)", function(from)
		--: is(from, wire.Reader)
		local all = { data = reading.aSddE(from) }
		--: is(all, GetStatisticsAnswer)
		return all
	end, done)
end

function call.EnableChargeThreshold(object, chargeThreshold, options, done)
	--: is(object, services.ObjectProxy)
	--: is(chargeThreshold, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EnableChargeThreshold", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(chargeThreshold)
	end }, "", calls.read_empty_reply, done)
end

function read.NativePath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NativePath", "s", calls.readers.s, options, done)
end

function read.Vendor(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Vendor", "s", calls.readers.s, options, done)
end

function read.Model(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Model", "s", calls.readers.s, options, done)
end

function read.Serial(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Serial", "s", calls.readers.s, options, done)
end

function read.UpdateTime(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UpdateTime", "t", calls.readers.t, options, done)
end

function read.Type(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Type", "u", calls.readers.u, options, done)
end

function read.PowerSupply(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PowerSupply", "b", calls.readers.b, options, done)
end

function read.HasHistory(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HasHistory", "b", calls.readers.b, options, done)
end

function read.HasStatistics(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HasStatistics", "b", calls.readers.b, options, done)
end

function read.Online(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Online", "b", calls.readers.b, options, done)
end

function read.Energy(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Energy", "d", calls.readers.d, options, done)
end

function read.EnergyEmpty(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EnergyEmpty", "d", calls.readers.d, options, done)
end

function read.EnergyFull(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EnergyFull", "d", calls.readers.d, options, done)
end

function read.EnergyFullDesign(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EnergyFullDesign", "d", calls.readers.d, options, done)
end

function read.EnergyRate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EnergyRate", "d", calls.readers.d, options, done)
end

function read.Voltage(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Voltage", "d", calls.readers.d, options, done)
end

function read.ChargeCycles(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ChargeCycles", "i", calls.readers.i, options, done)
end

function read.Luminosity(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Luminosity", "d", calls.readers.d, options, done)
end

function read.TimeToEmpty(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimeToEmpty", "x", calls.readers.x, options, done)
end

function read.TimeToFull(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimeToFull", "x", calls.readers.x, options, done)
end

function read.Percentage(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Percentage", "d", calls.readers.d, options, done)
end

function read.Temperature(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Temperature", "d", calls.readers.d, options, done)
end

function read.IsPresent(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IsPresent", "b", calls.readers.b, options, done)
end

function read.State(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "State", "u", calls.readers.u, options, done)
end

function read.IsRechargeable(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IsRechargeable", "b", calls.readers.b, options, done)
end

function read.Capacity(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Capacity", "d", calls.readers.d, options, done)
end

function read.Technology(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Technology", "u", calls.readers.u, options, done)
end

function read.WarningLevel(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WarningLevel", "u", calls.readers.u, options, done)
end

function read.BatteryLevel(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BatteryLevel", "u", calls.readers.u, options, done)
end

function read.IconName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IconName", "s", calls.readers.s, options, done)
end

function read.ChargeStartThreshold(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ChargeStartThreshold", "u", calls.readers.u, options, done)
end

function read.ChargeEndThreshold(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ChargeEndThreshold", "u", calls.readers.u, options, done)
end

function read.ChargeThresholdEnabled(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ChargeThresholdEnabled", "b", calls.readers.b, options, done)
end

function read.ChargeThresholdSupported(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ChargeThresholdSupported", "b", calls.readers.b, options, done)
end

function read.ChargeThresholdSettingsSupported(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ChargeThresholdSettingsSupported", "u", calls.readers.u, options, done)
end

function read.VoltageMinDesign(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "VoltageMinDesign", "d", calls.readers.d, options, done)
end

function read.VoltageMaxDesign(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "VoltageMaxDesign", "d", calls.readers.d, options, done)
end

function read.CapacityLevel(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CapacityLevel", "s", calls.readers.s, options, done)
end

local ROWS = {
	["NativePath"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NativePath = from:s()
	end },
	["Vendor"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Vendor = from:s()
	end },
	["Model"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Model = from:s()
	end },
	["Serial"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Serial = from:s()
	end },
	["UpdateTime"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UpdateTime = from:t()
	end },
	["Type"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Type = from:u()
	end },
	["PowerSupply"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PowerSupply = from:b()
	end },
	["HasHistory"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HasHistory = from:b()
	end },
	["HasStatistics"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HasStatistics = from:b()
	end },
	["Online"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Online = from:b()
	end },
	["Energy"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Energy = from:d()
	end },
	["EnergyEmpty"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EnergyEmpty = from:d()
	end },
	["EnergyFull"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EnergyFull = from:d()
	end },
	["EnergyFullDesign"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EnergyFullDesign = from:d()
	end },
	["EnergyRate"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EnergyRate = from:d()
	end },
	["Voltage"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Voltage = from:d()
	end },
	["ChargeCycles"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ChargeCycles = from:i()
	end },
	["Luminosity"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Luminosity = from:d()
	end },
	["TimeToEmpty"] = { signature = "x", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimeToEmpty = from:x()
	end },
	["TimeToFull"] = { signature = "x", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimeToFull = from:x()
	end },
	["Percentage"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Percentage = from:d()
	end },
	["Temperature"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Temperature = from:d()
	end },
	["IsPresent"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IsPresent = from:b()
	end },
	["State"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.State = from:u()
	end },
	["IsRechargeable"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IsRechargeable = from:b()
	end },
	["Capacity"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Capacity = from:d()
	end },
	["Technology"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Technology = from:u()
	end },
	["WarningLevel"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WarningLevel = from:u()
	end },
	["BatteryLevel"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BatteryLevel = from:u()
	end },
	["IconName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IconName = from:s()
	end },
	["ChargeStartThreshold"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ChargeStartThreshold = from:u()
	end },
	["ChargeEndThreshold"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ChargeEndThreshold = from:u()
	end },
	["ChargeThresholdEnabled"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ChargeThresholdEnabled = from:b()
	end },
	["ChargeThresholdSupported"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ChargeThresholdSupported = from:b()
	end },
	["ChargeThresholdSettingsSupported"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ChargeThresholdSettingsSupported = from:u()
	end },
	["VoltageMinDesign"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.VoltageMinDesign = from:d()
	end },
	["VoltageMaxDesign"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.VoltageMaxDesign = from:d()
	end },
	["CapacityLevel"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CapacityLevel = from:s()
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
		NativePath = calls.newer(all.NativePath, old.NativePath),
		Vendor = calls.newer(all.Vendor, old.Vendor),
		Model = calls.newer(all.Model, old.Model),
		Serial = calls.newer(all.Serial, old.Serial),
		UpdateTime = calls.newer(all.UpdateTime, old.UpdateTime),
		Type = calls.newer(all.Type, old.Type),
		PowerSupply = calls.newer(all.PowerSupply, old.PowerSupply),
		HasHistory = calls.newer(all.HasHistory, old.HasHistory),
		HasStatistics = calls.newer(all.HasStatistics, old.HasStatistics),
		Online = calls.newer(all.Online, old.Online),
		Energy = calls.newer(all.Energy, old.Energy),
		EnergyEmpty = calls.newer(all.EnergyEmpty, old.EnergyEmpty),
		EnergyFull = calls.newer(all.EnergyFull, old.EnergyFull),
		EnergyFullDesign = calls.newer(all.EnergyFullDesign, old.EnergyFullDesign),
		EnergyRate = calls.newer(all.EnergyRate, old.EnergyRate),
		Voltage = calls.newer(all.Voltage, old.Voltage),
		ChargeCycles = calls.newer(all.ChargeCycles, old.ChargeCycles),
		Luminosity = calls.newer(all.Luminosity, old.Luminosity),
		TimeToEmpty = calls.newer(all.TimeToEmpty, old.TimeToEmpty),
		TimeToFull = calls.newer(all.TimeToFull, old.TimeToFull),
		Percentage = calls.newer(all.Percentage, old.Percentage),
		Temperature = calls.newer(all.Temperature, old.Temperature),
		IsPresent = calls.newer(all.IsPresent, old.IsPresent),
		State = calls.newer(all.State, old.State),
		IsRechargeable = calls.newer(all.IsRechargeable, old.IsRechargeable),
		Capacity = calls.newer(all.Capacity, old.Capacity),
		Technology = calls.newer(all.Technology, old.Technology),
		WarningLevel = calls.newer(all.WarningLevel, old.WarningLevel),
		BatteryLevel = calls.newer(all.BatteryLevel, old.BatteryLevel),
		IconName = calls.newer(all.IconName, old.IconName),
		ChargeStartThreshold = calls.newer(all.ChargeStartThreshold, old.ChargeStartThreshold),
		ChargeEndThreshold = calls.newer(all.ChargeEndThreshold, old.ChargeEndThreshold),
		ChargeThresholdEnabled = calls.newer(all.ChargeThresholdEnabled, old.ChargeThresholdEnabled),
		ChargeThresholdSupported = calls.newer(all.ChargeThresholdSupported, old.ChargeThresholdSupported),
		ChargeThresholdSettingsSupported = calls.newer(all.ChargeThresholdSettingsSupported, old.ChargeThresholdSettingsSupported),
		VoltageMinDesign = calls.newer(all.VoltageMinDesign, old.VoltageMinDesign),
		VoltageMaxDesign = calls.newer(all.VoltageMaxDesign, old.VoltageMaxDesign),
		CapacityLevel = calls.newer(all.CapacityLevel, old.CapacityLevel)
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
