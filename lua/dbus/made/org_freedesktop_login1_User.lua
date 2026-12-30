-- org.freedesktop.login1.User, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.login1.User.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: State Sessions
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.login1.User"

--: Struct_so = { item1 = String, item2 = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { UID = Optional(Number),
--:     GID = Optional(Number),
--:     Name = Optional(String),
--:     Timestamp = Optional(wire.Integer64),
--:     TimestampMonotonic = Optional(wire.Integer64),
--:     RuntimePath = Optional(String),
--:     Service = Optional(String),
--:     Slice = Optional(String),
--:     Display = Optional(Struct_so),
--:     State = Optional(String),
--:     Sessions = Optional(List(Struct_so)),
--:     IdleHint = Optional(Boolean),
--:     IdleSinceHint = Optional(wire.Integer64),
--:     IdleSinceHintMonotonic = Optional(wire.Integer64),
--:     Linger = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}

function reading.SsoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_so)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:o() }
	--: is(struct, Struct_so)
	return struct
end

function reading.aSsoE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_so))
	local list = wire.items(from, 8, reading.SsoE)
	--: is(list, List(Struct_so))
	return list
end

function call.Terminate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Terminate", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Kill(object, signal_number, options, done)
	--: is(object, services.ObjectProxy)
	--: is(signal_number, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Kill", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(signal_number)
	end }, "", calls.read_empty_reply, done)
end

function read.UID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UID", "u", calls.readers.u, options, done)
end

function read.GID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "GID", "u", calls.readers.u, options, done)
end

function read.Name(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Name", "s", calls.readers.s, options, done)
end

function read.Timestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Timestamp", "t", calls.readers.t, options, done)
end

function read.TimestampMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimestampMonotonic", "t", calls.readers.t, options, done)
end

function read.RuntimePath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RuntimePath", "s", calls.readers.s, options, done)
end

function read.Service(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Service", "s", calls.readers.s, options, done)
end

function read.Slice(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Slice", "s", calls.readers.s, options, done)
end

function read.Display(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_so), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Display", "(so)", reading.SsoE, options, done)
end

function read.State(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "State", "s", calls.readers.s, options, done)
end

function read.Sessions(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_so)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Sessions", "a(so)", reading.aSsoE, options, done)
end

function read.IdleHint(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IdleHint", "b", calls.readers.b, options, done)
end

function read.IdleSinceHint(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IdleSinceHint", "t", calls.readers.t, options, done)
end

function read.IdleSinceHintMonotonic(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IdleSinceHintMonotonic", "t", calls.readers.t, options, done)
end

function read.Linger(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Linger", "b", calls.readers.b, options, done)
end

local ROWS = {
	["UID"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UID = from:u()
	end },
	["GID"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.GID = from:u()
	end },
	["Name"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Name = from:s()
	end },
	["Timestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Timestamp = from:t()
	end },
	["TimestampMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimestampMonotonic = from:t()
	end },
	["RuntimePath"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RuntimePath = from:s()
	end },
	["Service"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Service = from:s()
	end },
	["Slice"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Slice = from:s()
	end },
	["Display"] = { signature = "(so)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Display = reading.SsoE(from)
	end },
	["State"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.State = from:s()
	end },
	["Sessions"] = { signature = "a(so)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Sessions = reading.aSsoE(from)
	end },
	["IdleHint"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IdleHint = from:b()
	end },
	["IdleSinceHint"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IdleSinceHint = from:t()
	end },
	["IdleSinceHintMonotonic"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IdleSinceHintMonotonic = from:t()
	end },
	["Linger"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Linger = from:b()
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
		UID = calls.newer(all.UID, old.UID),
		GID = calls.newer(all.GID, old.GID),
		Name = calls.newer(all.Name, old.Name),
		Timestamp = calls.newer(all.Timestamp, old.Timestamp),
		TimestampMonotonic = calls.newer(all.TimestampMonotonic, old.TimestampMonotonic),
		RuntimePath = calls.newer(all.RuntimePath, old.RuntimePath),
		Service = calls.newer(all.Service, old.Service),
		Slice = calls.newer(all.Slice, old.Slice),
		Display = calls.newer(all.Display, old.Display),
		State = calls.newer(all.State, old.State),
		Sessions = calls.newer(all.Sessions, old.Sessions),
		IdleHint = calls.newer(all.IdleHint, old.IdleHint),
		IdleSinceHint = calls.newer(all.IdleSinceHint, old.IdleSinceHint),
		IdleSinceHintMonotonic = calls.newer(all.IdleSinceHintMonotonic, old.IdleSinceHintMonotonic),
		Linger = calls.newer(all.Linger, old.Linger)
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
