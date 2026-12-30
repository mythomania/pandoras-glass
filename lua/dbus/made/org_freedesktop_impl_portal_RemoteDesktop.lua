-- org.freedesktop.impl.portal.RemoteDesktop, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.impl.portal.RemoteDesktop.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.impl.portal.RemoteDesktop"

--: CreateSessionAnswer = { response = Number, results = Map(String, values.Variant) }
--: SelectDevicesAnswer = { response = Number, results = Map(String, values.Variant) }
--: StartAnswer = { response = Number, results = Map(String, values.Variant) }
--: ConnectToEISAnswer = { fd = libc.Descriptor }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { AvailableDeviceTypes = Optional(Number),
--:     version = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.CreateSession(object, handle, session_handle, app_id, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(session_handle, String)
	--: is(app_id, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CreateSessionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreateSession", signature = "oosa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:o(session_handle)
		to:s(app_id)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, CreateSessionAnswer)
		return all
	end, done)
end

function call.SelectDevices(object, handle, session_handle, app_id, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(session_handle, String)
	--: is(app_id, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(SelectDevicesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SelectDevices", signature = "oosa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:o(session_handle)
		to:s(app_id)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, SelectDevicesAnswer)
		return all
	end, done)
end

function call.Start(object, handle, session_handle, app_id, parent_window, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(session_handle, String)
	--: is(app_id, String)
	--: is(parent_window, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(StartAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Start", signature = "oossa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:o(session_handle)
		to:s(app_id)
		to:s(parent_window)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, StartAnswer)
		return all
	end, done)
end

function call.NotifyPointerMotion(object, session_handle, options_, dx, dy, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(options_, Map(String, values.Variant))
	--: is(dx, Number)
	--: is(dy, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "NotifyPointerMotion", signature = "oa{sv}dd", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		writing.aDsvE(to, options_)
		to:d(dx)
		to:d(dy)
	end }, "", calls.read_empty_reply, done)
end

function call.NotifyPointerMotionAbsolute(object, session_handle, options_, stream, x, y, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(options_, Map(String, values.Variant))
	--: is(stream, Number)
	--: is(x, Number)
	--: is(y, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "NotifyPointerMotionAbsolute", signature = "oa{sv}udd", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		writing.aDsvE(to, options_)
		to:u(stream)
		to:d(x)
		to:d(y)
	end }, "", calls.read_empty_reply, done)
end

function call.NotifyPointerButton(object, session_handle, options_, button, state, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(options_, Map(String, values.Variant))
	--: is(button, Number)
	--: is(state, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "NotifyPointerButton", signature = "oa{sv}iu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		writing.aDsvE(to, options_)
		to:i(button)
		to:u(state)
	end }, "", calls.read_empty_reply, done)
end

function call.NotifyPointerAxis(object, session_handle, options_, dx, dy, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(options_, Map(String, values.Variant))
	--: is(dx, Number)
	--: is(dy, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "NotifyPointerAxis", signature = "oa{sv}dd", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		writing.aDsvE(to, options_)
		to:d(dx)
		to:d(dy)
	end }, "", calls.read_empty_reply, done)
end

function call.NotifyPointerAxisDiscrete(object, session_handle, options_, axis, steps, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(options_, Map(String, values.Variant))
	--: is(axis, Number)
	--: is(steps, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "NotifyPointerAxisDiscrete", signature = "oa{sv}ui", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		writing.aDsvE(to, options_)
		to:u(axis)
		to:i(steps)
	end }, "", calls.read_empty_reply, done)
end

function call.NotifyKeyboardKeycode(object, session_handle, options_, keycode, state, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(options_, Map(String, values.Variant))
	--: is(keycode, Number)
	--: is(state, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "NotifyKeyboardKeycode", signature = "oa{sv}iu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		writing.aDsvE(to, options_)
		to:i(keycode)
		to:u(state)
	end }, "", calls.read_empty_reply, done)
end

function call.NotifyKeyboardKeysym(object, session_handle, options_, keysym, state, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(options_, Map(String, values.Variant))
	--: is(keysym, Number)
	--: is(state, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "NotifyKeyboardKeysym", signature = "oa{sv}iu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		writing.aDsvE(to, options_)
		to:i(keysym)
		to:u(state)
	end }, "", calls.read_empty_reply, done)
end

function call.NotifyTouchDown(object, session_handle, options_, stream, slot, x, y, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(options_, Map(String, values.Variant))
	--: is(stream, Number)
	--: is(slot, Number)
	--: is(x, Number)
	--: is(y, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "NotifyTouchDown", signature = "oa{sv}uudd", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		writing.aDsvE(to, options_)
		to:u(stream)
		to:u(slot)
		to:d(x)
		to:d(y)
	end }, "", calls.read_empty_reply, done)
end

function call.NotifyTouchMotion(object, session_handle, options_, stream, slot, x, y, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(options_, Map(String, values.Variant))
	--: is(stream, Number)
	--: is(slot, Number)
	--: is(x, Number)
	--: is(y, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "NotifyTouchMotion", signature = "oa{sv}uudd", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		writing.aDsvE(to, options_)
		to:u(stream)
		to:u(slot)
		to:d(x)
		to:d(y)
	end }, "", calls.read_empty_reply, done)
end

function call.NotifyTouchUp(object, session_handle, options_, slot, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(options_, Map(String, values.Variant))
	--: is(slot, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "NotifyTouchUp", signature = "oa{sv}u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		writing.aDsvE(to, options_)
		to:u(slot)
	end }, "", calls.read_empty_reply, done)
end

function call.ConnectToEIS(object, session_handle, app_id, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(app_id, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ConnectToEISAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ConnectToEIS", signature = "osa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		to:s(app_id)
		writing.aDsvE(to, options_)
	end }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { fd = from:h() }
		--: is(all, ConnectToEISAnswer)
		return all
	end, done)
end

function read.AvailableDeviceTypes(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AvailableDeviceTypes", "u", calls.readers.u, options, done)
end

function read.version(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "version", "u", calls.readers.u, options, done)
end

local ROWS = {
	["AvailableDeviceTypes"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AvailableDeviceTypes = from:u()
	end },
	["version"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.version = from:u()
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
		AvailableDeviceTypes = calls.newer(all.AvailableDeviceTypes, old.AvailableDeviceTypes),
		version = calls.newer(all.version, old.version)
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

return { call = call, read = read, NAME = NAME, follow = follow }
