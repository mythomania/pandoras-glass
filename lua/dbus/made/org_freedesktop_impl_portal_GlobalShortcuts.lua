-- org.freedesktop.impl.portal.GlobalShortcuts, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.impl.portal.GlobalShortcuts.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.impl.portal.GlobalShortcuts"

--: CreateSessionAnswer = { response = Number, results = Map(String, values.Variant) }
--: Struct_saDsvE = { item1 = String, item2 = Map(String, values.Variant) }
--: BindShortcutsAnswer = { response = Number, results = Map(String, values.Variant) }
--: ListShortcutsAnswer = { response = Number, results = Map(String, values.Variant) }
--: ActivatedSignal = { session_handle = String, shortcut_id = String, timestamp = wire.Integer64, options_ = Map(String, values.Variant) }
--: DeactivatedSignal = { session_handle = String, shortcut_id = String, timestamp = wire.Integer64, options_ = Map(String, values.Variant) }
--: ShortcutsChangedSignal = { session_handle = String, shortcuts = List(Struct_saDsvE) }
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

function writing.SsaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_saDsvE)
	--: returns()
	to:struct()
	to:s(value.item1)
	writing.aDsvE(to, value.item2)
end

function writing.aSsaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_saDsvE))
	--: returns()
	wire.write_items(to, 8, value, writing.SsaDsvEE)
end

function call.CreateSession(object, handle, session_handle, app_id, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(session_handle, String)
	--: is(app_id, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CreateSessionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreateSession", signature = "oosa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:o(session_handle)
		to:s(app_id)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, CreateSessionAnswer)
		return all
	end, done)
end

function call.BindShortcuts(object, handle, session_handle, shortcuts, parent_window, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(session_handle, String)
	--: is(shortcuts, List(Struct_saDsvE))
	--: is(parent_window, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(BindShortcutsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "BindShortcuts", signature = "ooa(sa{sv})sa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:o(session_handle)
		writing.aSsaDsvEE(to, shortcuts)
		to:s(parent_window)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, BindShortcutsAnswer)
		return all
	end, done)
end

function call.ListShortcuts(object, handle, session_handle, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(session_handle, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListShortcutsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListShortcuts", signature = "oo", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:o(session_handle)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, ListShortcutsAnswer)
		return all
	end, done)
end

function call.ConfigureShortcuts(object, session_handle, parent_window, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(parent_window, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ConfigureShortcuts", signature = "osa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		to:s(parent_window)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function hear.Activated(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ActivatedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Activated", "osta{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { session_handle = from:o(), shortcut_id = from:s(), timestamp = from:t(), options_ = reading.aDsvE(from) }
		--: is(all, ActivatedSignal)
		return all
	end, heard)
end

function hear.Deactivated(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(DeactivatedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Deactivated", "osta{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { session_handle = from:o(), shortcut_id = from:s(), timestamp = from:t(), options_ = reading.aDsvE(from) }
		--: is(all, DeactivatedSignal)
		return all
	end, heard)
end

function hear.ShortcutsChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ShortcutsChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "ShortcutsChanged", "oa(sa{sv})", function(from)
		--: is(from, wire.Reader)
		local all = { session_handle = from:o(), shortcuts = reading.aSsaDsvEE(from) }
		--: is(all, ShortcutsChangedSignal)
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
