-- org.freedesktop.portal.Flatpak, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.portal.Flatpak.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.portal.Flatpak"

--: SpawnAnswer = { pid = Number }
--: CreateUpdateMonitorAnswer = { handle = String }
--: SpawnStartedSignal = { pid = Number, relpid = Number }
--: SpawnExitedSignal = { pid = Number, exit_status = Number }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { version = Optional(Number),
--:     supports = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local writing = {}

function writing.aay(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.ay)
end

function writing.aDuhE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(Number, libc.Descriptor))
	--: returns()
	wire.write_map(to, value, calls.writing.u, calls.writing.h)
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

function call.Spawn(object, cwd_path, argv, fds, envs, flags, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(cwd_path, String)
	--: is(argv, List(String))
	--: is(fds, Map(Number, libc.Descriptor))
	--: is(envs, Map(String, String))
	--: is(flags, Number)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(SpawnAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Spawn", signature = "ayaaya{uh}a{ss}ua{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:ay(cwd_path)
		writing.aay(to, argv)
		writing.aDuhE(to, fds)
		writing.aDssE(to, envs)
		to:u(flags)
		writing.aDsvE(to, options_)
	end }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { pid = from:u() }
		--: is(all, SpawnAnswer)
		return all
	end, done)
end

function call.SpawnSignal(object, pid, signal, to_process_group, options, done)
	--: is(object, services.ObjectProxy)
	--: is(pid, Number)
	--: is(signal, Number)
	--: is(to_process_group, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SpawnSignal", signature = "uub", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(pid)
		to:u(signal)
		to:b(to_process_group)
	end }, "", calls.read_empty_reply, done)
end

function call.CreateUpdateMonitor(object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CreateUpdateMonitorAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreateUpdateMonitor", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { handle = from:o() }
		--: is(all, CreateUpdateMonitorAnswer)
		return all
	end, done)
end

function hear.SpawnStarted(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(SpawnStartedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "SpawnStarted", "uu", function(from)
		--: is(from, wire.Reader)
		local all = { pid = from:u(), relpid = from:u() }
		--: is(all, SpawnStartedSignal)
		return all
	end, heard)
end

function hear.SpawnExited(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(SpawnExitedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "SpawnExited", "uu", function(from)
		--: is(from, wire.Reader)
		local all = { pid = from:u(), exit_status = from:u() }
		--: is(all, SpawnExitedSignal)
		return all
	end, heard)
end

function read.version(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "version", "u", calls.readers.u, options, done)
end

function read.supports(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "supports", "u", calls.readers.u, options, done)
end

local ROWS = {
	["version"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.version = from:u()
	end },
	["supports"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.supports = from:u()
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
		version = calls.newer(all.version, old.version),
		supports = calls.newer(all.supports, old.supports)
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
