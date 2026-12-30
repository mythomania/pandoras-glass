-- org.freedesktop.hostname1, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.hostname1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.hostname1"

--: GetProductUUIDAnswer = { uuid = String }
--: GetHardwareSerialAnswer = { serial = String }
--: DescribeAnswer = { json = String }
--: GetMachineInfoAnswer = { value = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Hostname = Optional(String),
--:     StaticHostname = Optional(String),
--:     PrettyHostname = Optional(String),
--:     DefaultHostname = Optional(String),
--:     HostnameSource = Optional(String),
--:     IconName = Optional(String),
--:     Chassis = Optional(String),
--:     Deployment = Optional(String),
--:     Location = Optional(String),
--:     Tags = Optional(List(String)),
--:     KernelName = Optional(String),
--:     KernelRelease = Optional(String),
--:     KernelVersion = Optional(String),
--:     OperatingSystemPrettyName = Optional(String),
--:     OperatingSystemFancyName = Optional(String),
--:     OperatingSystemCPEName = Optional(String),
--:     OperatingSystemSupportEnd = Optional(wire.Integer64),
--:     HomeURL = Optional(String),
--:     OperatingSystemImageID = Optional(String),
--:     OperatingSystemImageVersion = Optional(String),
--:     HardwareVendor = Optional(String),
--:     HardwareModel = Optional(String),
--:     HardwareSKU = Optional(String),
--:     HardwareVersion = Optional(String),
--:     FirmwareVersion = Optional(String),
--:     FirmwareVendor = Optional(String),
--:     FirmwareDate = Optional(wire.Integer64),
--:     MachineID = Optional(String),
--:     BootID = Optional(String),
--:     VSockCID = Optional(Number),
--:     ChassisAssetTag = Optional(String) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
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

function call.SetHostname(object, hostname, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(hostname, String)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetHostname", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(hostname)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.SetStaticHostname(object, hostname, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(hostname, String)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetStaticHostname", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(hostname)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.SetPrettyHostname(object, hostname, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(hostname, String)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetPrettyHostname", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(hostname)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.SetIconName(object, icon, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(icon, String)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetIconName", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(icon)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.SetChassis(object, chassis, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(chassis, String)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetChassis", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(chassis)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.SetDeployment(object, deployment, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(deployment, String)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetDeployment", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(deployment)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.SetLocation(object, location, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(location, String)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLocation", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(location)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.SetTags(object, tags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(tags, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetTags", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, tags)
	end }, "", calls.read_empty_reply, done)
end

function call.AddAndRemoveTags(object, add, remove, options, done)
	--: is(object, services.ObjectProxy)
	--: is(add, List(String))
	--: is(remove, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddAndRemoveTags", signature = "asas", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, add)
		writing.as(to, remove)
	end }, "", calls.read_empty_reply, done)
end

function call.GetProductUUID(object, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetProductUUIDAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetProductUUID", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(interactive)
	end }, "ay", function(from)
		--: is(from, wire.Reader)
		local all = { uuid = from:ay() }
		--: is(all, GetProductUUIDAnswer)
		return all
	end, done)
end

function call.GetHardwareSerial(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetHardwareSerialAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetHardwareSerial", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { serial = from:s() }
		--: is(all, GetHardwareSerialAnswer)
		return all
	end, done)
end

function call.Describe(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DescribeAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Describe", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { json = from:s() }
		--: is(all, DescribeAnswer)
		return all
	end, done)
end

function call.GetMachineInfo(object, field, options, done)
	--: is(object, services.ObjectProxy)
	--: is(field, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetMachineInfoAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetMachineInfo", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(field)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { value = from:s() }
		--: is(all, GetMachineInfoAnswer)
		return all
	end, done)
end

function read.Hostname(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Hostname", "s", calls.readers.s, options, done)
end

function read.StaticHostname(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "StaticHostname", "s", calls.readers.s, options, done)
end

function read.PrettyHostname(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PrettyHostname", "s", calls.readers.s, options, done)
end

function read.DefaultHostname(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultHostname", "s", calls.readers.s, options, done)
end

function read.HostnameSource(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HostnameSource", "s", calls.readers.s, options, done)
end

function read.IconName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IconName", "s", calls.readers.s, options, done)
end

function read.Chassis(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Chassis", "s", calls.readers.s, options, done)
end

function read.Deployment(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Deployment", "s", calls.readers.s, options, done)
end

function read.Location(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Location", "s", calls.readers.s, options, done)
end

function read.Tags(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Tags", "as", reading.as, options, done)
end

function read.KernelName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "KernelName", "s", calls.readers.s, options, done)
end

function read.KernelRelease(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "KernelRelease", "s", calls.readers.s, options, done)
end

function read.KernelVersion(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "KernelVersion", "s", calls.readers.s, options, done)
end

function read.OperatingSystemPrettyName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OperatingSystemPrettyName", "s", calls.readers.s, options, done)
end

function read.OperatingSystemFancyName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OperatingSystemFancyName", "s", calls.readers.s, options, done)
end

function read.OperatingSystemCPEName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OperatingSystemCPEName", "s", calls.readers.s, options, done)
end

function read.OperatingSystemSupportEnd(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OperatingSystemSupportEnd", "t", calls.readers.t, options, done)
end

function read.HomeURL(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HomeURL", "s", calls.readers.s, options, done)
end

function read.OperatingSystemImageID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OperatingSystemImageID", "s", calls.readers.s, options, done)
end

function read.OperatingSystemImageVersion(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OperatingSystemImageVersion", "s", calls.readers.s, options, done)
end

function read.HardwareVendor(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HardwareVendor", "s", calls.readers.s, options, done)
end

function read.HardwareModel(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HardwareModel", "s", calls.readers.s, options, done)
end

function read.HardwareSKU(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HardwareSKU", "s", calls.readers.s, options, done)
end

function read.HardwareVersion(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HardwareVersion", "s", calls.readers.s, options, done)
end

function read.FirmwareVersion(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FirmwareVersion", "s", calls.readers.s, options, done)
end

function read.FirmwareVendor(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FirmwareVendor", "s", calls.readers.s, options, done)
end

function read.FirmwareDate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FirmwareDate", "t", calls.readers.t, options, done)
end

function read.MachineID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MachineID", "ay", calls.readers.ay, options, done)
end

function read.BootID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BootID", "ay", calls.readers.ay, options, done)
end

function read.VSockCID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "VSockCID", "u", calls.readers.u, options, done)
end

function read.ChassisAssetTag(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ChassisAssetTag", "s", calls.readers.s, options, done)
end

local ROWS = {
	["Hostname"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Hostname = from:s()
	end },
	["StaticHostname"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.StaticHostname = from:s()
	end },
	["PrettyHostname"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PrettyHostname = from:s()
	end },
	["DefaultHostname"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultHostname = from:s()
	end },
	["HostnameSource"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HostnameSource = from:s()
	end },
	["IconName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IconName = from:s()
	end },
	["Chassis"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Chassis = from:s()
	end },
	["Deployment"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Deployment = from:s()
	end },
	["Location"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Location = from:s()
	end },
	["Tags"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Tags = reading.as(from)
	end },
	["KernelName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.KernelName = from:s()
	end },
	["KernelRelease"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.KernelRelease = from:s()
	end },
	["KernelVersion"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.KernelVersion = from:s()
	end },
	["OperatingSystemPrettyName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OperatingSystemPrettyName = from:s()
	end },
	["OperatingSystemFancyName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OperatingSystemFancyName = from:s()
	end },
	["OperatingSystemCPEName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OperatingSystemCPEName = from:s()
	end },
	["OperatingSystemSupportEnd"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OperatingSystemSupportEnd = from:t()
	end },
	["HomeURL"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HomeURL = from:s()
	end },
	["OperatingSystemImageID"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OperatingSystemImageID = from:s()
	end },
	["OperatingSystemImageVersion"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OperatingSystemImageVersion = from:s()
	end },
	["HardwareVendor"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HardwareVendor = from:s()
	end },
	["HardwareModel"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HardwareModel = from:s()
	end },
	["HardwareSKU"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HardwareSKU = from:s()
	end },
	["HardwareVersion"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HardwareVersion = from:s()
	end },
	["FirmwareVersion"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FirmwareVersion = from:s()
	end },
	["FirmwareVendor"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FirmwareVendor = from:s()
	end },
	["FirmwareDate"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FirmwareDate = from:t()
	end },
	["MachineID"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MachineID = from:ay()
	end },
	["BootID"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BootID = from:ay()
	end },
	["VSockCID"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.VSockCID = from:u()
	end },
	["ChassisAssetTag"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ChassisAssetTag = from:s()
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
		Hostname = calls.newer(all.Hostname, old.Hostname),
		StaticHostname = calls.newer(all.StaticHostname, old.StaticHostname),
		PrettyHostname = calls.newer(all.PrettyHostname, old.PrettyHostname),
		DefaultHostname = calls.newer(all.DefaultHostname, old.DefaultHostname),
		HostnameSource = calls.newer(all.HostnameSource, old.HostnameSource),
		IconName = calls.newer(all.IconName, old.IconName),
		Chassis = calls.newer(all.Chassis, old.Chassis),
		Deployment = calls.newer(all.Deployment, old.Deployment),
		Location = calls.newer(all.Location, old.Location),
		Tags = calls.newer(all.Tags, old.Tags),
		KernelName = calls.newer(all.KernelName, old.KernelName),
		KernelRelease = calls.newer(all.KernelRelease, old.KernelRelease),
		KernelVersion = calls.newer(all.KernelVersion, old.KernelVersion),
		OperatingSystemPrettyName = calls.newer(all.OperatingSystemPrettyName, old.OperatingSystemPrettyName),
		OperatingSystemFancyName = calls.newer(all.OperatingSystemFancyName, old.OperatingSystemFancyName),
		OperatingSystemCPEName = calls.newer(all.OperatingSystemCPEName, old.OperatingSystemCPEName),
		OperatingSystemSupportEnd = calls.newer(all.OperatingSystemSupportEnd, old.OperatingSystemSupportEnd),
		HomeURL = calls.newer(all.HomeURL, old.HomeURL),
		OperatingSystemImageID = calls.newer(all.OperatingSystemImageID, old.OperatingSystemImageID),
		OperatingSystemImageVersion = calls.newer(all.OperatingSystemImageVersion, old.OperatingSystemImageVersion),
		HardwareVendor = calls.newer(all.HardwareVendor, old.HardwareVendor),
		HardwareModel = calls.newer(all.HardwareModel, old.HardwareModel),
		HardwareSKU = calls.newer(all.HardwareSKU, old.HardwareSKU),
		HardwareVersion = calls.newer(all.HardwareVersion, old.HardwareVersion),
		FirmwareVersion = calls.newer(all.FirmwareVersion, old.FirmwareVersion),
		FirmwareVendor = calls.newer(all.FirmwareVendor, old.FirmwareVendor),
		FirmwareDate = calls.newer(all.FirmwareDate, old.FirmwareDate),
		MachineID = calls.newer(all.MachineID, old.MachineID),
		BootID = calls.newer(all.BootID, old.BootID),
		VSockCID = calls.newer(all.VSockCID, old.VSockCID),
		ChassisAssetTag = calls.newer(all.ChassisAssetTag, old.ChassisAssetTag)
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
