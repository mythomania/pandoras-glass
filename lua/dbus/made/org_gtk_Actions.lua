-- org.gtk.Actions, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.gtk.Actions.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.problems")
local services = require("dbus.service")
local values = require("dbus.values")
local wire = require("dbus.wire")

local NAME = "org.gtk.Actions"

--: ListAnswer = { list = List(String) }
--: Struct_bgav = { item1 = Boolean, item2 = String, item3 = List(values.Variant) }
--: DescribeAnswer = { description = Struct_bgav }
--: DescribeAllAnswer = { descriptions = Map(String, Struct_bgav) }
--: ChangedSignal = { removals = List(String), enable_changes = Map(String, Boolean), state_changes = Map(String, values.Variant), additions = Map(String, Struct_bgav) }

local call = {}
local hear = {}
local reading = {}
local writing = {}

function reading.as(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 4, calls.reading.s)
	--: is(list, List(String))
	return list
end
--: is_function(reading.as, { wire.Reader }, { List(String) })

function reading.av(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 1, values.read_variant)
	--: is(list, List(values.Variant))
	return list
end
--: is_function(reading.av, { wire.Reader }, { List(values.Variant) })

function reading.SbgavE(from)
	--: is(from, wire.Reader)
	from:struct()
	local struct = { item1 = from:b(), item2 = from:g(), item3 = reading.av(from) }
	--: is(struct, Struct_bgav)
	return struct
end
--: is_function(reading.SbgavE, { wire.Reader }, { Struct_bgav })

function reading.aDsSbgavEE(from)
	--: is(from, wire.Reader)
	local map = wire.map(from, calls.reading.s, reading.SbgavE)
	--: is(map, Map(String, Struct_bgav))
	return map
end
--: is_function(reading.aDsSbgavEE, { wire.Reader }, { Map(String, Struct_bgav) })

function reading.aDsbE(from)
	--: is(from, wire.Reader)
	local map = wire.map(from, calls.reading.s, calls.reading.b)
	--: is(map, Map(String, Boolean))
	return map
end
--: is_function(reading.aDsbE, { wire.Reader }, { Map(String, Boolean) })

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	local map = wire.map(from, calls.reading.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end
--: is_function(reading.aDsvE, { wire.Reader }, { Map(String, values.Variant) })

function writing.av(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(values.Variant))
	wire.write_items(to, 1, value, values.write_variant)
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.List(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(ListAnswer), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "List", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { list = reading.as(from) }
		--: is(all, ListAnswer)
		return all
	end, done)
end

function call.Describe(object, action_name, options, done)
	--: is(object, services.Object)
	--: is(action_name, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(DescribeAnswer), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "Describe", signature = "s", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(action_name)
	end }, "(bgav)", function(from)
		--: is(from, wire.Reader)
		local all = { description = reading.SbgavE(from) }
		--: is(all, DescribeAnswer)
		return all
	end, done)
end

function call.DescribeAll(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(DescribeAllAnswer), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "DescribeAll", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a{s(bgav)}", function(from)
		--: is(from, wire.Reader)
		local all = { descriptions = reading.aDsSbgavEE(from) }
		--: is(all, DescribeAllAnswer)
		return all
	end, done)
end

function call.Activate(object, action_name, parameter, platform_data, options, done)
	--: is(object, services.Object)
	--: is(action_name, String)
	--: is(parameter, List(values.Variant))
	--: is(platform_data, Map(String, values.Variant))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "Activate", signature = "sava{sv}", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(action_name)
		writing.av(to, parameter)
		writing.aDsvE(to, platform_data)
	end }, "", calls.nothing, done)
end

function call.SetState(object, action_name, value, platform_data, options, done)
	--: is(object, services.Object)
	--: is(action_name, String)
	--: is(value, values.Variant)
	--: is(platform_data, Map(String, values.Variant))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "SetState", signature = "sva{sv}", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(action_name)
		values.write_variant(to, value)
		writing.aDsvE(to, platform_data)
	end }, "", calls.nothing, done)
end

function hear.Changed(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(ChangedSignal), Optional(problems.Problem) }, {}))
	return calls.hear(object, NAME, "Changed", "asa{sb}a{sv}a{s(bgav)}", function(from)
		--: is(from, wire.Reader)
		local all = { removals = reading.as(from), enable_changes = reading.aDsbE(from), state_changes = reading.aDsvE(from), additions = reading.aDsSbgavEE(from) }
		--: is(all, ChangedSignal)
		return all
	end, heard)
end

return { call = call, hear = hear, NAME = NAME }
