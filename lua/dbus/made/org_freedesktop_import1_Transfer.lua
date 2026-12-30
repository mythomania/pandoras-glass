-- org.freedesktop.import1.Transfer, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.freedesktop.import1.Transfer.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: Progress
local calls = require("dbus.calls")
local live = require("dbus.live")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "org.freedesktop.import1.Transfer"

--: LogMessageSignal = { priority = Number, line = String }
--: ProgressUpdateSignal = { progress = Number }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Id = Optional(Number),
--:     Local = Optional(String),
--:     Remote = Optional(String),
--:     Type = Optional(String),
--:     Verify = Optional(String),
--:     Progress = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}

function call.Cancel(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Cancel", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.nothing, done)
end

function hear.LogMessage(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(LogMessageSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "LogMessage", "us", function(from)
		--: is(from, wire.Reader)
		local all = { priority = from:u(), line = from:s() }
		--: is(all, LogMessageSignal)
		return all
	end, heard)
end

function hear.ProgressUpdate(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(ProgressUpdateSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "ProgressUpdate", "d", function(from)
		--: is(from, wire.Reader)
		local all = { progress = from:d() }
		--: is(all, ProgressUpdateSignal)
		return all
	end, heard)
end

function read.Id(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Id", "u", calls.reading.u, options, done)
end

function read.Local(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Local", "s", calls.reading.s, options, done)
end

function read.Remote(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Remote", "s", calls.reading.s, options, done)
end

function read.Type(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Type", "s", calls.reading.s, options, done)
end

function read.Verify(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Verify", "s", calls.reading.s, options, done)
end

function read.Progress(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Progress", "d", calls.reading.d, options, done)
end

local ROWS = {
	["Id"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Id = from:u()
	end },
	["Local"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Local = from:s()
	end },
	["Remote"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Remote = from:s()
	end },
	["Type"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Type = from:s()
	end },
	["Verify"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Verify = from:s()
	end },
	["Progress"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Progress = from:d()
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
		Id = calls.newer(all.Id, old.Id),
		Local = calls.newer(all.Local, old.Local),
		Remote = calls.newer(all.Remote, old.Remote),
		Type = calls.newer(all.Type, old.Type),
		Verify = calls.newer(all.Verify, old.Verify),
		Progress = calls.newer(all.Progress, old.Progress)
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

return { call = call, read = read, hear = hear, NAME = NAME, follow = follow }
