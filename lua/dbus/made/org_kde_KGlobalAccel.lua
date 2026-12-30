-- org.kde.KGlobalAccel, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.kde.KGlobalAccel.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.kde.KGlobalAccel"

--: allComponentsAnswer = { item1 = List(String) }
--: allMainComponentsAnswer = { item1 = List(List(String)) }
--: allActionsForComponentAnswer = { item1 = List(List(String)) }
--: actionAnswer = { item1 = List(String) }
--: getComponentAnswer = { item1 = String }
--: shortcutAnswer = { item1 = List(Number) }
--: defaultShortcutAnswer = { item1 = List(Number) }
--: setShortcutAnswer = { item1 = List(Number) }
--: Struct_ssssssaiai = { item1 = String, item2 = String, item3 = String, item4 = String, item5 = String, item6 = String, item7 = List(Number), item8 = List(Number) }
--: getGlobalShortcutsByKeyAnswer = { item1 = List(Struct_ssssssaiai) }
--: isGlobalShortcutAvailableAnswer = { item1 = Boolean }
--: unregisterAnswer = { item1 = Boolean }
--: Struct_ai = { item1 = List(Number) }
--: shortcutKeysAnswer = { item1 = List(Struct_ai) }
--: defaultShortcutKeysAnswer = { item1 = List(Struct_ai) }
--: actionListAnswer = { item1 = List(String) }
--: setShortcutKeysAnswer = { item1 = List(Struct_ai) }
--: Struct_i = { item1 = Number }
--: globalShortcutsByKeyAnswer = { item1 = List(Struct_ssssssaiai) }
--: globalShortcutAvailableAnswer = { item1 = Boolean }
--: setInverseShortcutActionsAnswer = { item1 = Boolean }
--: yourShortcutGotChangedSignal = { actionId = List(String), newKeys = List(Number) }
--: yourShortcutsChangedSignal = { actionId = List(String), newKeys = List(Struct_ai) }

local call = {}
local hear = {}
local reading = {}
local writing = {}

function reading.ao(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.o)
	--: is(list, List(String))
	return list
end

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function reading.aas(from)
	--: is(from, wire.Reader)
	--: returns(List(List(String)))
	local list = wire.items(from, 4, reading.as)
	--: is(list, List(List(String)))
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

function reading.SaiE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ai)
	from:struct()
	local struct = { item1 = reading.ai(from) }
	--: is(struct, Struct_ai)
	return struct
end

function reading.aSaiE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ai))
	local list = wire.items(from, 8, reading.SaiE)
	--: is(list, List(Struct_ai))
	return list
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function writing.ai(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Number))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.i)
end

function writing.SaiE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_ai)
	--: returns()
	to:struct()
	writing.ai(to, value.item1)
end

function writing.aSaiE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_ai))
	--: returns()
	wire.write_items(to, 8, value, writing.SaiE)
end

function writing.SiE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_i)
	--: returns()
	to:struct()
	to:i(value.item1)
end

function call.allComponents(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(allComponentsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "allComponents", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ao", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.ao(from) }
		--: is(all, allComponentsAnswer)
		return all
	end, done)
end

function call.allMainComponents(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(allMainComponentsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "allMainComponents", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "aas", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.aas(from) }
		--: is(all, allMainComponentsAnswer)
		return all
	end, done)
end

function call.allActionsForComponent(object, actionId, options, done)
	--: is(object, services.ObjectProxy)
	--: is(actionId, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(allActionsForComponentAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "allActionsForComponent", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, actionId)
	end }, "aas", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.aas(from) }
		--: is(all, allActionsForComponentAnswer)
		return all
	end, done)
end

-- Only for programs that still use it.
function call.action(object, key, options, done)
	--: is(object, services.ObjectProxy)
	--: is(key, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(actionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "action", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(key)
	end }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.as(from) }
		--: is(all, actionAnswer)
		return all
	end, done)
end

function call.getComponent(object, componentUnique, options, done)
	--: is(object, services.ObjectProxy)
	--: is(componentUnique, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(getComponentAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "getComponent", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(componentUnique)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:o() }
		--: is(all, getComponentAnswer)
		return all
	end, done)
end

-- Only for programs that still use it.
function call.shortcut(object, actionId, options, done)
	--: is(object, services.ObjectProxy)
	--: is(actionId, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(shortcutAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "shortcut", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, actionId)
	end }, "ai", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.ai(from) }
		--: is(all, shortcutAnswer)
		return all
	end, done)
end

-- Only for programs that still use it.
function call.defaultShortcut(object, actionId, options, done)
	--: is(object, services.ObjectProxy)
	--: is(actionId, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(defaultShortcutAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "defaultShortcut", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, actionId)
	end }, "ai", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.ai(from) }
		--: is(all, defaultShortcutAnswer)
		return all
	end, done)
end

-- Only for programs that still use it.
function call.setShortcut(object, actionId, keys, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(actionId, List(String))
	--: is(keys, List(Number))
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(setShortcutAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setShortcut", signature = "asaiu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, actionId)
		writing.ai(to, keys)
		to:u(flags)
	end }, "ai", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.ai(from) }
		--: is(all, setShortcutAnswer)
		return all
	end, done)
end

-- Only for programs that still use it.
function call.setForeignShortcut(object, actionId, keys, options, done)
	--: is(object, services.ObjectProxy)
	--: is(actionId, List(String))
	--: is(keys, List(Number))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setForeignShortcut", signature = "asai", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, actionId)
		writing.ai(to, keys)
	end }, "", calls.read_empty_reply, done)
end

function call.setInactive(object, actionId, options, done)
	--: is(object, services.ObjectProxy)
	--: is(actionId, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setInactive", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, actionId)
	end }, "", calls.read_empty_reply, done)
end

function call.doRegister(object, actionId, options, done)
	--: is(object, services.ObjectProxy)
	--: is(actionId, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "doRegister", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, actionId)
	end }, "", calls.read_empty_reply, done)
end

-- Only for programs that still use it.
function call.unRegister(object, actionId, options, done)
	--: is(object, services.ObjectProxy)
	--: is(actionId, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "unRegister", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, actionId)
	end }, "", calls.read_empty_reply, done)
end

function call.activateGlobalShortcutContext(object, component, context, options, done)
	--: is(object, services.ObjectProxy)
	--: is(component, String)
	--: is(context, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "activateGlobalShortcutContext", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(component)
		to:s(context)
	end }, "", calls.read_empty_reply, done)
end

function call.getGlobalShortcutsByKey(object, key, options, done)
	--: is(object, services.ObjectProxy)
	--: is(key, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(getGlobalShortcutsByKeyAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "getGlobalShortcutsByKey", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(key)
	end }, "a(ssssssaiai)", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.aSssssssaiaiE(from) }
		--: is(all, getGlobalShortcutsByKeyAnswer)
		return all
	end, done)
end

function call.isGlobalShortcutAvailable(object, key, component, options, done)
	--: is(object, services.ObjectProxy)
	--: is(key, Number)
	--: is(component, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(isGlobalShortcutAvailableAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "isGlobalShortcutAvailable", signature = "is", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(key)
		to:s(component)
	end }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:b() }
		--: is(all, isGlobalShortcutAvailableAnswer)
		return all
	end, done)
end

function call.unregister(object, componentUnique, shortcutUnique, options, done)
	--: is(object, services.ObjectProxy)
	--: is(componentUnique, String)
	--: is(shortcutUnique, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(unregisterAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "unregister", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(componentUnique)
		to:s(shortcutUnique)
	end }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:b() }
		--: is(all, unregisterAnswer)
		return all
	end, done)
end

function call.blockGlobalShortcuts(object, item1, options, done)
	--: is(object, services.ObjectProxy)
	--: is(item1, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "blockGlobalShortcuts", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(item1)
	end }, "", calls.read_empty_reply, done)
end

function call.shortcutKeys(object, actionId, options, done)
	--: is(object, services.ObjectProxy)
	--: is(actionId, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(shortcutKeysAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "shortcutKeys", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, actionId)
	end }, "a(ai)", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.aSaiE(from) }
		--: is(all, shortcutKeysAnswer)
		return all
	end, done)
end

function call.defaultShortcutKeys(object, actionId, options, done)
	--: is(object, services.ObjectProxy)
	--: is(actionId, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(defaultShortcutKeysAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "defaultShortcutKeys", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, actionId)
	end }, "a(ai)", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.aSaiE(from) }
		--: is(all, defaultShortcutKeysAnswer)
		return all
	end, done)
end

-- Only for programs that still use it.
function call.actionList(object, key, options, done)
	--: is(object, services.ObjectProxy)
	--: is(key, Struct_ai)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(actionListAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "actionList", signature = "(ai)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.SaiE(to, key)
	end }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.as(from) }
		--: is(all, actionListAnswer)
		return all
	end, done)
end

function call.setShortcutKeys(object, actionId, keys, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(actionId, List(String))
	--: is(keys, List(Struct_ai))
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(setShortcutKeysAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setShortcutKeys", signature = "asa(ai)u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, actionId)
		writing.aSaiE(to, keys)
		to:u(flags)
	end }, "a(ai)", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.aSaiE(from) }
		--: is(all, setShortcutKeysAnswer)
		return all
	end, done)
end

function call.setForeignShortcutKeys(object, actionId, keys, options, done)
	--: is(object, services.ObjectProxy)
	--: is(actionId, List(String))
	--: is(keys, List(Struct_ai))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setForeignShortcutKeys", signature = "asa(ai)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, actionId)
		writing.aSaiE(to, keys)
	end }, "", calls.read_empty_reply, done)
end

function call.globalShortcutsByKey(object, key, matchType, options, done)
	--: is(object, services.ObjectProxy)
	--: is(key, Struct_ai)
	--: is(matchType, Struct_i)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(globalShortcutsByKeyAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "globalShortcutsByKey", signature = "(ai)(i)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.SaiE(to, key)
		writing.SiE(to, matchType)
	end }, "a(ssssssaiai)", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.aSssssssaiaiE(from) }
		--: is(all, globalShortcutsByKeyAnswer)
		return all
	end, done)
end

function call.globalShortcutAvailable(object, key, component, options, done)
	--: is(object, services.ObjectProxy)
	--: is(key, Struct_ai)
	--: is(component, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(globalShortcutAvailableAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "globalShortcutAvailable", signature = "(ai)s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.SaiE(to, key)
		to:s(component)
	end }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:b() }
		--: is(all, globalShortcutAvailableAnswer)
		return all
	end, done)
end

function call.setInverseShortcutActions(object, componentUnique, forwardActionUnique, backwardActionUnique, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(componentUnique, String)
	--: is(forwardActionUnique, String)
	--: is(backwardActionUnique, String)
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(setInverseShortcutActionsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setInverseShortcutActions", signature = "sssu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(componentUnique)
		to:s(forwardActionUnique)
		to:s(backwardActionUnique)
		to:u(flags)
	end }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:b() }
		--: is(all, setInverseShortcutActionsAnswer)
		return all
	end, done)
end

function hear.yourShortcutGotChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(yourShortcutGotChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "yourShortcutGotChanged", "asai", function(from)
		--: is(from, wire.Reader)
		local all = { actionId = reading.as(from), newKeys = reading.ai(from) }
		--: is(all, yourShortcutGotChangedSignal)
		return all
	end, heard)
end

function hear.yourShortcutsChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(yourShortcutsChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "yourShortcutsChanged", "asa(ai)", function(from)
		--: is(from, wire.Reader)
		local all = { actionId = reading.as(from), newKeys = reading.aSaiE(from) }
		--: is(all, yourShortcutsChangedSignal)
		return all
	end, heard)
end

return { call = call, hear = hear, NAME = NAME }
