-- org.freedesktop.ModemManager1.Modem.CellBroadcast, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.ModemManager1.Modem.CellBroadcast.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.ModemManager1.Modem.CellBroadcast"

--: ListAnswer = { result = List(String) }
--: Struct_uu = { item1 = Number, item2 = Number }
--: AddedSignal = { path = String }
--: DeletedSignal = { path = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { CellBroadcasts = Optional(List(String)),
--:     Channels = Optional(List(Struct_uu)) }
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

function writing.SuuE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_uu)
	--: returns()
	to:struct()
	to:u(value.item1)
	to:u(value.item2)
end

function writing.aSuuE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_uu))
	--: returns()
	wire.write_items(to, 8, value, writing.SuuE)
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

function call.SetChannels(object, channels, options, done)
	--: is(object, services.ObjectProxy)
	--: is(channels, List(Struct_uu))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetChannels", signature = "a(uu)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aSuuE(to, channels)
	end }, "", calls.read_empty_reply, done)
end

function hear.Added(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(AddedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Added", "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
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

function read.CellBroadcasts(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CellBroadcasts", "ao", reading.ao, options, done)
end

function read.Channels(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_uu)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Channels", "a(uu)", reading.aSuuE, options, done)
end

local ROWS = {
	["CellBroadcasts"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CellBroadcasts = reading.ao(from)
	end },
	["Channels"] = { signature = "a(uu)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Channels = reading.aSuuE(from)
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
		CellBroadcasts = calls.newer(all.CellBroadcasts, old.CellBroadcasts),
		Channels = calls.newer(all.Channels, old.Channels)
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
