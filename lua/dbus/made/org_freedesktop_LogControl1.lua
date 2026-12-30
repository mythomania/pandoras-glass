-- org.freedesktop.LogControl1, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.LogControl1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: LogLevel LogTarget SyslogIdentifier
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.LogControl1"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { LogLevel = Optional(String),
--:     LogTarget = Optional(String),
--:     SyslogIdentifier = Optional(String) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}
local write = {}

function read.LogLevel(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LogLevel", "s", calls.readers.s, options, done)
end

function write.LogLevel(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "LogLevel", "s", function(to)
		--: is(to, wire.Writer)
		to:s(value)
	end, options, done)
end

function read.LogTarget(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LogTarget", "s", calls.readers.s, options, done)
end

function write.LogTarget(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "LogTarget", "s", function(to)
		--: is(to, wire.Writer)
		to:s(value)
	end, options, done)
end

function read.SyslogIdentifier(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SyslogIdentifier", "s", calls.readers.s, options, done)
end

local ROWS = {
	["LogLevel"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LogLevel = from:s()
	end },
	["LogTarget"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LogTarget = from:s()
	end },
	["SyslogIdentifier"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SyslogIdentifier = from:s()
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
		LogLevel = calls.newer(all.LogLevel, old.LogLevel),
		LogTarget = calls.newer(all.LogTarget, old.LogTarget),
		SyslogIdentifier = calls.newer(all.SyslogIdentifier, old.SyslogIdentifier)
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

return { read = read, write = write, NAME = NAME, follow = follow }
