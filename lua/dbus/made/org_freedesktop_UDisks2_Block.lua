-- org.freedesktop.UDisks2.Block, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.UDisks2.Block.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.UDisks2.Block"

--: Struct_saDsvE = { item1 = String, item2 = Map(String, values.Variant) }
--: GetSecretConfigurationAnswer = { configuration = List(Struct_saDsvE) }
--: OpenForBackupAnswer = { fd = libc.Descriptor }
--: OpenForRestoreAnswer = { fd = libc.Descriptor }
--: OpenForBenchmarkAnswer = { fd = libc.Descriptor }
--: OpenDeviceAnswer = { fd = libc.Descriptor }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Device = Optional(String),
--:     PreferredDevice = Optional(String),
--:     Symlinks = Optional(List(String)),
--:     DeviceNumber = Optional(wire.Integer64),
--:     Id = Optional(String),
--:     Size = Optional(wire.Integer64),
--:     ReadOnly = Optional(Boolean),
--:     Drive = Optional(String),
--:     MDRaid = Optional(String),
--:     MDRaidMember = Optional(String),
--:     IdUsage = Optional(String),
--:     IdType = Optional(String),
--:     IdVersion = Optional(String),
--:     IdLabel = Optional(String),
--:     IdUUID = Optional(String),
--:     Configuration = Optional(List(Struct_saDsvE)),
--:     CryptoBackingDevice = Optional(String),
--:     HintPartitionable = Optional(Boolean),
--:     HintSystem = Optional(Boolean),
--:     HintIgnore = Optional(Boolean),
--:     HintAuto = Optional(Boolean),
--:     HintName = Optional(String),
--:     HintIconName = Optional(String),
--:     HintSymbolicIconName = Optional(String),
--:     UserspaceMountOptions = Optional(List(String)) }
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

function reading.SsaDsvEE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_saDsvE)
	from:struct()
	local struct = { item1 = from:s(), item2 = reading.aDsvE(from) }
	--: is(struct, Struct_saDsvE)
	return struct
end

function reading.aSsaDsvEE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_saDsvE))
	local list = wire.items(from, 8, reading.SsaDsvEE)
	--: is(list, List(Struct_saDsvE))
	return list
end

function reading.aay(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.ay)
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

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function writing.SsaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_saDsvE)
	--: returns()
	to:struct()
	to:s(value.item1)
	writing.aDsvE(to, value.item2)
end

function call.AddConfigurationItem(object, item, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(item, Struct_saDsvE)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddConfigurationItem", signature = "(sa{sv})a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.SsaDsvEE(to, item)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.RemoveConfigurationItem(object, item, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(item, Struct_saDsvE)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RemoveConfigurationItem", signature = "(sa{sv})a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.SsaDsvEE(to, item)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.UpdateConfigurationItem(object, old_item, new_item, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(old_item, Struct_saDsvE)
	--: is(new_item, Struct_saDsvE)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UpdateConfigurationItem", signature = "(sa{sv})(sa{sv})a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.SsaDsvEE(to, old_item)
		writing.SsaDsvEE(to, new_item)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.GetSecretConfiguration(object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetSecretConfigurationAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetSecretConfiguration", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "a(sa{sv})", function(from)
		--: is(from, wire.Reader)
		local all = { configuration = reading.aSsaDsvEE(from) }
		--: is(all, GetSecretConfigurationAnswer)
		return all
	end, done)
end

function call.Format(object, type_, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(type_, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Format", signature = "sa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(type_)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.OpenForBackup(object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(OpenForBackupAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "OpenForBackup", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { fd = from:h() }
		--: is(all, OpenForBackupAnswer)
		return all
	end, done)
end

function call.OpenForRestore(object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(OpenForRestoreAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "OpenForRestore", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { fd = from:h() }
		--: is(all, OpenForRestoreAnswer)
		return all
	end, done)
end

function call.OpenForBenchmark(object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(OpenForBenchmarkAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "OpenForBenchmark", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { fd = from:h() }
		--: is(all, OpenForBenchmarkAnswer)
		return all
	end, done)
end

function call.OpenDevice(object, mode, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(mode, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(OpenDeviceAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "OpenDevice", signature = "sa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(mode)
		writing.aDsvE(to, options_)
	end }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { fd = from:h() }
		--: is(all, OpenDeviceAnswer)
		return all
	end, done)
end

function call.Rescan(object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Rescan", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.RestoreEncryptedHeader(object, backup_file, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(backup_file, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RestoreEncryptedHeader", signature = "sa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(backup_file)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function read.Device(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Device", "ay", calls.readers.ay, options, done)
end

function read.PreferredDevice(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PreferredDevice", "ay", calls.readers.ay, options, done)
end

function read.Symlinks(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Symlinks", "aay", reading.aay, options, done)
end

function read.DeviceNumber(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DeviceNumber", "t", calls.readers.t, options, done)
end

function read.Id(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Id", "s", calls.readers.s, options, done)
end

function read.Size(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Size", "t", calls.readers.t, options, done)
end

function read.ReadOnly(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ReadOnly", "b", calls.readers.b, options, done)
end

function read.Drive(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Drive", "o", calls.readers.o, options, done)
end

function read.MDRaid(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MDRaid", "o", calls.readers.o, options, done)
end

function read.MDRaidMember(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MDRaidMember", "o", calls.readers.o, options, done)
end

function read.IdUsage(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IdUsage", "s", calls.readers.s, options, done)
end

function read.IdType(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IdType", "s", calls.readers.s, options, done)
end

function read.IdVersion(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IdVersion", "s", calls.readers.s, options, done)
end

function read.IdLabel(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IdLabel", "s", calls.readers.s, options, done)
end

function read.IdUUID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IdUUID", "s", calls.readers.s, options, done)
end

function read.Configuration(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_saDsvE)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Configuration", "a(sa{sv})", reading.aSsaDsvEE, options, done)
end

function read.CryptoBackingDevice(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CryptoBackingDevice", "o", calls.readers.o, options, done)
end

function read.HintPartitionable(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HintPartitionable", "b", calls.readers.b, options, done)
end

function read.HintSystem(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HintSystem", "b", calls.readers.b, options, done)
end

function read.HintIgnore(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HintIgnore", "b", calls.readers.b, options, done)
end

function read.HintAuto(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HintAuto", "b", calls.readers.b, options, done)
end

function read.HintName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HintName", "s", calls.readers.s, options, done)
end

function read.HintIconName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HintIconName", "s", calls.readers.s, options, done)
end

function read.HintSymbolicIconName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HintSymbolicIconName", "s", calls.readers.s, options, done)
end

function read.UserspaceMountOptions(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UserspaceMountOptions", "as", reading.as, options, done)
end

local ROWS = {
	["Device"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Device = from:ay()
	end },
	["PreferredDevice"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PreferredDevice = from:ay()
	end },
	["Symlinks"] = { signature = "aay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Symlinks = reading.aay(from)
	end },
	["DeviceNumber"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DeviceNumber = from:t()
	end },
	["Id"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Id = from:s()
	end },
	["Size"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Size = from:t()
	end },
	["ReadOnly"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ReadOnly = from:b()
	end },
	["Drive"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Drive = from:o()
	end },
	["MDRaid"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MDRaid = from:o()
	end },
	["MDRaidMember"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MDRaidMember = from:o()
	end },
	["IdUsage"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IdUsage = from:s()
	end },
	["IdType"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IdType = from:s()
	end },
	["IdVersion"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IdVersion = from:s()
	end },
	["IdLabel"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IdLabel = from:s()
	end },
	["IdUUID"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IdUUID = from:s()
	end },
	["Configuration"] = { signature = "a(sa{sv})", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Configuration = reading.aSsaDsvEE(from)
	end },
	["CryptoBackingDevice"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CryptoBackingDevice = from:o()
	end },
	["HintPartitionable"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HintPartitionable = from:b()
	end },
	["HintSystem"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HintSystem = from:b()
	end },
	["HintIgnore"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HintIgnore = from:b()
	end },
	["HintAuto"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HintAuto = from:b()
	end },
	["HintName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HintName = from:s()
	end },
	["HintIconName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HintIconName = from:s()
	end },
	["HintSymbolicIconName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HintSymbolicIconName = from:s()
	end },
	["UserspaceMountOptions"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UserspaceMountOptions = reading.as(from)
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
		Device = calls.newer(all.Device, old.Device),
		PreferredDevice = calls.newer(all.PreferredDevice, old.PreferredDevice),
		Symlinks = calls.newer(all.Symlinks, old.Symlinks),
		DeviceNumber = calls.newer(all.DeviceNumber, old.DeviceNumber),
		Id = calls.newer(all.Id, old.Id),
		Size = calls.newer(all.Size, old.Size),
		ReadOnly = calls.newer(all.ReadOnly, old.ReadOnly),
		Drive = calls.newer(all.Drive, old.Drive),
		MDRaid = calls.newer(all.MDRaid, old.MDRaid),
		MDRaidMember = calls.newer(all.MDRaidMember, old.MDRaidMember),
		IdUsage = calls.newer(all.IdUsage, old.IdUsage),
		IdType = calls.newer(all.IdType, old.IdType),
		IdVersion = calls.newer(all.IdVersion, old.IdVersion),
		IdLabel = calls.newer(all.IdLabel, old.IdLabel),
		IdUUID = calls.newer(all.IdUUID, old.IdUUID),
		Configuration = calls.newer(all.Configuration, old.Configuration),
		CryptoBackingDevice = calls.newer(all.CryptoBackingDevice, old.CryptoBackingDevice),
		HintPartitionable = calls.newer(all.HintPartitionable, old.HintPartitionable),
		HintSystem = calls.newer(all.HintSystem, old.HintSystem),
		HintIgnore = calls.newer(all.HintIgnore, old.HintIgnore),
		HintAuto = calls.newer(all.HintAuto, old.HintAuto),
		HintName = calls.newer(all.HintName, old.HintName),
		HintIconName = calls.newer(all.HintIconName, old.HintIconName),
		HintSymbolicIconName = calls.newer(all.HintSymbolicIconName, old.HintSymbolicIconName),
		UserspaceMountOptions = calls.newer(all.UserspaceMountOptions, old.UserspaceMountOptions)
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
