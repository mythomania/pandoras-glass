-- org.kde.kdeconnect.daemon, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.kde.kdeconnect.daemon.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.kde.kdeconnect.daemon"

--: announcedNameAnswer = { item1 = String }
--: devicesAnswer = { item1 = List(String) }
--: deviceNamesAnswer = { item1 = Map(String, String) }
--: deviceIdByNameAnswer = { item1 = String }
--: linkProvidersAnswer = { item1 = List(String) }
--: selfIdAnswer = { item1 = String }
--: deviceAddedSignal = { id = String }
--: deviceRemovedSignal = { id = String }
--: deviceVisibilityChangedSignal = { id = String, isVisible = Boolean }
--: announcedNameChangedSignal = { announcedName = String }
--: linkProvidersChangedSignal = { linkProviders = List(String) }
--: customDevicesChangedSignal = { customDevices = List(String) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { pairingRequests = Optional(List(String)),
--:     customDevices = Optional(List(String)) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local write = {}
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

function reading.aDssE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, String))
	local map = wire.map(from, calls.readers.s, calls.readers.s)
	--: is(map, Map(String, String))
	return map
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function call.forceOnNetworkChange(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "forceOnNetworkChange", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.announcedName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(announcedNameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "announcedName", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:s() }
		--: is(all, announcedNameAnswer)
		return all
	end, done)
end

function call.setAnnouncedName(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setAnnouncedName", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "", calls.read_empty_reply, done)
end

function call.devices(object, onlyReachable, onlyPaired, options, done)
	--: is(object, services.ObjectProxy)
	--: is(onlyReachable, Boolean)
	--: is(onlyPaired, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(devicesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "devices", signature = "bb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(onlyReachable)
		to:b(onlyPaired)
	end }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.as(from) }
		--: is(all, devicesAnswer)
		return all
	end, done)
end

function call.deviceNames(object, onlyReachable, onlyPaired, options, done)
	--: is(object, services.ObjectProxy)
	--: is(onlyReachable, Boolean)
	--: is(onlyPaired, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(deviceNamesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "deviceNames", signature = "bb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(onlyReachable)
		to:b(onlyPaired)
	end }, "a{ss}", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.aDssE(from) }
		--: is(all, deviceNamesAnswer)
		return all
	end, done)
end

function call.deviceIdByName(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(deviceIdByNameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "deviceIdByName", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:s() }
		--: is(all, deviceIdByNameAnswer)
		return all
	end, done)
end

function call.linkProviders(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(linkProvidersAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "linkProviders", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.as(from) }
		--: is(all, linkProvidersAnswer)
		return all
	end, done)
end

function call.setLinkProviderState(object, linkProvider, enabled, options, done)
	--: is(object, services.ObjectProxy)
	--: is(linkProvider, String)
	--: is(enabled, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setLinkProviderState", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(linkProvider)
		to:b(enabled)
	end }, "", calls.read_empty_reply, done)
end

function call.sendSimpleNotification(object, eventId, title, text, iconName, options, done)
	--: is(object, services.ObjectProxy)
	--: is(eventId, String)
	--: is(title, String)
	--: is(text, String)
	--: is(iconName, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "sendSimpleNotification", signature = "ssss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(eventId)
		to:s(title)
		to:s(text)
		to:s(iconName)
	end }, "", calls.read_empty_reply, done)
end

function call.selfId(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(selfIdAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "selfId", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:s() }
		--: is(all, selfIdAnswer)
		return all
	end, done)
end

function hear.deviceAdded(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(deviceAddedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "deviceAdded", "s", function(from)
		--: is(from, wire.Reader)
		local all = { id = from:s() }
		--: is(all, deviceAddedSignal)
		return all
	end, heard)
end

function hear.deviceRemoved(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(deviceRemovedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "deviceRemoved", "s", function(from)
		--: is(from, wire.Reader)
		local all = { id = from:s() }
		--: is(all, deviceRemovedSignal)
		return all
	end, heard)
end

function hear.deviceVisibilityChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(deviceVisibilityChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "deviceVisibilityChanged", "sb", function(from)
		--: is(from, wire.Reader)
		local all = { id = from:s(), isVisible = from:b() }
		--: is(all, deviceVisibilityChangedSignal)
		return all
	end, heard)
end

function hear.deviceListChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "deviceListChanged", "", calls.read_empty_reply, heard)
end

function hear.announcedNameChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(announcedNameChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "announcedNameChanged", "s", function(from)
		--: is(from, wire.Reader)
		local all = { announcedName = from:s() }
		--: is(all, announcedNameChangedSignal)
		return all
	end, heard)
end

function hear.pairingRequestsChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "pairingRequestsChanged", "", calls.read_empty_reply, heard)
end

function hear.linkProvidersChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(linkProvidersChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "linkProvidersChanged", "as", function(from)
		--: is(from, wire.Reader)
		local all = { linkProviders = reading.as(from) }
		--: is(all, linkProvidersChangedSignal)
		return all
	end, heard)
end

function hear.customDevicesChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(customDevicesChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "customDevicesChanged", "as", function(from)
		--: is(from, wire.Reader)
		local all = { customDevices = reading.as(from) }
		--: is(all, customDevicesChangedSignal)
		return all
	end, heard)
end

function read.pairingRequests(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "pairingRequests", "as", reading.as, options, done)
end

function read.customDevices(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "customDevices", "as", reading.as, options, done)
end

function write.customDevices(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "customDevices", "as", function(to)
		--: is(to, wire.Writer)
		writing.as(to, value)
	end, options, done)
end

local ROWS = {
	["pairingRequests"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.pairingRequests = reading.as(from)
	end },
	["customDevices"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.customDevices = reading.as(from)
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
		pairingRequests = calls.newer(all.pairingRequests, old.pairingRequests),
		customDevices = calls.newer(all.customDevices, old.customDevices)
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

return { call = call, read = read, write = write, hear = hear, NAME = NAME, follow = follow }
