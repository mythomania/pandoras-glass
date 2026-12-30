-- org.freedesktop.Secret.Service, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.Secret.Service.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.Secret.Service"

--: OpenSessionAnswer = { output = values.Variant, result = String }
--: CreateCollectionAnswer = { collection = String, prompt = String }
--: SearchItemsAnswer = { unlocked = List(String), locked = List(String) }
--: UnlockAnswer = { unlocked = List(String), prompt = String }
--: LockAnswer = { locked = List(String), Prompt = String }
--: Struct_oayays = { item1 = String, item2 = String, item3 = String, item4 = String }
--: GetSecretsAnswer = { secrets = Map(String, Struct_oayays) }
--: ReadAliasAnswer = { collection = String }
--: CollectionCreatedSignal = { collection = String }
--: CollectionDeletedSignal = { collection = String }
--: CollectionChangedSignal = { collection = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Collections = Optional(List(String)) }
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

function reading.SoayaysE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_oayays)
	from:struct()
	local struct = { item1 = from:o(), item2 = from:ay(), item3 = from:ay(), item4 = from:s() }
	--: is(struct, Struct_oayays)
	return struct
end

function reading.aDoSoayaysEE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, Struct_oayays))
	local map = wire.map(from, calls.readers.o, reading.SoayaysE)
	--: is(map, Map(String, Struct_oayays))
	return map
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function writing.aDssE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, String))
	--: returns()
	wire.write_map(to, value, calls.writing.s, calls.writing.s)
end

function writing.ao(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.o)
end

function call.OpenSession(object, algorithm, input, options, done)
	--: is(object, services.ObjectProxy)
	--: is(algorithm, String)
	--: is(input, values.Variant)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(OpenSessionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "OpenSession", signature = "sv", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(algorithm)
		values.write_variant(to, input)
	end }, "vo", function(from)
		--: is(from, wire.Reader)
		local all = { output = values.read_variant(from), result = from:o() }
		--: is(all, OpenSessionAnswer)
		return all
	end, done)
end

function call.CreateCollection(object, properties, alias, options, done)
	--: is(object, services.ObjectProxy)
	--: is(properties, Map(String, values.Variant))
	--: is(alias, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CreateCollectionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreateCollection", signature = "a{sv}s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, properties)
		to:s(alias)
	end }, "oo", function(from)
		--: is(from, wire.Reader)
		local all = { collection = from:o(), prompt = from:o() }
		--: is(all, CreateCollectionAnswer)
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
	end }, "aoao", function(from)
		--: is(from, wire.Reader)
		local all = { unlocked = reading.ao(from), locked = reading.ao(from) }
		--: is(all, SearchItemsAnswer)
		return all
	end, done)
end

function call.Unlock(object, objects, options, done)
	--: is(object, services.ObjectProxy)
	--: is(objects, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(UnlockAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Unlock", signature = "ao", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.ao(to, objects)
	end }, "aoo", function(from)
		--: is(from, wire.Reader)
		local all = { unlocked = reading.ao(from), prompt = from:o() }
		--: is(all, UnlockAnswer)
		return all
	end, done)
end

function call.Lock(object, objects, options, done)
	--: is(object, services.ObjectProxy)
	--: is(objects, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(LockAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Lock", signature = "ao", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.ao(to, objects)
	end }, "aoo", function(from)
		--: is(from, wire.Reader)
		local all = { locked = reading.ao(from), Prompt = from:o() }
		--: is(all, LockAnswer)
		return all
	end, done)
end

function call.GetSecrets(object, items, session, options, done)
	--: is(object, services.ObjectProxy)
	--: is(items, List(String))
	--: is(session, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetSecretsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetSecrets", signature = "aoo", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.ao(to, items)
		to:o(session)
	end }, "a{o(oayays)}", function(from)
		--: is(from, wire.Reader)
		local all = { secrets = reading.aDoSoayaysEE(from) }
		--: is(all, GetSecretsAnswer)
		return all
	end, done)
end

function call.ReadAlias(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReadAliasAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReadAlias", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { collection = from:o() }
		--: is(all, ReadAliasAnswer)
		return all
	end, done)
end

function call.SetAlias(object, name, collection, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(collection, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetAlias", signature = "so", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:o(collection)
	end }, "", calls.read_empty_reply, done)
end

function hear.CollectionCreated(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(CollectionCreatedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "CollectionCreated", "o", function(from)
		--: is(from, wire.Reader)
		local all = { collection = from:o() }
		--: is(all, CollectionCreatedSignal)
		return all
	end, heard)
end

function hear.CollectionDeleted(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(CollectionDeletedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "CollectionDeleted", "o", function(from)
		--: is(from, wire.Reader)
		local all = { collection = from:o() }
		--: is(all, CollectionDeletedSignal)
		return all
	end, heard)
end

function hear.CollectionChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(CollectionChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "CollectionChanged", "o", function(from)
		--: is(from, wire.Reader)
		local all = { collection = from:o() }
		--: is(all, CollectionChangedSignal)
		return all
	end, heard)
end

function read.Collections(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Collections", "ao", reading.ao, options, done)
end

local ROWS = {
	["Collections"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Collections = reading.ao(from)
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
		Collections = calls.newer(all.Collections, old.Collections)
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
