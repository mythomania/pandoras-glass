-- org.freedesktop.Secret.Collection, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.Secret.Collection.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.Secret.Collection"

--: DeleteAnswer = { prompt = String }
--: SearchItemsAnswer = { results = List(String) }
--: Struct_oayays = { item1 = String, item2 = String, item3 = String, item4 = String }
--: CreateItemAnswer = { item = String, prompt = String }
--: ItemCreatedSignal = { item = String }
--: ItemDeletedSignal = { item = String }
--: ItemChangedSignal = { item = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Items = Optional(List(String)),
--:     Label = Optional(String),
--:     Locked = Optional(Boolean),
--:     Created = Optional(wire.Integer64),
--:     Modified = Optional(wire.Integer64) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local write = {}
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

function writing.aDssE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, String))
	--: returns()
	wire.write_map(to, value, calls.writing.s, calls.writing.s)
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function writing.SoayaysE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_oayays)
	--: returns()
	to:struct()
	to:o(value.item1)
	to:ay(value.item2)
	to:ay(value.item3)
	to:s(value.item4)
end

function call.Delete(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DeleteAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Delete", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { prompt = from:o() }
		--: is(all, DeleteAnswer)
		return all
	end, done)
end

function call.SearchItems(object, attributes, options, done)
	--: is(object, services.ObjectProxy)
	--: is(attributes, Map(String, String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(SearchItemsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SearchItems", signature = "a{ss}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDssE(to, attributes)
	end }, "ao", function(from)
		--: is(from, wire.Reader)
		local all = { results = reading.ao(from) }
		--: is(all, SearchItemsAnswer)
		return all
	end, done)
end

function call.CreateItem(object, properties, secret, replace, options, done)
	--: is(object, services.ObjectProxy)
	--: is(properties, Map(String, values.Variant))
	--: is(secret, Struct_oayays)
	--: is(replace, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CreateItemAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreateItem", signature = "a{sv}(oayays)b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, properties)
		writing.SoayaysE(to, secret)
		to:b(replace)
	end }, "oo", function(from)
		--: is(from, wire.Reader)
		local all = { item = from:o(), prompt = from:o() }
		--: is(all, CreateItemAnswer)
		return all
	end, done)
end

function hear.ItemCreated(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ItemCreatedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "ItemCreated", "o", function(from)
		--: is(from, wire.Reader)
		local all = { item = from:o() }
		--: is(all, ItemCreatedSignal)
		return all
	end, heard)
end

function hear.ItemDeleted(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ItemDeletedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "ItemDeleted", "o", function(from)
		--: is(from, wire.Reader)
		local all = { item = from:o() }
		--: is(all, ItemDeletedSignal)
		return all
	end, heard)
end

function hear.ItemChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ItemChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "ItemChanged", "o", function(from)
		--: is(from, wire.Reader)
		local all = { item = from:o() }
		--: is(all, ItemChangedSignal)
		return all
	end, heard)
end

function read.Items(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Items", "ao", reading.ao, options, done)
end

function read.Label(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Label", "s", calls.readers.s, options, done)
end

function write.Label(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "Label", "s", function(to)
		--: is(to, wire.Writer)
		to:s(value)
	end, options, done)
end

function read.Locked(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Locked", "b", calls.readers.b, options, done)
end

function read.Created(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Created", "t", calls.readers.t, options, done)
end

function read.Modified(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Modified", "t", calls.readers.t, options, done)
end

local ROWS = {
	["Items"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Items = reading.ao(from)
	end },
	["Label"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Label = from:s()
	end },
	["Locked"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Locked = from:b()
	end },
	["Created"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Created = from:t()
	end },
	["Modified"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Modified = from:t()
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
		Items = calls.newer(all.Items, old.Items),
		Label = calls.newer(all.Label, old.Label),
		Locked = calls.newer(all.Locked, old.Locked),
		Created = calls.newer(all.Created, old.Created),
		Modified = calls.newer(all.Modified, old.Modified)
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
