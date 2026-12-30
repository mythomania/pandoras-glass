-- org.qtproject.Qt.QGuiApplication, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.qtproject.Qt.QGuiApplication.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.live")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "org.qtproject.Qt.QGuiApplication"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { applicationDisplayName = Optional(String),
--:     desktopFileName = Optional(String),
--:     platformName = Optional(String),
--:     quitOnLastWindowClosed = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local write = {}

function call.setBadgeNumber(object, number, options, done)
	--: is(object, services.Object)
	--: is(number, wire.Whole)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setBadgeNumber", signature = "x", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:x(number)
	end }, "", calls.nothing, done)
end

function read.applicationDisplayName(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "applicationDisplayName", "s", calls.reading.s, options, done)
end

function write.applicationDisplayName(object, value, options, done)
	--: is(object, services.Object)
	--: is(value, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "applicationDisplayName", "s", function(to)
		--: is(to, wire.Writer)
		to:s(value)
	end, options, done)
end

function read.desktopFileName(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "desktopFileName", "s", calls.reading.s, options, done)
end

function write.desktopFileName(object, value, options, done)
	--: is(object, services.Object)
	--: is(value, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "desktopFileName", "s", function(to)
		--: is(to, wire.Writer)
		to:s(value)
	end, options, done)
end

function read.platformName(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "platformName", "s", calls.reading.s, options, done)
end

function read.quitOnLastWindowClosed(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "quitOnLastWindowClosed", "b", calls.reading.b, options, done)
end

function write.quitOnLastWindowClosed(object, value, options, done)
	--: is(object, services.Object)
	--: is(value, Boolean)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "quitOnLastWindowClosed", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

local ROWS = {
	["applicationDisplayName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.applicationDisplayName = from:s()
	end },
	["desktopFileName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.desktopFileName = from:s()
	end },
	["platformName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.platformName = from:s()
	end },
	["quitOnLastWindowClosed"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.quitOnLastWindowClosed = from:b()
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
		applicationDisplayName = calls.newer(all.applicationDisplayName, old.applicationDisplayName),
		desktopFileName = calls.newer(all.desktopFileName, old.desktopFileName),
		platformName = calls.newer(all.platformName, old.platformName),
		quitOnLastWindowClosed = calls.newer(all.quitOnLastWindowClosed, old.quitOnLastWindowClosed)
	}
end

-- All of its properties, now and whenever some change (dbus.live).
local function follow(object, options, tell)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(tell, Function({ Optional(Properties), Optional(problems.Problem) }, {}))
	--: returns(live.Live)
	local none = {}
	--: is(none, Properties)
	return live.kept(object, NAME, options, none, read_onto, tell)
end

return { call = call, read = read, write = write, NAME = NAME, follow = follow }
