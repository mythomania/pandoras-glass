-- org.bluez.GattCharacteristic1, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.bluez.GattCharacteristic1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.live")
local problems = require("dbus.problems")
local services = require("dbus.service")
local values = require("dbus.values")
local wire = require("dbus.wire")

local NAME = "org.bluez.GattCharacteristic1"

--: ReadValueAnswer = { value = String }
--: AcquireWriteAnswer = { fd = libc.Descriptor, mtu = Number }
--: AcquireNotifyAnswer = { fd = libc.Descriptor, mtu = Number }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Handle = Optional(Number),
--:     UUID = Optional(String),
--:     Service = Optional(String),
--:     Value = Optional(String),
--:     Notifying = Optional(Boolean),
--:     Flags = Optional(List(String)),
--:     WriteAcquired = Optional(Boolean),
--:     NotifyAcquired = Optional(Boolean),
--:     MTU = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.reading.s)
	--: is(list, List(String))
	return list
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.ReadValue(object, options_, options, done)
	--: is(object, services.Object)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(ReadValueAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReadValue", signature = "a{sv}", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "ay", function(from)
		--: is(from, wire.Reader)
		local all = { value = from:ay() }
		--: is(all, ReadValueAnswer)
		return all
	end, done)
end

function call.WriteValue(object, value, options_, options, done)
	--: is(object, services.Object)
	--: is(value, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "WriteValue", signature = "aya{sv}", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:ay(value)
		writing.aDsvE(to, options_)
	end }, "", calls.nothing, done)
end

function call.AcquireWrite(object, options_, options, done)
	--: is(object, services.Object)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(AcquireWriteAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AcquireWrite", signature = "a{sv}", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "hq", function(from)
		--: is(from, wire.Reader)
		local all = { fd = from:h(), mtu = from:q() }
		--: is(all, AcquireWriteAnswer)
		return all
	end, done)
end

function call.AcquireNotify(object, options_, options, done)
	--: is(object, services.Object)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(AcquireNotifyAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AcquireNotify", signature = "a{sv}", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "hq", function(from)
		--: is(from, wire.Reader)
		local all = { fd = from:h(), mtu = from:q() }
		--: is(all, AcquireNotifyAnswer)
		return all
	end, done)
end

function call.StartNotify(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "StartNotify", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.nothing, done)
end

function call.StopNotify(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "StopNotify", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.nothing, done)
end

function read.Handle(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Handle", "q", calls.reading.q, options, done)
end

function read.UUID(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UUID", "s", calls.reading.s, options, done)
end

function read.Service(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Service", "o", calls.reading.o, options, done)
end

function read.Value(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Value", "ay", calls.reading.ay, options, done)
end

function read.Notifying(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Notifying", "b", calls.reading.b, options, done)
end

function read.Flags(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Flags", "as", reading.as, options, done)
end

function read.WriteAcquired(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WriteAcquired", "b", calls.reading.b, options, done)
end

function read.NotifyAcquired(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NotifyAcquired", "b", calls.reading.b, options, done)
end

function read.MTU(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MTU", "q", calls.reading.q, options, done)
end

local ROWS = {
	["Handle"] = { signature = "q", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Handle = from:q()
	end },
	["UUID"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UUID = from:s()
	end },
	["Service"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Service = from:o()
	end },
	["Value"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Value = from:ay()
	end },
	["Notifying"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Notifying = from:b()
	end },
	["Flags"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Flags = reading.as(from)
	end },
	["WriteAcquired"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WriteAcquired = from:b()
	end },
	["NotifyAcquired"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NotifyAcquired = from:b()
	end },
	["MTU"] = { signature = "q", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MTU = from:q()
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
		Handle = calls.newer(all.Handle, old.Handle),
		UUID = calls.newer(all.UUID, old.UUID),
		Service = calls.newer(all.Service, old.Service),
		Value = calls.newer(all.Value, old.Value),
		Notifying = calls.newer(all.Notifying, old.Notifying),
		Flags = calls.newer(all.Flags, old.Flags),
		WriteAcquired = calls.newer(all.WriteAcquired, old.WriteAcquired),
		NotifyAcquired = calls.newer(all.NotifyAcquired, old.NotifyAcquired),
		MTU = calls.newer(all.MTU, old.MTU)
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
