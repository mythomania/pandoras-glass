-- org.kde.kglobalaccel.Component, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.kde.kglobalaccel.Component.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.kde.kglobalaccel.Component"

--: cleanUpAnswer = { item1 = Boolean }
--: isActiveAnswer = { item1 = Boolean }
--: shortcutNamesAnswer = { item1 = List(String) }
--: Struct_ssssssaiai = { item1 = String, item2 = String, item3 = String, item4 = String, item5 = String, item6 = String, item7 = List(Number), item8 = List(Number) }
--: allShortcutInfosAnswer = { item1 = List(Struct_ssssssaiai) }
--: getShortcutContextsAnswer = { item1 = List(String) }
--: globalShortcutPressedSignal = { componentUnique = String, actionUnique = String, timestamp = wire.Integer64 }
--: globalShortcutRepeatedSignal = { componentUnique = String, actionUnique = String, timestamp = wire.Integer64 }
--: globalShortcutReleasedSignal = { componentUnique = String, actionUnique = String, timestamp = wire.Integer64 }
--: pressedSignal = { actionId = String, options_ = Map(String, values.Variant) }
--: repeatedSignal = { actionId = String, info = Map(String, values.Variant) }
--: releasedSignal = { actionId = String, info = Map(String, values.Variant) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { friendlyName = Optional(String),
--:     uniqueName = Optional(String) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function reading.ai(from)
	--: is(from, wire.Reader)
	--: returns(List(Number))
	local list = wire.items(from, 4, calls.readers.i)
	--: is(list, List(Number))
	return list
end

function reading.SssssssaiaiE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ssssssaiai)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:s(), item4 = from:s(), item5 = from:s(), item6 = from:s(), item7 = reading.ai(from), item8 = reading.ai(from) }
	--: is(struct, Struct_ssssssaiai)
	return struct
end

function reading.aSssssssaiaiE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ssssssaiai))
	local list = wire.items(from, 8, reading.SssssssaiaiE)
	--: is(list, List(Struct_ssssssaiai))
	return list
end

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function call.cleanUp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(cleanUpAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "cleanUp", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:b() }
		--: is(all, cleanUpAnswer)
		return all
	end, done)
end

function call.isActive(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(isActiveAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "isActive", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:b() }
		--: is(all, isActiveAnswer)
		return all
	end, done)
end

function call.shortcutNames(object, context, options, done)
	--: is(object, services.ObjectProxy)
	--: is(context, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(shortcutNamesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "shortcutNames", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(context)
	end }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.as(from) }
		--: is(all, shortcutNamesAnswer)
		return all
	end, done)
end

function call.allShortcutInfos(object, context, options, done)
	--: is(object, services.ObjectProxy)
	--: is(context, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(allShortcutInfosAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "allShortcutInfos", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(context)
	end }, "a(ssssssaiai)", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.aSssssssaiaiE(from) }
		--: is(all, allShortcutInfosAnswer)
		return all
	end, done)
end

function call.getShortcutContexts(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(getShortcutContextsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "getShortcutContexts", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.as(from) }
		--: is(all, getShortcutContextsAnswer)
		return all
	end, done)
end

function call.invokeShortcut(object, actionName, options, done)
	--: is(object, services.ObjectProxy)
	--: is(actionName, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "invokeShortcut", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(actionName)
	end }, "", calls.read_empty_reply, done)
end

function hear.globalShortcutPressed(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(globalShortcutPressedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "globalShortcutPressed", "ssx", function(from)
		--: is(from, wire.Reader)
		local all = { componentUnique = from:s(), actionUnique = from:s(), timestamp = from:x() }
		--: is(all, globalShortcutPressedSignal)
		return all
	end, heard)
end

function hear.globalShortcutRepeated(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(globalShortcutRepeatedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "globalShortcutRepeated", "ssx", function(from)
		--: is(from, wire.Reader)
		local all = { componentUnique = from:s(), actionUnique = from:s(), timestamp = from:x() }
		--: is(all, globalShortcutRepeatedSignal)
		return all
	end, heard)
end

function hear.globalShortcutReleased(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(globalShortcutReleasedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "globalShortcutReleased", "ssx", function(from)
		--: is(from, wire.Reader)
		local all = { componentUnique = from:s(), actionUnique = from:s(), timestamp = from:x() }
		--: is(all, globalShortcutReleasedSignal)
		return all
	end, heard)
end

function hear.pressed(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(pressedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "pressed", "sa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { actionId = from:s(), options_ = reading.aDsvE(from) }
		--: is(all, pressedSignal)
		return all
	end, heard)
end

function hear.repeated(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(repeatedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "repeated", "sa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { actionId = from:s(), info = reading.aDsvE(from) }
		--: is(all, repeatedSignal)
		return all
	end, heard)
end

function hear.released(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(releasedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "released", "sa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { actionId = from:s(), info = reading.aDsvE(from) }
		--: is(all, releasedSignal)
		return all
	end, heard)
end

function read.friendlyName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "friendlyName", "s", calls.readers.s, options, done)
end

function read.uniqueName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "uniqueName", "s", calls.readers.s, options, done)
end

local ROWS = {
	["friendlyName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.friendlyName = from:s()
	end },
	["uniqueName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.uniqueName = from:s()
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
		friendlyName = calls.newer(all.friendlyName, old.friendlyName),
		uniqueName = calls.newer(all.uniqueName, old.uniqueName)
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
