-- org.kde.baloo.fileindexer, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.kde.baloo.fileindexer.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.kde.baloo.fileindexer"

--: startedIndexingFileSignal = { filePath = String }
--: finishedIndexingFileSignal = { filePath = String }
--: finishedIndexingFile1Signal = { filePath = String, changed = Number, fileStatus = Number }
--: committedBatchSignal = { time = Number, batchSize = Number }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { currentFile = Optional(String),
--:     indexFast = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}

function call.registerMonitor(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "registerMonitor", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.unregisterMonitor(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "unregisterMonitor", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function hear.startedIndexingFile(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(startedIndexingFileSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "startedIndexingFile", "s", function(from)
		--: is(from, wire.Reader)
		local all = { filePath = from:s() }
		--: is(all, startedIndexingFileSignal)
		return all
	end, heard)
end

function hear.finishedIndexingFile(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(finishedIndexingFileSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "finishedIndexingFile", "s", function(from)
		--: is(from, wire.Reader)
		local all = { filePath = from:s() }
		--: is(all, finishedIndexingFileSignal)
		return all
	end, heard)
end

function hear.finishedIndexingFile1(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(finishedIndexingFile1Signal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "finishedIndexingFile1", "sii", function(from)
		--: is(from, wire.Reader)
		local all = { filePath = from:s(), changed = from:i(), fileStatus = from:i() }
		--: is(all, finishedIndexingFile1Signal)
		return all
	end, heard)
end

function hear.committedBatch(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(committedBatchSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "committedBatch", "uu", function(from)
		--: is(from, wire.Reader)
		local all = { time = from:u(), batchSize = from:u() }
		--: is(all, committedBatchSignal)
		return all
	end, heard)
end

function read.currentFile(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "currentFile", "s", calls.readers.s, options, done)
end

function read.indexFast(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "indexFast", "b", calls.readers.b, options, done)
end

local ROWS = {
	["currentFile"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.currentFile = from:s()
	end },
	["indexFast"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.indexFast = from:b()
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
		currentFile = calls.newer(all.currentFile, old.currentFile),
		indexFast = calls.newer(all.indexFast, old.indexFast)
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
