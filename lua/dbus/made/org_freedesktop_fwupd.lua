-- org.freedesktop.fwupd, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.fwupd.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.fwupd"

--: GetDevicesAnswer = { devices = List(Map(String, values.Variant)) }
--: GetPluginsAnswer = { plugins = List(Map(String, values.Variant)) }
--: GetReleasesAnswer = { releases = List(Map(String, values.Variant)) }
--: GetDowngradesAnswer = { releases = List(Map(String, values.Variant)) }
--: GetUpgradesAnswer = { releases = List(Map(String, values.Variant)) }
--: GetDetailsAnswer = { results = List(Map(String, values.Variant)) }
--: GetHistoryAnswer = { devices = List(Map(String, values.Variant)) }
--: GetHostSecurityAttrsAnswer = { attrs = List(Map(String, values.Variant)) }
--: GetHostSecurityEventsAnswer = { attrs = List(Map(String, values.Variant)) }
--: GetReportMetadataAnswer = { attrs = Map(String, String) }
--: GetResultsAnswer = { results = Map(String, values.Variant) }
--: GetRemotesAnswer = { results = List(Map(String, values.Variant)) }
--: GetApprovedFirmwareAnswer = { checksums = List(String) }
--: SelfSignAnswer = { sig = String }
--: GetBiosSettingsAnswer = { attrs = List(Map(String, values.Variant)) }
--: InhibitAnswer = { inhibit_id = String }
--: SearchAnswer = { results = List(Map(String, values.Variant)) }
--: DeviceAddedSignal = { device = Map(String, values.Variant) }
--: DeviceRemovedSignal = { device = Map(String, values.Variant) }
--: DeviceChangedSignal = { device = Map(String, values.Variant) }
--: DeviceRequestSignal = { request = Map(String, values.Variant) }
--: Struct_ss = { item1 = String, item2 = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { DaemonVersion = Optional(String),
--:     HostBkc = Optional(String),
--:     HostVendor = Optional(String),
--:     HostProduct = Optional(String),
--:     HostMachineId = Optional(String),
--:     HostSecurityId = Optional(String),
--:     Tainted = Optional(Boolean),
--:     Interactive = Optional(Boolean),
--:     Status = Optional(Number),
--:     Percentage = Optional(Number),
--:     PercentageFull = Optional(Number),
--:     BatteryLevel = Optional(Number),
--:     BatteryThreshold = Optional(Number),
--:     OnlyTrusted = Optional(Boolean),
--:     Hwids = Optional(List(Struct_ss)) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}
local writing = {}

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function reading.aaDsvE(from)
	--: is(from, wire.Reader)
	--: returns(List(Map(String, values.Variant)))
	local list = wire.items(from, 4, reading.aDsvE)
	--: is(list, List(Map(String, values.Variant)))
	return list
end

function reading.aDssE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, String))
	local map = wire.map(from, calls.readers.s, calls.readers.s)
	--: is(map, Map(String, String))
	return map
end

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function reading.SssE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ss)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s() }
	--: is(struct, Struct_ss)
	return struct
end

function reading.aSssE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ss))
	local list = wire.items(from, 8, reading.SssE)
	--: is(list, List(Struct_ss))
	return list
end

function writing.aDssE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, String))
	--: returns()
	wire.write_map(to, value, calls.writing.s, calls.writing.s)
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function call.GetDevices(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetDevicesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetDevices", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "aa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { devices = reading.aaDsvE(from) }
		--: is(all, GetDevicesAnswer)
		return all
	end, done)
end

function call.GetPlugins(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetPluginsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetPlugins", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "aa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { plugins = reading.aaDsvE(from) }
		--: is(all, GetPluginsAnswer)
		return all
	end, done)
end

function call.GetReleases(object, device_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(device_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetReleasesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetReleases", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(device_id)
	end }, "aa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { releases = reading.aaDsvE(from) }
		--: is(all, GetReleasesAnswer)
		return all
	end, done)
end

function call.GetDowngrades(object, device_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(device_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetDowngradesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetDowngrades", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(device_id)
	end }, "aa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { releases = reading.aaDsvE(from) }
		--: is(all, GetDowngradesAnswer)
		return all
	end, done)
end

function call.GetUpgrades(object, device_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(device_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetUpgradesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetUpgrades", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(device_id)
	end }, "aa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { releases = reading.aaDsvE(from) }
		--: is(all, GetUpgradesAnswer)
		return all
	end, done)
end

function call.GetDetails(object, handle, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, libc.Descriptor)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetDetailsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetDetails", signature = "h", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(handle)
	end }, "aa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { results = reading.aaDsvE(from) }
		--: is(all, GetDetailsAnswer)
		return all
	end, done)
end

function call.GetHistory(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetHistoryAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetHistory", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "aa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { devices = reading.aaDsvE(from) }
		--: is(all, GetHistoryAnswer)
		return all
	end, done)
end

function call.GetHostSecurityAttrs(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetHostSecurityAttrsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetHostSecurityAttrs", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "aa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { attrs = reading.aaDsvE(from) }
		--: is(all, GetHostSecurityAttrsAnswer)
		return all
	end, done)
end

function call.GetHostSecurityEvents(object, limit, options, done)
	--: is(object, services.ObjectProxy)
	--: is(limit, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetHostSecurityEventsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetHostSecurityEvents", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(limit)
	end }, "aa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { attrs = reading.aaDsvE(from) }
		--: is(all, GetHostSecurityEventsAnswer)
		return all
	end, done)
end

function call.GetReportMetadata(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetReportMetadataAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetReportMetadata", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a{ss}", function(from)
		--: is(from, wire.Reader)
		local all = { attrs = reading.aDssE(from) }
		--: is(all, GetReportMetadataAnswer)
		return all
	end, done)
end

function call.SetHints(object, hints, options, done)
	--: is(object, services.ObjectProxy)
	--: is(hints, Map(String, String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetHints", signature = "a{ss}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDssE(to, hints)
	end }, "", calls.read_empty_reply, done)
end

function call.Install(object, id, handle, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(id, String)
	--: is(handle, libc.Descriptor)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Install", signature = "sha{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(id)
		to:h(handle)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.Verify(object, id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Verify", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(id)
	end }, "", calls.read_empty_reply, done)
end

function call.VerifyUpdate(object, id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "VerifyUpdate", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(id)
	end }, "", calls.read_empty_reply, done)
end

function call.Unlock(object, id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Unlock", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(id)
	end }, "", calls.read_empty_reply, done)
end

function call.Activate(object, id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Activate", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(id)
	end }, "", calls.read_empty_reply, done)
end

function call.GetResults(object, id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetResultsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetResults", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(id)
	end }, "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { results = reading.aDsvE(from) }
		--: is(all, GetResultsAnswer)
		return all
	end, done)
end

function call.GetRemotes(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetRemotesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetRemotes", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "aa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { results = reading.aaDsvE(from) }
		--: is(all, GetRemotesAnswer)
		return all
	end, done)
end

function call.GetApprovedFirmware(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetApprovedFirmwareAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetApprovedFirmware", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { checksums = reading.as(from) }
		--: is(all, GetApprovedFirmwareAnswer)
		return all
	end, done)
end

function call.SetApprovedFirmware(object, checksums, options, done)
	--: is(object, services.ObjectProxy)
	--: is(checksums, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetApprovedFirmware", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, checksums)
	end }, "", calls.read_empty_reply, done)
end

function call.SetFeatureFlags(object, feature_flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(feature_flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetFeatureFlags", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(feature_flags)
	end }, "", calls.read_empty_reply, done)
end

function call.ClearResults(object, id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ClearResults", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(id)
	end }, "", calls.read_empty_reply, done)
end

function call.ModifyDevice(object, device_id, key, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(device_id, String)
	--: is(key, String)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ModifyDevice", signature = "sss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(device_id)
		to:s(key)
		to:s(value)
	end }, "", calls.read_empty_reply, done)
end

function call.ModifyConfig(object, section, key, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(section, String)
	--: is(key, String)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ModifyConfig", signature = "sss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(section)
		to:s(key)
		to:s(value)
	end }, "", calls.read_empty_reply, done)
end

function call.ResetConfig(object, section, options, done)
	--: is(object, services.ObjectProxy)
	--: is(section, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResetConfig", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(section)
	end }, "", calls.read_empty_reply, done)
end

function call.UpdateMetadata(object, remote_id, data, signature, options, done)
	--: is(object, services.ObjectProxy)
	--: is(remote_id, String)
	--: is(data, libc.Descriptor)
	--: is(signature, libc.Descriptor)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UpdateMetadata", signature = "shh", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(remote_id)
		to:h(data)
		to:h(signature)
	end }, "", calls.read_empty_reply, done)
end

function call.ModifyRemote(object, remote_id, key, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(remote_id, String)
	--: is(key, String)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ModifyRemote", signature = "sss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(remote_id)
		to:s(key)
		to:s(value)
	end }, "", calls.read_empty_reply, done)
end

function call.CleanRemote(object, remote_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(remote_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CleanRemote", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(remote_id)
	end }, "", calls.read_empty_reply, done)
end

function call.FixHostSecurityAttr(object, appstream_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(appstream_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "FixHostSecurityAttr", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(appstream_id)
	end }, "", calls.read_empty_reply, done)
end

function call.UndoHostSecurityAttr(object, appstream_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(appstream_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UndoHostSecurityAttr", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(appstream_id)
	end }, "", calls.read_empty_reply, done)
end

function call.SelfSign(object, data, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(data, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(SelfSignAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SelfSign", signature = "sa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(data)
		writing.aDsvE(to, options_)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { sig = from:s() }
		--: is(all, SelfSignAnswer)
		return all
	end, done)
end

function call.SetBiosSettings(object, settings, options, done)
	--: is(object, services.ObjectProxy)
	--: is(settings, Map(String, String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetBiosSettings", signature = "a{ss}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDssE(to, settings)
	end }, "", calls.read_empty_reply, done)
end

function call.GetBiosSettings(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetBiosSettingsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetBiosSettings", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "aa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { attrs = reading.aaDsvE(from) }
		--: is(all, GetBiosSettingsAnswer)
		return all
	end, done)
end

function call.Inhibit(object, reason, options, done)
	--: is(object, services.ObjectProxy)
	--: is(reason, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(InhibitAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Inhibit", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(reason)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { inhibit_id = from:s() }
		--: is(all, InhibitAnswer)
		return all
	end, done)
end

function call.Uninhibit(object, inhibit_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(inhibit_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Uninhibit", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(inhibit_id)
	end }, "", calls.read_empty_reply, done)
end

function call.Quit(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Quit", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.EmulationLoad(object, handle, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, libc.Descriptor)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EmulationLoad", signature = "h", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(handle)
	end }, "", calls.read_empty_reply, done)
end

function call.EmulationSave(object, handle, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, libc.Descriptor)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EmulationSave", signature = "h", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(handle)
	end }, "", calls.read_empty_reply, done)
end

function call.Search(object, token, options, done)
	--: is(object, services.ObjectProxy)
	--: is(token, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(SearchAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Search", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(token)
	end }, "aa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { results = reading.aaDsvE(from) }
		--: is(all, SearchAnswer)
		return all
	end, done)
end

function hear.Changed(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Changed", "", calls.read_empty_reply, heard)
end

function hear.DeviceAdded(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(DeviceAddedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "DeviceAdded", "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { device = reading.aDsvE(from) }
		--: is(all, DeviceAddedSignal)
		return all
	end, heard)
end

function hear.DeviceRemoved(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(DeviceRemovedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "DeviceRemoved", "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { device = reading.aDsvE(from) }
		--: is(all, DeviceRemovedSignal)
		return all
	end, heard)
end

function hear.DeviceChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(DeviceChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "DeviceChanged", "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { device = reading.aDsvE(from) }
		--: is(all, DeviceChangedSignal)
		return all
	end, heard)
end

function hear.DeviceRequest(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(DeviceRequestSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "DeviceRequest", "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { request = reading.aDsvE(from) }
		--: is(all, DeviceRequestSignal)
		return all
	end, heard)
end

function read.DaemonVersion(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DaemonVersion", "s", calls.readers.s, options, done)
end

function read.HostBkc(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HostBkc", "s", calls.readers.s, options, done)
end

function read.HostVendor(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HostVendor", "s", calls.readers.s, options, done)
end

function read.HostProduct(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HostProduct", "s", calls.readers.s, options, done)
end

function read.HostMachineId(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HostMachineId", "s", calls.readers.s, options, done)
end

function read.HostSecurityId(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HostSecurityId", "s", calls.readers.s, options, done)
end

function read.Tainted(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Tainted", "b", calls.readers.b, options, done)
end

function read.Interactive(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Interactive", "b", calls.readers.b, options, done)
end

function read.Status(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Status", "u", calls.readers.u, options, done)
end

function read.Percentage(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Percentage", "u", calls.readers.u, options, done)
end

function read.PercentageFull(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PercentageFull", "d", calls.readers.d, options, done)
end

function read.BatteryLevel(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BatteryLevel", "u", calls.readers.u, options, done)
end

function read.BatteryThreshold(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BatteryThreshold", "u", calls.readers.u, options, done)
end

function read.OnlyTrusted(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OnlyTrusted", "b", calls.readers.b, options, done)
end

function read.Hwids(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_ss)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Hwids", "a(ss)", reading.aSssE, options, done)
end

local ROWS = {
	["DaemonVersion"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DaemonVersion = from:s()
	end },
	["HostBkc"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HostBkc = from:s()
	end },
	["HostVendor"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HostVendor = from:s()
	end },
	["HostProduct"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HostProduct = from:s()
	end },
	["HostMachineId"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HostMachineId = from:s()
	end },
	["HostSecurityId"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HostSecurityId = from:s()
	end },
	["Tainted"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Tainted = from:b()
	end },
	["Interactive"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Interactive = from:b()
	end },
	["Status"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Status = from:u()
	end },
	["Percentage"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Percentage = from:u()
	end },
	["PercentageFull"] = { signature = "d", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PercentageFull = from:d()
	end },
	["BatteryLevel"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BatteryLevel = from:u()
	end },
	["BatteryThreshold"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BatteryThreshold = from:u()
	end },
	["OnlyTrusted"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OnlyTrusted = from:b()
	end },
	["Hwids"] = { signature = "a(ss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Hwids = reading.aSssE(from)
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
		DaemonVersion = calls.newer(all.DaemonVersion, old.DaemonVersion),
		HostBkc = calls.newer(all.HostBkc, old.HostBkc),
		HostVendor = calls.newer(all.HostVendor, old.HostVendor),
		HostProduct = calls.newer(all.HostProduct, old.HostProduct),
		HostMachineId = calls.newer(all.HostMachineId, old.HostMachineId),
		HostSecurityId = calls.newer(all.HostSecurityId, old.HostSecurityId),
		Tainted = calls.newer(all.Tainted, old.Tainted),
		Interactive = calls.newer(all.Interactive, old.Interactive),
		Status = calls.newer(all.Status, old.Status),
		Percentage = calls.newer(all.Percentage, old.Percentage),
		PercentageFull = calls.newer(all.PercentageFull, old.PercentageFull),
		BatteryLevel = calls.newer(all.BatteryLevel, old.BatteryLevel),
		BatteryThreshold = calls.newer(all.BatteryThreshold, old.BatteryThreshold),
		OnlyTrusted = calls.newer(all.OnlyTrusted, old.OnlyTrusted),
		Hwids = calls.newer(all.Hwids, old.Hwids)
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
