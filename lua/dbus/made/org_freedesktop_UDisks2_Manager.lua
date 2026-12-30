-- org.freedesktop.UDisks2.Manager, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.UDisks2.Manager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.UDisks2.Manager"

--: Struct_bs = { item1 = Boolean, item2 = String }
--: CanFormatAnswer = { available = Struct_bs }
--: Struct_bts = { item1 = Boolean, item2 = wire.Integer64, item3 = String }
--: CanResizeAnswer = { available = Struct_bts }
--: CanCheckAnswer = { available = Struct_bs }
--: CanRepairAnswer = { available = Struct_bs }
--: LoopSetupAnswer = { resulting_device = String }
--: MDRaidCreateAnswer = { resulting_array = String }
--: GetBlockDevicesAnswer = { block_objects = List(String) }
--: GetDrivesAnswer = { drive_objects = List(String) }
--: ResolveDeviceAnswer = { devices = List(String) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Version = Optional(String),
--:     SupportedFilesystems = Optional(List(String)),
--:     SupportedEncryptionTypes = Optional(List(String)),
--:     DefaultEncryptionType = Optional(String) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.SbsE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_bs)
	from:struct()
	local struct = { item1 = from:b(), item2 = from:s() }
	--: is(struct, Struct_bs)
	return struct
end

function reading.SbtsE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_bts)
	from:struct()
	local struct = { item1 = from:b(), item2 = from:t(), item3 = from:s() }
	--: is(struct, Struct_bts)
	return struct
end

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

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function writing.ao(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.o)
end

function call.CanFormat(object, type_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(type_, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CanFormatAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CanFormat", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(type_)
	end }, "(bs)", function(from)
		--: is(from, wire.Reader)
		local all = { available = reading.SbsE(from) }
		--: is(all, CanFormatAnswer)
		return all
	end, done)
end

function call.CanResize(object, type_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(type_, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CanResizeAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CanResize", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(type_)
	end }, "(bts)", function(from)
		--: is(from, wire.Reader)
		local all = { available = reading.SbtsE(from) }
		--: is(all, CanResizeAnswer)
		return all
	end, done)
end

function call.CanCheck(object, type_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(type_, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CanCheckAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CanCheck", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(type_)
	end }, "(bs)", function(from)
		--: is(from, wire.Reader)
		local all = { available = reading.SbsE(from) }
		--: is(all, CanCheckAnswer)
		return all
	end, done)
end

function call.CanRepair(object, type_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(type_, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CanRepairAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CanRepair", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(type_)
	end }, "(bs)", function(from)
		--: is(from, wire.Reader)
		local all = { available = reading.SbsE(from) }
		--: is(all, CanRepairAnswer)
		return all
	end, done)
end

function call.LoopSetup(object, fd, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(fd, libc.Descriptor)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(LoopSetupAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "LoopSetup", signature = "ha{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(fd)
		writing.aDsvE(to, options_)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { resulting_device = from:o() }
		--: is(all, LoopSetupAnswer)
		return all
	end, done)
end

function call.MDRaidCreate(object, blocks, level, name, chunk, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(blocks, List(String))
	--: is(level, String)
	--: is(name, String)
	--: is(chunk, wire.Integer64)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(MDRaidCreateAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "MDRaidCreate", signature = "aossta{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.ao(to, blocks)
		to:s(level)
		to:s(name)
		to:t(chunk)
		writing.aDsvE(to, options_)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { resulting_array = from:o() }
		--: is(all, MDRaidCreateAnswer)
		return all
	end, done)
end

-- Only for programs that still use it.
function call.EnableModules(object, enable, options, done)
	--: is(object, services.ObjectProxy)
	--: is(enable, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EnableModules", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(enable)
	end }, "", calls.read_empty_reply, done)
end

function call.EnableModule(object, name, enable, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(enable, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EnableModule", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
		to:b(enable)
	end }, "", calls.read_empty_reply, done)
end

function call.GetBlockDevices(object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetBlockDevicesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetBlockDevices", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "ao", function(from)
		--: is(from, wire.Reader)
		local all = { block_objects = reading.ao(from) }
		--: is(all, GetBlockDevicesAnswer)
		return all
	end, done)
end

function call.GetDrives(object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetDrivesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetDrives", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "ao", function(from)
		--: is(from, wire.Reader)
		local all = { drive_objects = reading.ao(from) }
		--: is(all, GetDrivesAnswer)
		return all
	end, done)
end

function call.ResolveDevice(object, devspec, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(devspec, Map(String, values.Variant))
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ResolveDeviceAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResolveDevice", signature = "a{sv}a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, devspec)
		writing.aDsvE(to, options_)
	end }, "ao", function(from)
		--: is(from, wire.Reader)
		local all = { devices = reading.ao(from) }
		--: is(all, ResolveDeviceAnswer)
		return all
	end, done)
end

function read.Version(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Version", "s", calls.readers.s, options, done)
end

function read.SupportedFilesystems(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupportedFilesystems", "as", reading.as, options, done)
end

function read.SupportedEncryptionTypes(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupportedEncryptionTypes", "as", reading.as, options, done)
end

function read.DefaultEncryptionType(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultEncryptionType", "s", calls.readers.s, options, done)
end

local ROWS = {
	["Version"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Version = from:s()
	end },
	["SupportedFilesystems"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupportedFilesystems = reading.as(from)
	end },
	["SupportedEncryptionTypes"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupportedEncryptionTypes = reading.as(from)
	end },
	["DefaultEncryptionType"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultEncryptionType = from:s()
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
		Version = calls.newer(all.Version, old.Version),
		SupportedFilesystems = calls.newer(all.SupportedFilesystems, old.SupportedFilesystems),
		SupportedEncryptionTypes = calls.newer(all.SupportedEncryptionTypes, old.SupportedEncryptionTypes),
		DefaultEncryptionType = calls.newer(all.DefaultEncryptionType, old.DefaultEncryptionType)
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
