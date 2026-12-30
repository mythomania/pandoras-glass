-- org.freedesktop.Secret.Item, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.Secret.Item.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.Secret.Item"

--: DeleteAnswer = { Prompt = String }
--: Struct_oayays = { item1 = String, item2 = String, item3 = String, item4 = String }
--: GetSecretAnswer = { secret = Struct_oayays }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Locked = Optional(Boolean),
--:     Attributes = Optional(Map(String, String)),
--:     Label = Optional(String),
--:     Created = Optional(wire.Integer64),
--:     Modified = Optional(wire.Integer64) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local write = {}
local reading = {}
local writing = {}

function reading.SoayaysE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_oayays)
	from:struct()
	local struct = { item1 = from:o(), item2 = from:ay(), item3 = from:ay(), item4 = from:s() }
	--: is(struct, Struct_oayays)
	return struct
end

function reading.aDssE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, String))
	local map = wire.map(from, calls.readers.s, calls.readers.s)
	--: is(map, Map(String, String))
	return map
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

function writing.aDssE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, String))
	--: returns()
	wire.write_map(to, value, calls.writing.s, calls.writing.s)
end

function call.Delete(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DeleteAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Delete", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { Prompt = from:o() }
		--: is(all, DeleteAnswer)
		return all
	end, done)
end

function call.GetSecret(object, session, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetSecretAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetSecret", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session)
	end }, "(oayays)", function(from)
		--: is(from, wire.Reader)
		local all = { secret = reading.SoayaysE(from) }
		--: is(all, GetSecretAnswer)
		return all
	end, done)
end

function call.SetSecret(object, secret, options, done)
	--: is(object, services.ObjectProxy)
	--: is(secret, Struct_oayays)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetSecret", signature = "(oayays)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.SoayaysE(to, secret)
	end }, "", calls.read_empty_reply, done)
end

function read.Locked(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Locked", "b", calls.readers.b, options, done)
end

function read.Attributes(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(String, String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Attributes", "a{ss}", reading.aDssE, options, done)
end

function write.Attributes(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Map(String, String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "Attributes", "a{ss}", function(to)
		--: is(to, wire.Writer)
		writing.aDssE(to, value)
	end, options, done)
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
	["Locked"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Locked = from:b()
	end },
	["Attributes"] = { signature = "a{ss}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Attributes = reading.aDssE(from)
	end },
	["Label"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Label = from:s()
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
		Locked = calls.newer(all.Locked, old.Locked),
		Attributes = calls.newer(all.Attributes, old.Attributes),
		Label = calls.newer(all.Label, old.Label),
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

return { call = call, read = read, write = write, NAME = NAME, follow = follow }
