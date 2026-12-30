-- org.freedesktop.NetworkManager, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.NetworkManager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.NetworkManager"

--: GetDevicesAnswer = { devices = List(String) }
--: GetAllDevicesAnswer = { devices = List(String) }
--: GetDeviceByIpIfaceAnswer = { device = String }
--: ActivateConnectionAnswer = { active_connection = String }
--: AddAndActivateConnectionAnswer = { path = String, active_connection = String }
--: AddAndActivateConnection2Answer = { path = String, active_connection = String, result = Map(String, values.Variant) }
--: GetPermissionsAnswer = { permissions = Map(String, String) }
--: GetLoggingAnswer = { level = String, domains = String }
--: CheckConnectivityAnswer = { connectivity = Number }
--: stateAnswer = { state = Number }
--: CheckpointCreateAnswer = { checkpoint = String }
--: CheckpointRollbackAnswer = { result = Map(String, Number) }
--: StateChangedSignal = { state = Number }
--: DeviceAddedSignal = { device_path = String }
--: DeviceRemovedSignal = { device_path = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Devices = Optional(List(String)),
--:     AllDevices = Optional(List(String)),
--:     Checkpoints = Optional(List(String)),
--:     NetworkingEnabled = Optional(Boolean),
--:     WirelessEnabled = Optional(Boolean),
--:     WirelessHardwareEnabled = Optional(Boolean),
--:     WwanEnabled = Optional(Boolean),
--:     WwanHardwareEnabled = Optional(Boolean),
--:     WimaxEnabled = Optional(Boolean),
--:     WimaxHardwareEnabled = Optional(Boolean),
--:     RadioFlags = Optional(Number),
--:     ActiveConnections = Optional(List(String)),
--:     PrimaryConnection = Optional(String),
--:     PrimaryConnectionType = Optional(String),
--:     Metered = Optional(Number),
--:     ActivatingConnection = Optional(String),
--:     Startup = Optional(Boolean),
--:     Version = Optional(String),
--:     VersionInfo = Optional(List(Number)),
--:     Capabilities = Optional(List(Number)),
--:     State = Optional(Number),
--:     Connectivity = Optional(Number),
--:     ConnectivityCheckAvailable = Optional(Boolean),
--:     ConnectivityCheckEnabled = Optional(Boolean),
--:     ConnectivityCheckUri = Optional(String),
--:     GlobalDnsConfiguration = Optional(Map(String, values.Variant)) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local write = {}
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

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function reading.aDssE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, String))
	local map = wire.map(from, calls.readers.s, calls.readers.s)
	--: is(map, Map(String, String))
	return map
end

function reading.aDsuE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, Number))
	local map = wire.map(from, calls.readers.s, calls.readers.u)
	--: is(map, Map(String, Number))
	return map
end

function reading.au(from)
	--: is(from, wire.Reader)
	--: returns(List(Number))
	local list = wire.items(from, 4, calls.readers.u)
	--: is(list, List(Number))
	return list
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function writing.aDsaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, Map(String, values.Variant)))
	--: returns()
	wire.write_map(to, value, calls.writing.s, writing.aDsvE)
end

function writing.ao(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.o)
end

function call.Reload(object, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Reload", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(flags)
	end }, "", calls.read_empty_reply, done)
end

function call.GetDevices(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetDevicesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetDevices", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ao", function(from)
		--: is(from, wire.Reader)
		local all = { devices = reading.ao(from) }
		--: is(all, GetDevicesAnswer)
		return all
	end, done)
end

function call.GetAllDevices(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetAllDevicesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetAllDevices", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ao", function(from)
		--: is(from, wire.Reader)
		local all = { devices = reading.ao(from) }
		--: is(all, GetAllDevicesAnswer)
		return all
	end, done)
end

function call.GetDeviceByIpIface(object, iface, options, done)
	--: is(object, services.ObjectProxy)
	--: is(iface, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetDeviceByIpIfaceAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetDeviceByIpIface", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(iface)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { device = from:o() }
		--: is(all, GetDeviceByIpIfaceAnswer)
		return all
	end, done)
end

function call.ActivateConnection(object, connection, device, specific_object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(connection, String)
	--: is(device, String)
	--: is(specific_object, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ActivateConnectionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ActivateConnection", signature = "ooo", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(connection)
		to:o(device)
		to:o(specific_object)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { active_connection = from:o() }
		--: is(all, ActivateConnectionAnswer)
		return all
	end, done)
end

function call.AddAndActivateConnection(object, connection, device, specific_object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(connection, Map(String, Map(String, values.Variant)))
	--: is(device, String)
	--: is(specific_object, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AddAndActivateConnectionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddAndActivateConnection", signature = "a{sa{sv}}oo", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsaDsvEE(to, connection)
		to:o(device)
		to:o(specific_object)
	end }, "oo", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o(), active_connection = from:o() }
		--: is(all, AddAndActivateConnectionAnswer)
		return all
	end, done)
end

function call.AddAndActivateConnection2(object, connection, device, specific_object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(connection, Map(String, Map(String, values.Variant)))
	--: is(device, String)
	--: is(specific_object, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AddAndActivateConnection2Answer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddAndActivateConnection2", signature = "a{sa{sv}}ooa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsaDsvEE(to, connection)
		to:o(device)
		to:o(specific_object)
		writing.aDsvE(to, options_)
	end }, "ooa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o(), active_connection = from:o(), result = reading.aDsvE(from) }
		--: is(all, AddAndActivateConnection2Answer)
		return all
	end, done)
end

function call.DeactivateConnection(object, active_connection, options, done)
	--: is(object, services.ObjectProxy)
	--: is(active_connection, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DeactivateConnection", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(active_connection)
	end }, "", calls.read_empty_reply, done)
end

function call.Sleep(object, sleep, options, done)
	--: is(object, services.ObjectProxy)
	--: is(sleep, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Sleep", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(sleep)
	end }, "", calls.read_empty_reply, done)
end

function call.Enable(object, enable, options, done)
	--: is(object, services.ObjectProxy)
	--: is(enable, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Enable", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(enable)
	end }, "", calls.read_empty_reply, done)
end

function call.GetPermissions(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetPermissionsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetPermissions", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a{ss}", function(from)
		--: is(from, wire.Reader)
		local all = { permissions = reading.aDssE(from) }
		--: is(all, GetPermissionsAnswer)
		return all
	end, done)
end

function call.SetLogging(object, level, domains, options, done)
	--: is(object, services.ObjectProxy)
	--: is(level, String)
	--: is(domains, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLogging", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(level)
		to:s(domains)
	end }, "", calls.read_empty_reply, done)
end

function call.GetLogging(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetLoggingAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetLogging", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ss", function(from)
		--: is(from, wire.Reader)
		local all = { level = from:s(), domains = from:s() }
		--: is(all, GetLoggingAnswer)
		return all
	end, done)
end

function call.CheckConnectivity(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CheckConnectivityAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CheckConnectivity", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { connectivity = from:u() }
		--: is(all, CheckConnectivityAnswer)
		return all
	end, done)
end

function call.state(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(stateAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "state", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { state = from:u() }
		--: is(all, stateAnswer)
		return all
	end, done)
end

function call.CheckpointCreate(object, devices, rollback_timeout, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(devices, List(String))
	--: is(rollback_timeout, Number)
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CheckpointCreateAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CheckpointCreate", signature = "aouu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.ao(to, devices)
		to:u(rollback_timeout)
		to:u(flags)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { checkpoint = from:o() }
		--: is(all, CheckpointCreateAnswer)
		return all
	end, done)
end

function call.CheckpointDestroy(object, checkpoint, options, done)
	--: is(object, services.ObjectProxy)
	--: is(checkpoint, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CheckpointDestroy", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(checkpoint)
	end }, "", calls.read_empty_reply, done)
end

function call.CheckpointRollback(object, checkpoint, options, done)
	--: is(object, services.ObjectProxy)
	--: is(checkpoint, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CheckpointRollbackAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CheckpointRollback", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(checkpoint)
	end }, "a{su}", function(from)
		--: is(from, wire.Reader)
		local all = { result = reading.aDsuE(from) }
		--: is(all, CheckpointRollbackAnswer)
		return all
	end, done)
end

function call.CheckpointAdjustRollbackTimeout(object, checkpoint, add_timeout, options, done)
	--: is(object, services.ObjectProxy)
	--: is(checkpoint, String)
	--: is(add_timeout, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CheckpointAdjustRollbackTimeout", signature = "ou", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(checkpoint)
		to:u(add_timeout)
	end }, "", calls.read_empty_reply, done)
end

function hear.CheckPermissions(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "CheckPermissions", "", calls.read_empty_reply, heard)
end

function hear.StateChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(StateChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "StateChanged", "u", function(from)
		--: is(from, wire.Reader)
		local all = { state = from:u() }
		--: is(all, StateChangedSignal)
		return all
	end, heard)
end

function hear.DeviceAdded(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(DeviceAddedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "DeviceAdded", "o", function(from)
		--: is(from, wire.Reader)
		local all = { device_path = from:o() }
		--: is(all, DeviceAddedSignal)
		return all
	end, heard)
end

function hear.DeviceRemoved(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(DeviceRemovedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "DeviceRemoved", "o", function(from)
		--: is(from, wire.Reader)
		local all = { device_path = from:o() }
		--: is(all, DeviceRemovedSignal)
		return all
	end, heard)
end

function read.Devices(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Devices", "ao", reading.ao, options, done)
end

function read.AllDevices(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AllDevices", "ao", reading.ao, options, done)
end

function read.Checkpoints(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Checkpoints", "ao", reading.ao, options, done)
end

function read.NetworkingEnabled(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NetworkingEnabled", "b", calls.readers.b, options, done)
end

function read.WirelessEnabled(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WirelessEnabled", "b", calls.readers.b, options, done)
end

function write.WirelessEnabled(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "WirelessEnabled", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

function read.WirelessHardwareEnabled(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WirelessHardwareEnabled", "b", calls.readers.b, options, done)
end

function read.WwanEnabled(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WwanEnabled", "b", calls.readers.b, options, done)
end

function write.WwanEnabled(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "WwanEnabled", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

function read.WwanHardwareEnabled(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WwanHardwareEnabled", "b", calls.readers.b, options, done)
end

function read.WimaxEnabled(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WimaxEnabled", "b", calls.readers.b, options, done)
end

function write.WimaxEnabled(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "WimaxEnabled", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

function read.WimaxHardwareEnabled(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WimaxHardwareEnabled", "b", calls.readers.b, options, done)
end

function read.RadioFlags(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RadioFlags", "u", calls.readers.u, options, done)
end

function read.ActiveConnections(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ActiveConnections", "ao", reading.ao, options, done)
end

function read.PrimaryConnection(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PrimaryConnection", "o", calls.readers.o, options, done)
end

function read.PrimaryConnectionType(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PrimaryConnectionType", "s", calls.readers.s, options, done)
end

function read.Metered(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Metered", "u", calls.readers.u, options, done)
end

function read.ActivatingConnection(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ActivatingConnection", "o", calls.readers.o, options, done)
end

function read.Startup(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Startup", "b", calls.readers.b, options, done)
end

function read.Version(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Version", "s", calls.readers.s, options, done)
end

function read.VersionInfo(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Number)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "VersionInfo", "au", reading.au, options, done)
end

function read.Capabilities(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Number)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Capabilities", "au", reading.au, options, done)
end

function read.State(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "State", "u", calls.readers.u, options, done)
end

function read.Connectivity(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Connectivity", "u", calls.readers.u, options, done)
end

function read.ConnectivityCheckAvailable(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ConnectivityCheckAvailable", "b", calls.readers.b, options, done)
end

function read.ConnectivityCheckEnabled(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ConnectivityCheckEnabled", "b", calls.readers.b, options, done)
end

function write.ConnectivityCheckEnabled(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "ConnectivityCheckEnabled", "b", function(to)
		--: is(to, wire.Writer)
		to:b(value)
	end, options, done)
end

function read.ConnectivityCheckUri(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ConnectivityCheckUri", "s", calls.readers.s, options, done)
end

function read.GlobalDnsConfiguration(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(String, values.Variant)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "GlobalDnsConfiguration", "a{sv}", reading.aDsvE, options, done)
end

function write.GlobalDnsConfiguration(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "GlobalDnsConfiguration", "a{sv}", function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, value)
	end, options, done)
end

local ROWS = {
	["Devices"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Devices = reading.ao(from)
	end },
	["AllDevices"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AllDevices = reading.ao(from)
	end },
	["Checkpoints"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Checkpoints = reading.ao(from)
	end },
	["NetworkingEnabled"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NetworkingEnabled = from:b()
	end },
	["WirelessEnabled"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WirelessEnabled = from:b()
	end },
	["WirelessHardwareEnabled"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WirelessHardwareEnabled = from:b()
	end },
	["WwanEnabled"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WwanEnabled = from:b()
	end },
	["WwanHardwareEnabled"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WwanHardwareEnabled = from:b()
	end },
	["WimaxEnabled"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WimaxEnabled = from:b()
	end },
	["WimaxHardwareEnabled"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WimaxHardwareEnabled = from:b()
	end },
	["RadioFlags"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RadioFlags = from:u()
	end },
	["ActiveConnections"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ActiveConnections = reading.ao(from)
	end },
	["PrimaryConnection"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PrimaryConnection = from:o()
	end },
	["PrimaryConnectionType"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PrimaryConnectionType = from:s()
	end },
	["Metered"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Metered = from:u()
	end },
	["ActivatingConnection"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ActivatingConnection = from:o()
	end },
	["Startup"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Startup = from:b()
	end },
	["Version"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Version = from:s()
	end },
	["VersionInfo"] = { signature = "au", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.VersionInfo = reading.au(from)
	end },
	["Capabilities"] = { signature = "au", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Capabilities = reading.au(from)
	end },
	["State"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.State = from:u()
	end },
	["Connectivity"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Connectivity = from:u()
	end },
	["ConnectivityCheckAvailable"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ConnectivityCheckAvailable = from:b()
	end },
	["ConnectivityCheckEnabled"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ConnectivityCheckEnabled = from:b()
	end },
	["ConnectivityCheckUri"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ConnectivityCheckUri = from:s()
	end },
	["GlobalDnsConfiguration"] = { signature = "a{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.GlobalDnsConfiguration = reading.aDsvE(from)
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
		Devices = calls.newer(all.Devices, old.Devices),
		AllDevices = calls.newer(all.AllDevices, old.AllDevices),
		Checkpoints = calls.newer(all.Checkpoints, old.Checkpoints),
		NetworkingEnabled = calls.newer(all.NetworkingEnabled, old.NetworkingEnabled),
		WirelessEnabled = calls.newer(all.WirelessEnabled, old.WirelessEnabled),
		WirelessHardwareEnabled = calls.newer(all.WirelessHardwareEnabled, old.WirelessHardwareEnabled),
		WwanEnabled = calls.newer(all.WwanEnabled, old.WwanEnabled),
		WwanHardwareEnabled = calls.newer(all.WwanHardwareEnabled, old.WwanHardwareEnabled),
		WimaxEnabled = calls.newer(all.WimaxEnabled, old.WimaxEnabled),
		WimaxHardwareEnabled = calls.newer(all.WimaxHardwareEnabled, old.WimaxHardwareEnabled),
		RadioFlags = calls.newer(all.RadioFlags, old.RadioFlags),
		ActiveConnections = calls.newer(all.ActiveConnections, old.ActiveConnections),
		PrimaryConnection = calls.newer(all.PrimaryConnection, old.PrimaryConnection),
		PrimaryConnectionType = calls.newer(all.PrimaryConnectionType, old.PrimaryConnectionType),
		Metered = calls.newer(all.Metered, old.Metered),
		ActivatingConnection = calls.newer(all.ActivatingConnection, old.ActivatingConnection),
		Startup = calls.newer(all.Startup, old.Startup),
		Version = calls.newer(all.Version, old.Version),
		VersionInfo = calls.newer(all.VersionInfo, old.VersionInfo),
		Capabilities = calls.newer(all.Capabilities, old.Capabilities),
		State = calls.newer(all.State, old.State),
		Connectivity = calls.newer(all.Connectivity, old.Connectivity),
		ConnectivityCheckAvailable = calls.newer(all.ConnectivityCheckAvailable, old.ConnectivityCheckAvailable),
		ConnectivityCheckEnabled = calls.newer(all.ConnectivityCheckEnabled, old.ConnectivityCheckEnabled),
		ConnectivityCheckUri = calls.newer(all.ConnectivityCheckUri, old.ConnectivityCheckUri),
		GlobalDnsConfiguration = calls.newer(all.GlobalDnsConfiguration, old.GlobalDnsConfiguration)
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
