-- org.freedesktop.ModemManager1.Modem.Messaging, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.ModemManager1.Modem.Messaging.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.ModemManager1.Modem.Messaging"

--: ListAnswer = { result = List(String) }
--: CreateAnswer = { path = String }
--: AddedSignal = { path = String, received = Boolean }
--: DeletedSignal = { path = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Messages = Optional(List(String)),
--:     SupportedStorages = Optional(List(Number)),
--:     DefaultStorage = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}
local writing = {}

function reading.ao(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.o)
	--: is(list, List(String))
	return list
end

function reading.au(from)
	--: is(from, wire.Reader)
	--: returns(List(Number))
	local list = wire.items(from, 4, calls.readers.u)
	--: is(list, List(Number))
	return list
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.List(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "List", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ao", function(from)
		--: is(from, wire.Reader)
		local all = { result = reading.ao(from) }
		--: is(all, ListAnswer)
		return all
	end, done)
end

function call.SetDefaultStorage(object, storage, options, done)
	--: is(object, services.ObjectProxy)
	--: is(storage, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetDefaultStorage", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(storage)
	end }, "", calls.read_empty_reply, done)
end

function call.Delete(object, path, options, done)
	--: is(object, services.ObjectProxy)
	--: is(path, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Delete", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(path)
	end }, "", calls.read_empty_reply, done)
end

function call.Create(object, properties, options, done)
	--: is(object, services.ObjectProxy)
	--: is(properties, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CreateAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Create", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, properties)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, CreateAnswer)
		return all
	end, done)
end

function hear.Added(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(AddedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Added", "ob", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o(), received = from:b() }
		--: is(all, AddedSignal)
		return all
	end, heard)
end

function hear.Deleted(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(DeletedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Deleted", "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, DeletedSignal)
		return all
	end, heard)
end

function read.Messages(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Messages", "ao", reading.ao, options, done)
end

function read.SupportedStorages(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Number)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupportedStorages", "au", reading.au, options, done)
end

function read.DefaultStorage(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultStorage", "u", calls.readers.u, options, done)
end

local ROWS = {
	["Messages"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Messages = reading.ao(from)
	end },
	["SupportedStorages"] = { signature = "au", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupportedStorages = reading.au(from)
	end },
	["DefaultStorage"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultStorage = from:u()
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
		Messages = calls.newer(all.Messages, old.Messages),
		SupportedStorages = calls.newer(all.SupportedStorages, old.SupportedStorages),
		DefaultStorage = calls.newer(all.DefaultStorage, old.DefaultStorage)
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

return { call = call, read = read, hear = hear, NAME = NAME, follow = follow }
