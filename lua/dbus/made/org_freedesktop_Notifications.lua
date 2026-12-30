-- org.freedesktop.Notifications, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.Notifications.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.Notifications"

--: GetCapabilitiesAnswer = { capabilities = List(String) }
--: NotifyAnswer = { id = Number }
--: GetServerInformationAnswer = { name = String, vendor = String, version = String, specVersion = String }
--: NotificationClosedSignal = { id = Number, reason = Number }
--: ActionInvokedSignal = { id = Number, actionKey = String }
--: NotificationRepliedSignal = { id = Number, replyText = String }
--: ActivationTokenSignal = { id = Number, activationToken = String }

local call = {}
local hear = {}
local reading = {}
local writing = {}

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.GetCapabilities(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetCapabilitiesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetCapabilities", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { capabilities = reading.as(from) }
		--: is(all, GetCapabilitiesAnswer)
		return all
	end, done)
end

function call.Notify(object, appName, replacesId, appIcon, summary, body, actions, hints, expireTimeout, options, done)
	--: is(object, services.ObjectProxy)
	--: is(appName, String)
	--: is(replacesId, Number)
	--: is(appIcon, String)
	--: is(summary, String)
	--: is(body, String)
	--: is(actions, List(String))
	--: is(hints, Map(String, values.Variant))
	--: is(expireTimeout, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(NotifyAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Notify", signature = "susssasa{sv}i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(appName)
		to:u(replacesId)
		to:s(appIcon)
		to:s(summary)
		to:s(body)
		writing.as(to, actions)
		writing.aDsvE(to, hints)
		to:i(expireTimeout)
	end }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { id = from:u() }
		--: is(all, NotifyAnswer)
		return all
	end, done)
end

function call.CloseNotification(object, id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(id, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CloseNotification", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(id)
	end }, "", calls.read_empty_reply, done)
end

function call.GetServerInformation(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetServerInformationAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetServerInformation", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ssss", function(from)
		--: is(from, wire.Reader)
		local all = { name = from:s(), vendor = from:s(), version = from:s(), specVersion = from:s() }
		--: is(all, GetServerInformationAnswer)
		return all
	end, done)
end

function hear.NotificationClosed(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(NotificationClosedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "NotificationClosed", "uu", function(from)
		--: is(from, wire.Reader)
		local all = { id = from:u(), reason = from:u() }
		--: is(all, NotificationClosedSignal)
		return all
	end, heard)
end

function hear.ActionInvoked(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ActionInvokedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "ActionInvoked", "us", function(from)
		--: is(from, wire.Reader)
		local all = { id = from:u(), actionKey = from:s() }
		--: is(all, ActionInvokedSignal)
		return all
	end, heard)
end

function hear.NotificationReplied(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(NotificationRepliedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "NotificationReplied", "us", function(from)
		--: is(from, wire.Reader)
		local all = { id = from:u(), replyText = from:s() }
		--: is(all, NotificationRepliedSignal)
		return all
	end, heard)
end

function hear.ActivationToken(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ActivationTokenSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "ActivationToken", "us", function(from)
		--: is(from, wire.Reader)
		local all = { id = from:u(), activationToken = from:s() }
		--: is(all, ActivationTokenSignal)
		return all
	end, heard)
end

return { call = call, hear = hear, NAME = NAME }
