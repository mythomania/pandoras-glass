-- org.freedesktop.UDisks2.PartitionTable, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.UDisks2.PartitionTable.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.UDisks2.PartitionTable"

--: CreatePartitionAnswer = { created_partition = String }
--: CreatePartitionAndFormatAnswer = { created_partition = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Partitions = Optional(List(String)),
--:     Type = Optional(String) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.ao(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.o)
	--: is(list, List(String))
	return list
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.CreatePartition(object, offset, size, type_, name, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(offset, wire.Integer64)
	--: is(size, wire.Integer64)
	--: is(type_, String)
	--: is(name, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CreatePartitionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreatePartition", signature = "ttssa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(offset)
		to:t(size)
		to:s(type_)
		to:s(name)
		writing.aDsvE(to, options_)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { created_partition = from:o() }
		--: is(all, CreatePartitionAnswer)
		return all
	end, done)
end

function call.CreatePartitionAndFormat(object, offset, size, type_, name, options_, format_type, format_options, options, done)
	--: is(object, services.ObjectProxy)
	--: is(offset, wire.Integer64)
	--: is(size, wire.Integer64)
	--: is(type_, String)
	--: is(name, String)
	--: is(options_, Map(String, values.Variant))
	--: is(format_type, String)
	--: is(format_options, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CreatePartitionAndFormatAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreatePartitionAndFormat", signature = "ttssa{sv}sa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(offset)
		to:t(size)
		to:s(type_)
		to:s(name)
		writing.aDsvE(to, options_)
		to:s(format_type)
		writing.aDsvE(to, format_options)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { created_partition = from:o() }
		--: is(all, CreatePartitionAndFormatAnswer)
		return all
	end, done)
end

function read.Partitions(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Partitions", "ao", reading.ao, options, done)
end

function read.Type(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Type", "s", calls.readers.s, options, done)
end

local ROWS = {
	["Partitions"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Partitions = reading.ao(from)
	end },
	["Type"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Type = from:s()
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
		Partitions = calls.newer(all.Partitions, old.Partitions),
		Type = calls.newer(all.Type, old.Type)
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
