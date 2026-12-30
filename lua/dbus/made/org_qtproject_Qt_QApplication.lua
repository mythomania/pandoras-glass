-- org.qtproject.Qt.QApplication, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.qtproject.Qt.QApplication.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.qtproject.Qt.QApplication"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { cursorFlashTime = Optional(Number),
--:     doubleClickInterval = Optional(Number),
--:     keyboardInputInterval = Optional(Number),
--:     wheelScrollLines = Optional(Number),
--:     startDragTime = Optional(Number),
--:     startDragDistance = Optional(Number),
--:     styleSheet = Optional(String),
--:     autoSipEnabled = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local write = {}

function call.setStyleSheet(object, sheet, options, done)
	--: is(object, services.ObjectProxy)
	--: is(sheet, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setStyleSheet", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(sheet)
	end }, "", calls.read_empty_reply, done)
end

function call.setAutoSipEnabled(object, enabled, options, done)
	--: is(object, services.ObjectProxy)
	--: is(enabled, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setAutoSipEnabled", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(enabled)
	end }, "", calls.read_empty_reply, done)
end

function call.closeAllWindows(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "closeAllWindows", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.aboutQt(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "aboutQt", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function read.cursorFlashTime(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "cursorFlashTime", "i", calls.readers.i, options, done)
end

function write.cursorFlashTime(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "cursorFlashTime", "i", function(to)
		--: is(to, wire.Writer)
		to:i(value)
	end, options, done)
end

function read.doubleClickInterval(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "doubleClickInterval", "i", calls.readers.i, options, done)
end

function write.doubleClickInterval(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "doubleClickInterval", "i", function(to)
		--: is(to, wire.Writer)
		to:i(value)
	end, options, done)
end

function read.keyboardInputInterval(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "keyboardInputInterval", "i", calls.readers.i, options, done)
end

function write.keyboardInputInterval(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "keyboardInputInterval", "i", function(to)
		--: is(to, wire.Writer)
		to:i(value)
	end, options, done)
end

function read.wheelScrollLines(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "wheelScrollLines", "i", calls.readers.i, options, done)
end

function write.wheelScrollLines(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "wheelScrollLines", "i", function(to)
		--: is(to, wire.Writer)
		to:i(value)
	end, options, done)
end

function read.startDragTime(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "startDragTime", "i", calls.readers.i, options, done)
end

function write.startDragTime(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "startDragTime", "i", function(to)
		--: is(to, wire.Writer)
		to:i(value)
	end, options, done)
end

function read.startDragDistance(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "startDragDistance", "i", calls.readers.i, options, done)
end

function write.startDragDistance(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "startDragDistance", "i", function(to)
		--: is(to, wire.Writer)
		to:i(value)
	end, options, done)
end

function read.styleSheet(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "styleSheet", "s", calls.readers.s, options, done)
end

function write.styleSheet(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "styleSheet", "s", function(to)
		--: is(to, wire.Writer)
		to:s(value)
	end, options, done)
end

function read.autoSipEnabled(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "autoSipEnabled", "b", calls.readers.b, options, done)
end

function write.autoSipEnabled(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "autoSipEnabled", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

local ROWS = {
	["cursorFlashTime"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.cursorFlashTime = from:i()
	end },
	["doubleClickInterval"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.doubleClickInterval = from:i()
	end },
	["keyboardInputInterval"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.keyboardInputInterval = from:i()
	end },
	["wheelScrollLines"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.wheelScrollLines = from:i()
	end },
	["startDragTime"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.startDragTime = from:i()
	end },
	["startDragDistance"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.startDragDistance = from:i()
	end },
	["styleSheet"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.styleSheet = from:s()
	end },
	["autoSipEnabled"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.autoSipEnabled = from:b()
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
		cursorFlashTime = calls.newer(all.cursorFlashTime, old.cursorFlashTime),
		doubleClickInterval = calls.newer(all.doubleClickInterval, old.doubleClickInterval),
		keyboardInputInterval = calls.newer(all.keyboardInputInterval, old.keyboardInputInterval),
		wheelScrollLines = calls.newer(all.wheelScrollLines, old.wheelScrollLines),
		startDragTime = calls.newer(all.startDragTime, old.startDragTime),
		startDragDistance = calls.newer(all.startDragDistance, old.startDragDistance),
		styleSheet = calls.newer(all.styleSheet, old.styleSheet),
		autoSipEnabled = calls.newer(all.autoSipEnabled, old.autoSipEnabled)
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
