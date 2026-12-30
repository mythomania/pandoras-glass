-- org.kde.kdeconnect.device, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.kde.kdeconnect.device.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.kde.kdeconnect.device"

--: pluginIconNameAnswer = { item1 = String }
--: verificationKeyAnswer = { item1 = String }
--: encryptionInfoAnswer = { item1 = String }
--: pairStateAsIntAnswer = { item1 = Number }
--: isPairedAnswer = { item1 = Boolean }
--: isPairRequestedAnswer = { item1 = Boolean }
--: isPairRequestedByPeerAnswer = { item1 = Boolean }
--: loadedPluginsAnswer = { item1 = List(String) }
--: hasPluginAnswer = { item1 = Boolean }
--: pluginsConfigFileAnswer = { item1 = String }
--: isPluginEnabledAnswer = { item1 = Boolean }
--: reachableChangedSignal = { reachable = Boolean }
--: pairStateChangedSignal = { pairState = Number }
--: pairingFailedSignal = { error = String }
--: nameChangedSignal = { name = String }
--: typeChangedSignal = { type_ = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { type = Optional(String),
--:     name = Optional(String),
--:     iconName = Optional(String),
--:     verificationKey = Optional(String),
--:     statusIconName = Optional(String),
--:     isReachable = Optional(Boolean),
--:     reachableAddresses = Optional(List(String)),
--:     activeProviderNames = Optional(List(String)),
--:     isPaired = Optional(Boolean),
--:     isPairRequested = Optional(Boolean),
--:     isPairRequestedByPeer = Optional(Boolean),
--:     pairState = Optional(Number),
--:     supportedPlugins = Optional(List(String)) }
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

function call.requestPairing(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "requestPairing", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.unpair(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "unpair", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.reloadPlugins(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "reloadPlugins", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.acceptPairing(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "acceptPairing", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.cancelPairing(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "cancelPairing", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.pluginIconName(object, pluginName, options, done)
	--: is(object, services.ObjectProxy)
	--: is(pluginName, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(pluginIconNameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "pluginIconName", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(pluginName)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:s() }
		--: is(all, pluginIconNameAnswer)
		return all
	end, done)
end

function call.verificationKey(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(verificationKeyAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "verificationKey", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:s() }
		--: is(all, verificationKeyAnswer)
		return all
	end, done)
end

function call.encryptionInfo(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(encryptionInfoAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "encryptionInfo", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:s() }
		--: is(all, encryptionInfoAnswer)
		return all
	end, done)
end

function call.pairStateAsInt(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(pairStateAsIntAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "pairStateAsInt", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "i", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:i() }
		--: is(all, pairStateAsIntAnswer)
		return all
	end, done)
end

function call.isPaired(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(isPairedAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "isPaired", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:b() }
		--: is(all, isPairedAnswer)
		return all
	end, done)
end

function call.isPairRequested(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(isPairRequestedAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "isPairRequested", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:b() }
		--: is(all, isPairRequestedAnswer)
		return all
	end, done)
end

function call.isPairRequestedByPeer(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(isPairRequestedByPeerAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "isPairRequestedByPeer", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:b() }
		--: is(all, isPairRequestedByPeerAnswer)
		return all
	end, done)
end

function call.loadedPlugins(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(loadedPluginsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "loadedPlugins", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = reading.as(from) }
		--: is(all, loadedPluginsAnswer)
		return all
	end, done)
end

function call.hasPlugin(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(hasPluginAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "hasPlugin", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:b() }
		--: is(all, hasPluginAnswer)
		return all
	end, done)
end

function call.pluginsConfigFile(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(pluginsConfigFileAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "pluginsConfigFile", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:s() }
		--: is(all, pluginsConfigFileAnswer)
		return all
	end, done)
end

function call.setPluginEnabled(object, pluginName, enabled, options, done)
	--: is(object, services.ObjectProxy)
	--: is(pluginName, String)
	--: is(enabled, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setPluginEnabled", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(pluginName)
		to:b(enabled)
	end }, "", calls.read_empty_reply, done)
end

function call.isPluginEnabled(object, pluginName, options, done)
	--: is(object, services.ObjectProxy)
	--: is(pluginName, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(isPluginEnabledAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "isPluginEnabled", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(pluginName)
	end }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:b() }
		--: is(all, isPluginEnabledAnswer)
		return all
	end, done)
end

function hear.pluginsChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "pluginsChanged", "", calls.read_empty_reply, heard)
end

function hear.linksChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "linksChanged", "", calls.read_empty_reply, heard)
end

function hear.reachableChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(reachableChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "reachableChanged", "b", function(from)
		--: is(from, wire.Reader)
		local all = { reachable = from:b() }
		--: is(all, reachableChangedSignal)
		return all
	end, heard)
end

function hear.pairStateChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(pairStateChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "pairStateChanged", "i", function(from)
		--: is(from, wire.Reader)
		local all = { pairState = from:i() }
		--: is(all, pairStateChangedSignal)
		return all
	end, heard)
end

function hear.pairingFailed(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(pairingFailedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "pairingFailed", "s", function(from)
		--: is(from, wire.Reader)
		local all = { error = from:s() }
		--: is(all, pairingFailedSignal)
		return all
	end, heard)
end

function hear.nameChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(nameChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "nameChanged", "s", function(from)
		--: is(from, wire.Reader)
		local all = { name = from:s() }
		--: is(all, nameChangedSignal)
		return all
	end, heard)
end

function hear.typeChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(typeChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "typeChanged", "s", function(from)
		--: is(from, wire.Reader)
		local all = { type_ = from:s() }
		--: is(all, typeChangedSignal)
		return all
	end, heard)
end

function hear.statusIconNameChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "statusIconNameChanged", "", calls.read_empty_reply, heard)
end

function read.type(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "type", "s", calls.readers.s, options, done)
end

function read.name(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "name", "s", calls.readers.s, options, done)
end

function read.iconName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "iconName", "s", calls.readers.s, options, done)
end

function read.verificationKey(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "verificationKey", "s", calls.readers.s, options, done)
end

function read.statusIconName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "statusIconName", "s", calls.readers.s, options, done)
end

function read.isReachable(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "isReachable", "b", calls.readers.b, options, done)
end

function read.reachableAddresses(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "reachableAddresses", "as", reading.as, options, done)
end

function read.activeProviderNames(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "activeProviderNames", "as", reading.as, options, done)
end

function read.isPaired(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "isPaired", "b", calls.readers.b, options, done)
end

function read.isPairRequested(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "isPairRequested", "b", calls.readers.b, options, done)
end

function read.isPairRequestedByPeer(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "isPairRequestedByPeer", "b", calls.readers.b, options, done)
end

function read.pairState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "pairState", "i", calls.readers.i, options, done)
end

function read.supportedPlugins(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "supportedPlugins", "as", reading.as, options, done)
end

local ROWS = {
	["type"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.type = from:s()
	end },
	["name"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.name = from:s()
	end },
	["iconName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.iconName = from:s()
	end },
	["verificationKey"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.verificationKey = from:s()
	end },
	["statusIconName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.statusIconName = from:s()
	end },
	["isReachable"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.isReachable = from:b()
	end },
	["reachableAddresses"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.reachableAddresses = reading.as(from)
	end },
	["activeProviderNames"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.activeProviderNames = reading.as(from)
	end },
	["isPaired"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.isPaired = from:b()
	end },
	["isPairRequested"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.isPairRequested = from:b()
	end },
	["isPairRequestedByPeer"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.isPairRequestedByPeer = from:b()
	end },
	["pairState"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.pairState = from:i()
	end },
	["supportedPlugins"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.supportedPlugins = reading.as(from)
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
		type = calls.newer(all.type, old.type),
		name = calls.newer(all.name, old.name),
		iconName = calls.newer(all.iconName, old.iconName),
		verificationKey = calls.newer(all.verificationKey, old.verificationKey),
		statusIconName = calls.newer(all.statusIconName, old.statusIconName),
		isReachable = calls.newer(all.isReachable, old.isReachable),
		reachableAddresses = calls.newer(all.reachableAddresses, old.reachableAddresses),
		activeProviderNames = calls.newer(all.activeProviderNames, old.activeProviderNames),
		isPaired = calls.newer(all.isPaired, old.isPaired),
		isPairRequested = calls.newer(all.isPairRequested, old.isPairRequested),
		isPairRequestedByPeer = calls.newer(all.isPairRequestedByPeer, old.isPairRequestedByPeer),
		pairState = calls.newer(all.pairState, old.pairState),
		supportedPlugins = calls.newer(all.supportedPlugins, old.supportedPlugins)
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
