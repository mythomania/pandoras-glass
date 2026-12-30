-- org.freedesktop.portal.Settings, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.portal.Settings.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.portal.Settings"

--: ReadAllAnswer = { value = Map(String, Map(String, values.Variant)) }
--: ReadAnswer = { value = values.Variant }
--: ReadOneAnswer = { value = values.Variant }
--: SettingChangedSignal = { namespace = String, key = String, value = values.Variant }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { version = Optional(Number) }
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

function reading.aDsaDsvEE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, Map(String, values.Variant)))
	local map = wire.map(from, calls.readers.s, reading.aDsvE)
	--: is(map, Map(String, Map(String, values.Variant)))
	return map
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function call.ReadAll(object, namespaces, options, done)
	--: is(object, services.ObjectProxy)
	--: is(namespaces, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReadAllAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReadAll", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, namespaces)
	end }, "a{sa{sv}}", function(from)
		--: is(from, wire.Reader)
		local all = { value = reading.aDsaDsvEE(from) }
		--: is(all, ReadAllAnswer)
		return all
	end, done)
end

-- Only for programs that still use it.
function call.Read(object, namespace, key, options, done)
	--: is(object, services.ObjectProxy)
	--: is(namespace, String)
	--: is(key, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReadAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Read", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(namespace)
		to:s(key)
	end }, "v", function(from)
		--: is(from, wire.Reader)
		local all = { value = values.read_variant(from) }
		--: is(all, ReadAnswer)
		return all
	end, done)
end

function call.ReadOne(object, namespace, key, options, done)
	--: is(object, services.ObjectProxy)
	--: is(namespace, String)
	--: is(key, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReadOneAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReadOne", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(namespace)
		to:s(key)
	end }, "v", function(from)
		--: is(from, wire.Reader)
		local all = { value = values.read_variant(from) }
		--: is(all, ReadOneAnswer)
		return all
	end, done)
end

function hear.SettingChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(SettingChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "SettingChanged", "ssv", function(from)
		--: is(from, wire.Reader)
		local all = { namespace = from:s(), key = from:s(), value = values.read_variant(from) }
		--: is(all, SettingChangedSignal)
		return all
	end, heard)
end

function read.version(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "version", "u", calls.readers.u, options, done)
end

local ROWS = {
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

return { call = call, read = read, hear = hear, NAME = NAME, follow = follow }
