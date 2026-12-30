-- org.bluez.GattDescriptor1, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.bluez.GattDescriptor1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.bluez.GattDescriptor1"

--: ReadValueAnswer = { value = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Handle = Optional(Number),
--:     UUID = Optional(String),
--:     Characteristic = Optional(String),
--:     Value = Optional(String) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local writing = {}

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.ReadValue(object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReadValueAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReadValue", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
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
	--: is(object, services.ObjectProxy)
	--: is(value, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "WriteValue", signature = "aya{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:ay(value)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function read.Handle(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Handle", "q", calls.readers.q, options, done)
end

function read.UUID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UUID", "s", calls.readers.s, options, done)
end

function read.Characteristic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Characteristic", "o", calls.readers.o, options, done)
end

function read.Value(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Value", "ay", calls.readers.ay, options, done)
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
	["Characteristic"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Characteristic = from:o()
	end },
	["Value"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Value = from:ay()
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
		Characteristic = calls.newer(all.Characteristic, old.Characteristic),
		Value = calls.newer(all.Value, old.Value)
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
