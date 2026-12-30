-- org.freedesktop.UDisks2.Encrypted, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.UDisks2.Encrypted.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.UDisks2.Encrypted"

--: UnlockAnswer = { cleartext_device = String }
--: Struct_saDsvE = { item1 = String, item2 = Map(String, values.Variant) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { ChildConfiguration = Optional(List(Struct_saDsvE)),
--:     HintEncryptionType = Optional(String),
--:     MetadataSize = Optional(wire.Integer64),
--:     CleartextDevice = Optional(String) }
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

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.Unlock(object, passphrase, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(passphrase, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(UnlockAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Unlock", signature = "sa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(passphrase)
		writing.aDsvE(to, options_)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { cleartext_device = from:o() }
		--: is(all, UnlockAnswer)
		return all
	end, done)
end

function call.Lock(object, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Lock", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.ChangePassphrase(object, passphrase, new_passphrase, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(passphrase, String)
	--: is(new_passphrase, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ChangePassphrase", signature = "ssa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(passphrase)
		to:s(new_passphrase)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.Resize(object, size, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(size, wire.Integer64)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Resize", signature = "ta{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(size)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.Convert(object, target_version, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(target_version, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Convert", signature = "sa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(target_version)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.HeaderBackup(object, backup_file, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(backup_file, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "HeaderBackup", signature = "sa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(backup_file)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function read.ChildConfiguration(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_saDsvE)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ChildConfiguration", "a(sa{sv})", reading.aSsaDsvEE, options, done)
end

function read.HintEncryptionType(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HintEncryptionType", "s", calls.readers.s, options, done)
end

function read.MetadataSize(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MetadataSize", "t", calls.readers.t, options, done)
end

function read.CleartextDevice(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CleartextDevice", "o", calls.readers.o, options, done)
end

local ROWS = {
	["ChildConfiguration"] = { signature = "a(sa{sv})", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ChildConfiguration = reading.aSsaDsvEE(from)
	end },
	["HintEncryptionType"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HintEncryptionType = from:s()
	end },
	["MetadataSize"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MetadataSize = from:t()
	end },
	["CleartextDevice"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CleartextDevice = from:o()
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
		ChildConfiguration = calls.newer(all.ChildConfiguration, old.ChildConfiguration),
		HintEncryptionType = calls.newer(all.HintEncryptionType, old.HintEncryptionType),
		MetadataSize = calls.newer(all.MetadataSize, old.MetadataSize),
		CleartextDevice = calls.newer(all.CleartextDevice, old.CleartextDevice)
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
