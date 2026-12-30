-- org.qtproject.Qt.QCoreApplication, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.qtproject.Qt.QCoreApplication.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.qtproject.Qt.QCoreApplication"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { applicationName = Optional(String),
--:     applicationVersion = Optional(String),
--:     organizationName = Optional(String),
--:     organizationDomain = Optional(String),
--:     quitLockEnabled = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local write = {}

function call.quit(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "quit", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.exit(object, retcode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(retcode, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "exit", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(retcode)
	end }, "", calls.read_empty_reply, done)
end

function read.applicationName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "applicationName", "s", calls.readers.s, options, done)
end

function write.applicationName(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "applicationName", "s", function(to)
		--: is(to, wire.Writer)
		to:s(value)
	end, options, done)
end

function read.applicationVersion(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "applicationVersion", "s", calls.readers.s, options, done)
end

function write.applicationVersion(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "applicationVersion", "s", function(to)
		--: is(to, wire.Writer)
		to:s(value)
	end, options, done)
end

function read.organizationName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "organizationName", "s", calls.readers.s, options, done)
end

function write.organizationName(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "organizationName", "s", function(to)
		--: is(to, wire.Writer)
		to:s(value)
	end, options, done)
end

function read.organizationDomain(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "organizationDomain", "s", calls.readers.s, options, done)
end

function write.organizationDomain(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "organizationDomain", "s", function(to)
		--: is(to, wire.Writer)
		to:s(value)
	end, options, done)
end

function read.quitLockEnabled(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "quitLockEnabled", "b", calls.readers.b, options, done)
end

function write.quitLockEnabled(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "quitLockEnabled", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

local ROWS = {
	["applicationName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.applicationName = from:s()
	end },
	["applicationVersion"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.applicationVersion = from:s()
	end },
	["organizationName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.organizationName = from:s()
	end },
	["organizationDomain"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.organizationDomain = from:s()
	end },
	["quitLockEnabled"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.quitLockEnabled = from:b()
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
		applicationName = calls.newer(all.applicationName, old.applicationName),
		applicationVersion = calls.newer(all.applicationVersion, old.applicationVersion),
		organizationName = calls.newer(all.organizationName, old.organizationName),
		organizationDomain = calls.newer(all.organizationDomain, old.organizationDomain),
		quitLockEnabled = calls.newer(all.quitLockEnabled, old.quitLockEnabled)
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
