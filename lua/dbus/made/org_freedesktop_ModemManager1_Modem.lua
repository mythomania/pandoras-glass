-- org.freedesktop.ModemManager1.Modem, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.freedesktop.ModemManager1.Modem.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.live")
local problems = require("dbus.problems")
local services = require("dbus.service")
local values = require("dbus.values")
local wire = require("dbus.wire")

local NAME = "org.freedesktop.ModemManager1.Modem"

--: ListBearersAnswer = { bearers = List(String) }
--: CreateBearerAnswer = { path = String }
--: Struct_uu = { item1 = Number, item2 = Number }
--: GetCellInfoAnswer = { cell_info = List(Map(String, values.Variant)) }
--: CommandAnswer = { response = String }
--: StateChangedSignal = { old = Number, new = Number, reason = Number }
--: Struct_su = { item1 = String, item2 = Number }
--: Struct_ub = { item1 = Number, item2 = Boolean }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Sim = Optional(String),
--:     SimSlots = Optional(List(String)),
--:     PrimarySimSlot = Optional(Number),
--:     Bearers = Optional(List(String)),
--:     SupportedCapabilities = Optional(List(Number)),
--:     CurrentCapabilities = Optional(Number),
--:     MaxBearers = Optional(Number),
--:     MaxActiveBearers = Optional(Number),
--:     MaxActiveMultiplexedBearers = Optional(Number),
--:     Manufacturer = Optional(String),
--:     Model = Optional(String),
--:     Revision = Optional(String),
--:     CarrierConfiguration = Optional(String),
--:     CarrierConfigurationRevision = Optional(String),
--:     HardwareRevision = Optional(String),
--:     DeviceIdentifier = Optional(String),
--:     Device = Optional(String),
--:     Physdev = Optional(String),
--:     Drivers = Optional(List(String)),
--:     Plugin = Optional(String),
--:     PrimaryPort = Optional(String),
--:     Ports = Optional(List(Struct_su)),
--:     EquipmentIdentifier = Optional(String),
--:     UnlockRequired = Optional(Number),
--:     UnlockRetries = Optional(Map(Number, Number)),
--:     State = Optional(Number),
--:     StateFailedReason = Optional(Number),
--:     AccessTechnologies = Optional(Number),
--:     SignalQuality = Optional(Struct_ub),
--:     OwnNumbers = Optional(List(String)),
--:     PowerState = Optional(Number),
--:     SupportedModes = Optional(List(Struct_uu)),
--:     CurrentModes = Optional(Struct_uu),
--:     SupportedBands = Optional(List(Number)),
--:     CurrentBands = Optional(List(Number)),
--:     SupportedIpFamilies = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}
local writing = {}

function reading.ao(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.reading.o)
	--: is(list, List(String))
	return list
end

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.reading.s, values.read_variant)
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

function reading.au(from)
	--: is(from, wire.Reader)
	--: returns(List(Number))
	local list = wire.items(from, 4, calls.reading.u)
	--: is(list, List(Number))
	return list
end

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.reading.s)
	--: is(list, List(String))
	return list
end

function reading.SsuE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_su)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:u() }
	--: is(struct, Struct_su)
	return struct
end

function reading.aSsuE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_su))
	local list = wire.items(from, 8, reading.SsuE)
	--: is(list, List(Struct_su))
	return list
end

function reading.aDuuE(from)
	--: is(from, wire.Reader)
	--: returns(Map(Number, Number))
	local map = wire.map(from, calls.reading.u, calls.reading.u)
	--: is(map, Map(Number, Number))
	return map
end

function reading.SubE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ub)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:b() }
	--: is(struct, Struct_ub)
	return struct
end

function reading.SuuE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_uu)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:u() }
	--: is(struct, Struct_uu)
	return struct
end

function reading.aSuuE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_uu))
	local list = wire.items(from, 8, reading.SuuE)
	--: is(list, List(Struct_uu))
	return list
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function writing.SuuE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_uu)
	--: returns()
	to:struct()
	to:u(value.item1)
	to:u(value.item2)
end

function writing.au(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Number))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.u)
end

function call.Enable(object, enable, options, done)
	--: is(object, services.Object)
	--: is(enable, Boolean)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Enable", signature = "b", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(enable)
	end }, "", calls.nothing, done)
end

function call.ListBearers(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(ListBearersAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListBearers", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ao", function(from)
		--: is(from, wire.Reader)
		local all = { bearers = reading.ao(from) }
		--: is(all, ListBearersAnswer)
		return all
	end, done)
end

function call.CreateBearer(object, properties, options, done)
	--: is(object, services.Object)
	--: is(properties, Map(String, values.Variant))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(CreateBearerAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreateBearer", signature = "a{sv}", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, properties)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, CreateBearerAnswer)
		return all
	end, done)
end

function call.DeleteBearer(object, bearer, options, done)
	--: is(object, services.Object)
	--: is(bearer, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DeleteBearer", signature = "o", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(bearer)
	end }, "", calls.nothing, done)
end

function call.Reset(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Reset", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.nothing, done)
end

function call.FactoryReset(object, code, options, done)
	--: is(object, services.Object)
	--: is(code, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "FactoryReset", signature = "s", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(code)
	end }, "", calls.nothing, done)
end

function call.SetPowerState(object, state, options, done)
	--: is(object, services.Object)
	--: is(state, Number)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetPowerState", signature = "u", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(state)
	end }, "", calls.nothing, done)
end

function call.SetCurrentCapabilities(object, capabilities, options, done)
	--: is(object, services.Object)
	--: is(capabilities, Number)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetCurrentCapabilities", signature = "u", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(capabilities)
	end }, "", calls.nothing, done)
end

function call.SetCurrentModes(object, modes, options, done)
	--: is(object, services.Object)
	--: is(modes, Struct_uu)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetCurrentModes", signature = "(uu)", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.SuuE(to, modes)
	end }, "", calls.nothing, done)
end

function call.SetCurrentBands(object, bands, options, done)
	--: is(object, services.Object)
	--: is(bands, List(Number))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetCurrentBands", signature = "au", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.au(to, bands)
	end }, "", calls.nothing, done)
end

function call.SetPrimarySimSlot(object, sim_slot, options, done)
	--: is(object, services.Object)
	--: is(sim_slot, Number)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetPrimarySimSlot", signature = "u", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(sim_slot)
	end }, "", calls.nothing, done)
end

function call.GetCellInfo(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(GetCellInfoAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetCellInfo", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "aa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { cell_info = reading.aaDsvE(from) }
		--: is(all, GetCellInfoAnswer)
		return all
	end, done)
end

function call.Command(object, cmd, timeout, options, done)
	--: is(object, services.Object)
	--: is(cmd, String)
	--: is(timeout, Number)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(CommandAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Command", signature = "su", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(cmd)
		to:u(timeout)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:s() }
		--: is(all, CommandAnswer)
		return all
	end, done)
end

function hear.StateChanged(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(StateChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "StateChanged", "iiu", function(from)
		--: is(from, wire.Reader)
		local all = { old = from:i(), new = from:i(), reason = from:u() }
		--: is(all, StateChangedSignal)
		return all
	end, heard)
end

function read.Sim(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Sim", "o", calls.reading.o, options, done)
end

function read.SimSlots(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SimSlots", "ao", reading.ao, options, done)
end

function read.PrimarySimSlot(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PrimarySimSlot", "u", calls.reading.u, options, done)
end

function read.Bearers(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Bearers", "ao", reading.ao, options, done)
end

function read.SupportedCapabilities(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Number)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupportedCapabilities", "au", reading.au, options, done)
end

function read.CurrentCapabilities(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CurrentCapabilities", "u", calls.reading.u, options, done)
end

function read.MaxBearers(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MaxBearers", "u", calls.reading.u, options, done)
end

function read.MaxActiveBearers(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MaxActiveBearers", "u", calls.reading.u, options, done)
end

function read.MaxActiveMultiplexedBearers(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MaxActiveMultiplexedBearers", "u", calls.reading.u, options, done)
end

function read.Manufacturer(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Manufacturer", "s", calls.reading.s, options, done)
end

function read.Model(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Model", "s", calls.reading.s, options, done)
end

function read.Revision(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Revision", "s", calls.reading.s, options, done)
end

function read.CarrierConfiguration(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CarrierConfiguration", "s", calls.reading.s, options, done)
end

function read.CarrierConfigurationRevision(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CarrierConfigurationRevision", "s", calls.reading.s, options, done)
end

function read.HardwareRevision(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HardwareRevision", "s", calls.reading.s, options, done)
end

function read.DeviceIdentifier(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DeviceIdentifier", "s", calls.reading.s, options, done)
end

function read.Device(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Device", "s", calls.reading.s, options, done)
end

function read.Physdev(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Physdev", "s", calls.reading.s, options, done)
end

function read.Drivers(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Drivers", "as", reading.as, options, done)
end

function read.Plugin(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Plugin", "s", calls.reading.s, options, done)
end

function read.PrimaryPort(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PrimaryPort", "s", calls.reading.s, options, done)
end

function read.Ports(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_su)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Ports", "a(su)", reading.aSsuE, options, done)
end

function read.EquipmentIdentifier(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EquipmentIdentifier", "s", calls.reading.s, options, done)
end

function read.UnlockRequired(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UnlockRequired", "u", calls.reading.u, options, done)
end

function read.UnlockRetries(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Map(Number, Number)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UnlockRetries", "a{uu}", reading.aDuuE, options, done)
end

function read.State(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "State", "i", calls.reading.i, options, done)
end

function read.StateFailedReason(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StateFailedReason", "u", calls.reading.u, options, done)
end

function read.AccessTechnologies(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AccessTechnologies", "u", calls.reading.u, options, done)
end

function read.SignalQuality(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Struct_ub), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SignalQuality", "(ub)", reading.SubE, options, done)
end

function read.OwnNumbers(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OwnNumbers", "as", reading.as, options, done)
end

function read.PowerState(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PowerState", "u", calls.reading.u, options, done)
end

function read.SupportedModes(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Struct_uu)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupportedModes", "a(uu)", reading.aSuuE, options, done)
end

function read.CurrentModes(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Struct_uu), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CurrentModes", "(uu)", reading.SuuE, options, done)
end

function read.SupportedBands(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Number)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupportedBands", "au", reading.au, options, done)
end

function read.CurrentBands(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(Number)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CurrentBands", "au", reading.au, options, done)
end

function read.SupportedIpFamilies(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupportedIpFamilies", "u", calls.reading.u, options, done)
end

local ROWS = {
	["Sim"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Sim = from:o()
	end },
	["SimSlots"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SimSlots = reading.ao(from)
	end },
	["PrimarySimSlot"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PrimarySimSlot = from:u()
	end },
	["Bearers"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Bearers = reading.ao(from)
	end },
	["SupportedCapabilities"] = { signature = "au", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupportedCapabilities = reading.au(from)
	end },
	["CurrentCapabilities"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CurrentCapabilities = from:u()
	end },
	["MaxBearers"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MaxBearers = from:u()
	end },
	["MaxActiveBearers"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MaxActiveBearers = from:u()
	end },
	["MaxActiveMultiplexedBearers"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MaxActiveMultiplexedBearers = from:u()
	end },
	["Manufacturer"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Manufacturer = from:s()
	end },
	["Model"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Model = from:s()
	end },
	["Revision"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Revision = from:s()
	end },
	["CarrierConfiguration"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CarrierConfiguration = from:s()
	end },
	["CarrierConfigurationRevision"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CarrierConfigurationRevision = from:s()
	end },
	["HardwareRevision"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HardwareRevision = from:s()
	end },
	["DeviceIdentifier"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DeviceIdentifier = from:s()
	end },
	["Device"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Device = from:s()
	end },
	["Physdev"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Physdev = from:s()
	end },
	["Drivers"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Drivers = reading.as(from)
	end },
	["Plugin"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Plugin = from:s()
	end },
	["PrimaryPort"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PrimaryPort = from:s()
	end },
	["Ports"] = { signature = "a(su)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Ports = reading.aSsuE(from)
	end },
	["EquipmentIdentifier"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EquipmentIdentifier = from:s()
	end },
	["UnlockRequired"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UnlockRequired = from:u()
	end },
	["UnlockRetries"] = { signature = "a{uu}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UnlockRetries = reading.aDuuE(from)
	end },
	["State"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.State = from:i()
	end },
	["StateFailedReason"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StateFailedReason = from:u()
	end },
	["AccessTechnologies"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AccessTechnologies = from:u()
	end },
	["SignalQuality"] = { signature = "(ub)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SignalQuality = reading.SubE(from)
	end },
	["OwnNumbers"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OwnNumbers = reading.as(from)
	end },
	["PowerState"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PowerState = from:u()
	end },
	["SupportedModes"] = { signature = "a(uu)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupportedModes = reading.aSuuE(from)
	end },
	["CurrentModes"] = { signature = "(uu)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CurrentModes = reading.SuuE(from)
	end },
	["SupportedBands"] = { signature = "au", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupportedBands = reading.au(from)
	end },
	["CurrentBands"] = { signature = "au", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CurrentBands = reading.au(from)
	end },
	["SupportedIpFamilies"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupportedIpFamilies = from:u()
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
		Sim = calls.newer(all.Sim, old.Sim),
		SimSlots = calls.newer(all.SimSlots, old.SimSlots),
		PrimarySimSlot = calls.newer(all.PrimarySimSlot, old.PrimarySimSlot),
		Bearers = calls.newer(all.Bearers, old.Bearers),
		SupportedCapabilities = calls.newer(all.SupportedCapabilities, old.SupportedCapabilities),
		CurrentCapabilities = calls.newer(all.CurrentCapabilities, old.CurrentCapabilities),
		MaxBearers = calls.newer(all.MaxBearers, old.MaxBearers),
		MaxActiveBearers = calls.newer(all.MaxActiveBearers, old.MaxActiveBearers),
		MaxActiveMultiplexedBearers = calls.newer(all.MaxActiveMultiplexedBearers, old.MaxActiveMultiplexedBearers),
		Manufacturer = calls.newer(all.Manufacturer, old.Manufacturer),
		Model = calls.newer(all.Model, old.Model),
		Revision = calls.newer(all.Revision, old.Revision),
		CarrierConfiguration = calls.newer(all.CarrierConfiguration, old.CarrierConfiguration),
		CarrierConfigurationRevision = calls.newer(all.CarrierConfigurationRevision, old.CarrierConfigurationRevision),
		HardwareRevision = calls.newer(all.HardwareRevision, old.HardwareRevision),
		DeviceIdentifier = calls.newer(all.DeviceIdentifier, old.DeviceIdentifier),
		Device = calls.newer(all.Device, old.Device),
		Physdev = calls.newer(all.Physdev, old.Physdev),
		Drivers = calls.newer(all.Drivers, old.Drivers),
		Plugin = calls.newer(all.Plugin, old.Plugin),
		PrimaryPort = calls.newer(all.PrimaryPort, old.PrimaryPort),
		Ports = calls.newer(all.Ports, old.Ports),
		EquipmentIdentifier = calls.newer(all.EquipmentIdentifier, old.EquipmentIdentifier),
		UnlockRequired = calls.newer(all.UnlockRequired, old.UnlockRequired),
		UnlockRetries = calls.newer(all.UnlockRetries, old.UnlockRetries),
		State = calls.newer(all.State, old.State),
		StateFailedReason = calls.newer(all.StateFailedReason, old.StateFailedReason),
		AccessTechnologies = calls.newer(all.AccessTechnologies, old.AccessTechnologies),
		SignalQuality = calls.newer(all.SignalQuality, old.SignalQuality),
		OwnNumbers = calls.newer(all.OwnNumbers, old.OwnNumbers),
		PowerState = calls.newer(all.PowerState, old.PowerState),
		SupportedModes = calls.newer(all.SupportedModes, old.SupportedModes),
		CurrentModes = calls.newer(all.CurrentModes, old.CurrentModes),
		SupportedBands = calls.newer(all.SupportedBands, old.SupportedBands),
		CurrentBands = calls.newer(all.CurrentBands, old.CurrentBands),
		SupportedIpFamilies = calls.newer(all.SupportedIpFamilies, old.SupportedIpFamilies)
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

return { call = call, read = read, hear = hear, NAME = NAME, follow = follow }
