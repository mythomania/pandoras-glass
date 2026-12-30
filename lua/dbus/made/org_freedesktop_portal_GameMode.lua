-- org.freedesktop.portal.GameMode, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.portal.GameMode.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.portal.GameMode"

--: QueryStatusAnswer = { result = Number }
--: RegisterGameAnswer = { result = Number }
--: UnregisterGameAnswer = { result = Number }
--: QueryStatusByPidAnswer = { result = Number }
--: RegisterGameByPidAnswer = { result = Number }
--: UnregisterGameByPidAnswer = { result = Number }
--: QueryStatusByPIDFdAnswer = { result = Number }
--: RegisterGameByPIDFdAnswer = { result = Number }
--: UnregisterGameByPIDFdAnswer = { result = Number }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Active = Optional(Boolean),
--:     version = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}

function call.QueryStatus(object, pid, options, done)
	--: is(object, services.ObjectProxy)
	--: is(pid, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(QueryStatusAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "QueryStatus", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(pid)
	end }, "i", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:i() }
		--: is(all, QueryStatusAnswer)
		return all
	end, done)
end

function call.RegisterGame(object, pid, options, done)
	--: is(object, services.ObjectProxy)
	--: is(pid, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RegisterGameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterGame", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(pid)
	end }, "i", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:i() }
		--: is(all, RegisterGameAnswer)
		return all
	end, done)
end

function call.UnregisterGame(object, pid, options, done)
	--: is(object, services.ObjectProxy)
	--: is(pid, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(UnregisterGameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnregisterGame", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(pid)
	end }, "i", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:i() }
		--: is(all, UnregisterGameAnswer)
		return all
	end, done)
end

function call.QueryStatusByPid(object, target, requester, options, done)
	--: is(object, services.ObjectProxy)
	--: is(target, Number)
	--: is(requester, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(QueryStatusByPidAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "QueryStatusByPid", signature = "ii", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(target)
		to:i(requester)
	end }, "i", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:i() }
		--: is(all, QueryStatusByPidAnswer)
		return all
	end, done)
end

function call.RegisterGameByPid(object, target, requester, options, done)
	--: is(object, services.ObjectProxy)
	--: is(target, Number)
	--: is(requester, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RegisterGameByPidAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterGameByPid", signature = "ii", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(target)
		to:i(requester)
	end }, "i", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:i() }
		--: is(all, RegisterGameByPidAnswer)
		return all
	end, done)
end

function call.UnregisterGameByPid(object, target, requester, options, done)
	--: is(object, services.ObjectProxy)
	--: is(target, Number)
	--: is(requester, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(UnregisterGameByPidAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnregisterGameByPid", signature = "ii", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(target)
		to:i(requester)
	end }, "i", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:i() }
		--: is(all, UnregisterGameByPidAnswer)
		return all
	end, done)
end

function call.QueryStatusByPIDFd(object, target, requester, options, done)
	--: is(object, services.ObjectProxy)
	--: is(target, libc.Descriptor)
	--: is(requester, libc.Descriptor)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(QueryStatusByPIDFdAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "QueryStatusByPIDFd", signature = "hh", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(target)
		to:h(requester)
	end }, "i", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:i() }
		--: is(all, QueryStatusByPIDFdAnswer)
		return all
	end, done)
end

function call.RegisterGameByPIDFd(object, target, requester, options, done)
	--: is(object, services.ObjectProxy)
	--: is(target, libc.Descriptor)
	--: is(requester, libc.Descriptor)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RegisterGameByPIDFdAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterGameByPIDFd", signature = "hh", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(target)
		to:h(requester)
	end }, "i", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:i() }
		--: is(all, RegisterGameByPIDFdAnswer)
		return all
	end, done)
end

function call.UnregisterGameByPIDFd(object, target, requester, options, done)
	--: is(object, services.ObjectProxy)
	--: is(target, libc.Descriptor)
	--: is(requester, libc.Descriptor)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(UnregisterGameByPIDFdAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnregisterGameByPIDFd", signature = "hh", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(target)
		to:h(requester)
	end }, "i", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:i() }
		--: is(all, UnregisterGameByPIDFdAnswer)
		return all
	end, done)
end

function read.Active(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Active", "b", calls.readers.b, options, done)
end

function read.version(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "version", "u", calls.readers.u, options, done)
end

local ROWS = {
	["Active"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Active = from:b()
	end },
	["version"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.version = from:u()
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
		Active = calls.newer(all.Active, old.Active),
		version = calls.newer(all.version, old.version)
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
