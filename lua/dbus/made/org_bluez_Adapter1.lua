-- org.bluez.Adapter1, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.bluez.Adapter1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.bluez.Adapter1"

--: GetDiscoveryFiltersAnswer = { filters = List(String) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Address = Optional(String),
--:     AddressType = Optional(String),
--:     Name = Optional(String),
--:     Alias = Optional(String),
--:     Class = Optional(Number),
--:     Connectable = Optional(Boolean),
--:     Powered = Optional(Boolean),
--:     PowerState = Optional(String),
--:     Discoverable = Optional(Boolean),
--:     DiscoverableTimeout = Optional(Number),
--:     Pairable = Optional(Boolean),
--:     PairableTimeout = Optional(Number),
--:     Discovering = Optional(Boolean),
--:     UUIDs = Optional(List(String)),
--:     Modalias = Optional(String),
--:     Roles = Optional(List(String)),
--:     ExperimentalFeatures = Optional(List(String)),
--:     Manufacturer = Optional(Number),
--:     Version = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local write = {}
local reading = {}
local writing = {}

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.StartDiscovery(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "StartDiscovery", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.SetDiscoveryFilter(object, properties, options, done)
	--: is(object, services.ObjectProxy)
	--: is(properties, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetDiscoveryFilter", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, properties)
	end }, "", calls.read_empty_reply, done)
end

function call.StopDiscovery(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "StopDiscovery", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.RemoveDevice(object, device, options, done)
	--: is(object, services.ObjectProxy)
	--: is(device, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RemoveDevice", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(device)
	end }, "", calls.read_empty_reply, done)
end

function call.GetDiscoveryFilters(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetDiscoveryFiltersAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetDiscoveryFilters", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { filters = reading.as(from) }
		--: is(all, GetDiscoveryFiltersAnswer)
		return all
	end, done)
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

function read.Connectable(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Connectable", "b", calls.readers.b, options, done)
end

function write.Connectable(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "Connectable", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

function read.Powered(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Powered", "b", calls.readers.b, options, done)
end

function write.Powered(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "Powered", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

function read.PowerState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PowerState", "s", calls.readers.s, options, done)
end

function read.Discoverable(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Discoverable", "b", calls.readers.b, options, done)
end

function write.Discoverable(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "Discoverable", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

function read.DiscoverableTimeout(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DiscoverableTimeout", "u", calls.readers.u, options, done)
end

function write.DiscoverableTimeout(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "DiscoverableTimeout", "u", function(to)
		--: is(to, wire.Writer)
		to:u(value)
	end, options, done)
end

function read.Pairable(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Pairable", "b", calls.readers.b, options, done)
end

function write.Pairable(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "Pairable", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

function read.PairableTimeout(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PairableTimeout", "u", calls.readers.u, options, done)
end

function write.PairableTimeout(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "PairableTimeout", "u", function(to)
		--: is(to, wire.Writer)
		to:u(value)
	end, options, done)
end

function read.Discovering(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Discovering", "b", calls.readers.b, options, done)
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

function read.Roles(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Roles", "as", reading.as, options, done)
end

function read.ExperimentalFeatures(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ExperimentalFeatures", "as", reading.as, options, done)
end

function read.Manufacturer(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Manufacturer", "q", calls.readers.q, options, done)
end

function read.Version(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Version", "y", calls.readers.y, options, done)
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
	["Connectable"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Connectable = from:b()
	end },
	["Powered"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Powered = from:b()
	end },
	["PowerState"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PowerState = from:s()
	end },
	["Discoverable"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Discoverable = from:b()
	end },
	["DiscoverableTimeout"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DiscoverableTimeout = from:u()
	end },
	["Pairable"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Pairable = from:b()
	end },
	["PairableTimeout"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PairableTimeout = from:u()
	end },
	["Discovering"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Discovering = from:b()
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
	["Roles"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Roles = reading.as(from)
	end },
	["ExperimentalFeatures"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ExperimentalFeatures = reading.as(from)
	end },
	["Manufacturer"] = { signature = "q", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Manufacturer = from:q()
	end },
	["Version"] = { signature = "y", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Version = from:y()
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
		Connectable = calls.newer(all.Connectable, old.Connectable),
		Powered = calls.newer(all.Powered, old.Powered),
		PowerState = calls.newer(all.PowerState, old.PowerState),
		Discoverable = calls.newer(all.Discoverable, old.Discoverable),
		DiscoverableTimeout = calls.newer(all.DiscoverableTimeout, old.DiscoverableTimeout),
		Pairable = calls.newer(all.Pairable, old.Pairable),
		PairableTimeout = calls.newer(all.PairableTimeout, old.PairableTimeout),
		Discovering = calls.newer(all.Discovering, old.Discovering),
		UUIDs = calls.newer(all.UUIDs, old.UUIDs),
		Modalias = calls.newer(all.Modalias, old.Modalias),
		Roles = calls.newer(all.Roles, old.Roles),
		ExperimentalFeatures = calls.newer(all.ExperimentalFeatures, old.ExperimentalFeatures),
		Manufacturer = calls.newer(all.Manufacturer, old.Manufacturer),
		Version = calls.newer(all.Version, old.Version)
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

return { call = call, read = read, write = write, NAME = NAME, follow = follow }
