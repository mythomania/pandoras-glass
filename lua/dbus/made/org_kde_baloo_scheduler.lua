-- org.kde.baloo.scheduler, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.kde.baloo.scheduler.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.live")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "org.kde.baloo.scheduler"

--: getRemainingTimeAnswer = { item1 = Number }
--: getBatchSizeAnswer = { item1 = Number }
--: stateChangedSignal = { state = Number }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { state = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}

function call.suspend(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "suspend", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.nothing, done)
end

function call.resume(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "resume", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.nothing, done)
end

function call.getRemainingTime(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(getRemainingTimeAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "getRemainingTime", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:u() }
		--: is(all, getRemainingTimeAnswer)
		return all
	end, done)
end

function call.checkUnindexedFiles(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "checkUnindexedFiles", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.nothing, done)
end

function call.checkStaleIndexEntries(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "checkStaleIndexEntries", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.nothing, done)
end

function call.getBatchSize(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(getBatchSizeAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "getBatchSize", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:u() }
		--: is(all, getBatchSizeAnswer)
		return all
	end, done)
end

function hear.stateChanged(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(stateChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "stateChanged", "i", function(from)
		--: is(from, wire.Reader)
		local all = { state = from:i() }
		--: is(all, stateChangedSignal)
		return all
	end, heard)
end

function read.state(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "state", "i", calls.reading.i, options, done)
end

local ROWS = {
	["state"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.state = from:i()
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
		state = calls.newer(all.state, old.state)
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
