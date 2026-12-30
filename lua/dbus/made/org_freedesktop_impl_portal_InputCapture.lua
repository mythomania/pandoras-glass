-- org.freedesktop.impl.portal.InputCapture, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.impl.portal.InputCapture.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.impl.portal.InputCapture"

--: CreateSessionAnswer = { response = Number, results = Map(String, values.Variant) }
--: CreateSession2Answer = { results = Map(String, values.Variant) }
--: StartAnswer = { response = Number, results = Map(String, values.Variant) }
--: GetZonesAnswer = { response = Number, results = Map(String, values.Variant) }
--: SetPointerBarriersAnswer = { response = Number, results = Map(String, values.Variant) }
--: EnableAnswer = { response = Number, results = Map(String, values.Variant) }
--: DisableAnswer = { response = Number, results = Map(String, values.Variant) }
--: ReleaseAnswer = { response = Number, results = Map(String, values.Variant) }
--: ConnectToEISAnswer = { fd = libc.Descriptor }
--: DisabledSignal = { session_handle = String, options_ = Map(String, values.Variant) }
--: ActivatedSignal = { session_handle = String, options_ = Map(String, values.Variant) }
--: DeactivatedSignal = { session_handle = String, options_ = Map(String, values.Variant) }
--: ZonesChangedSignal = { session_handle = String, options_ = Map(String, values.Variant) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { SupportedCapabilities = Optional(Number),
--:     version = Optional(Number) }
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

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function writing.aaDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Map(String, values.Variant)))
	--: returns()
	wire.write_items(to, 4, value, writing.aDsvE)
end

function call.CreateSession(object, handle, session_handle, app_id, parent_window, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(session_handle, String)
	--: is(app_id, String)
	--: is(parent_window, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CreateSessionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreateSession", signature = "oossa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:o(session_handle)
		to:s(app_id)
		to:s(parent_window)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, CreateSessionAnswer)
		return all
	end, done)
end

function call.CreateSession2(object, session_handle, app_id, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(app_id, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CreateSession2Answer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreateSession2", signature = "osa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		to:s(app_id)
		writing.aDsvE(to, options_)
	end }, "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { results = reading.aDsvE(from) }
		--: is(all, CreateSession2Answer)
		return all
	end, done)
end

function call.Start(object, handle, session_handle, app_id, parent_window, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(session_handle, String)
	--: is(app_id, String)
	--: is(parent_window, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(StartAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Start", signature = "oossa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:o(session_handle)
		to:s(app_id)
		to:s(parent_window)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, StartAnswer)
		return all
	end, done)
end

function call.GetZones(object, handle, session_handle, app_id, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(session_handle, String)
	--: is(app_id, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetZonesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetZones", signature = "oosa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:o(session_handle)
		to:s(app_id)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, GetZonesAnswer)
		return all
	end, done)
end

function call.SetPointerBarriers(object, handle, session_handle, app_id, options_, barriers, zone_set, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(session_handle, String)
	--: is(app_id, String)
	--: is(options_, Map(String, values.Variant))
	--: is(barriers, List(Map(String, values.Variant)))
	--: is(zone_set, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(SetPointerBarriersAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetPointerBarriers", signature = "oosa{sv}aa{sv}u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:o(session_handle)
		to:s(app_id)
		writing.aDsvE(to, options_)
		writing.aaDsvE(to, barriers)
		to:u(zone_set)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, SetPointerBarriersAnswer)
		return all
	end, done)
end

function call.Enable(object, session_handle, app_id, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(app_id, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(EnableAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Enable", signature = "osa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		to:s(app_id)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, EnableAnswer)
		return all
	end, done)
end

function call.Disable(object, session_handle, app_id, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(app_id, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DisableAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Disable", signature = "osa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		to:s(app_id)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, DisableAnswer)
		return all
	end, done)
end

function call.Release(object, session_handle, app_id, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(app_id, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReleaseAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Release", signature = "osa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		to:s(app_id)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, ReleaseAnswer)
		return all
	end, done)
end

function call.ConnectToEIS(object, session_handle, app_id, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(app_id, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ConnectToEISAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ConnectToEIS", signature = "osa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		to:s(app_id)
		writing.aDsvE(to, options_)
	end }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { fd = from:h() }
		--: is(all, ConnectToEISAnswer)
		return all
	end, done)
end

function hear.Disabled(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(DisabledSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Disabled", "oa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { session_handle = from:o(), options_ = reading.aDsvE(from) }
		--: is(all, DisabledSignal)
		return all
	end, heard)
end

function hear.Activated(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ActivatedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Activated", "oa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { session_handle = from:o(), options_ = reading.aDsvE(from) }
		--: is(all, ActivatedSignal)
		return all
	end, heard)
end

function hear.Deactivated(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(DeactivatedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Deactivated", "oa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { session_handle = from:o(), options_ = reading.aDsvE(from) }
		--: is(all, DeactivatedSignal)
		return all
	end, heard)
end

function hear.ZonesChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ZonesChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "ZonesChanged", "oa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { session_handle = from:o(), options_ = reading.aDsvE(from) }
		--: is(all, ZonesChangedSignal)
		return all
	end, heard)
end

function read.SupportedCapabilities(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupportedCapabilities", "u", calls.readers.u, options, done)
end

function read.version(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "version", "u", calls.readers.u, options, done)
end

local ROWS = {
	["SupportedCapabilities"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupportedCapabilities = from:u()
	end },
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
		SupportedCapabilities = calls.newer(all.SupportedCapabilities, old.SupportedCapabilities),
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
