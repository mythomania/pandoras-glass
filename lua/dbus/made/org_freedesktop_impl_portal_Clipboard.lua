-- org.freedesktop.impl.portal.Clipboard, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.impl.portal.Clipboard.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.impl.portal.Clipboard"

--: SelectionWriteAnswer = { fd = libc.Descriptor }
--: SelectionReadAnswer = { fd = libc.Descriptor }
--: SelectionOwnerChangedSignal = { session_handle = String, options_ = Map(String, values.Variant) }
--: SelectionTransferSignal = { session_handle = String, mime_type = String, serial = Number }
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

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.RequestClipboard(object, session_handle, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RequestClipboard", signature = "oa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.SetSelection(object, session_handle, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetSelection", signature = "oa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.SelectionWrite(object, session_handle, serial, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(serial, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(SelectionWriteAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SelectionWrite", signature = "ou", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		to:u(serial)
	end }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { fd = from:h() }
		--: is(all, SelectionWriteAnswer)
		return all
	end, done)
end

function call.SelectionWriteDone(object, session_handle, serial, success, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(serial, Number)
	--: is(success, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SelectionWriteDone", signature = "oub", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		to:u(serial)
		to:b(success)
	end }, "", calls.read_empty_reply, done)
end

function call.SelectionRead(object, session_handle, mime_type, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(mime_type, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(SelectionReadAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SelectionRead", signature = "os", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
		to:s(mime_type)
	end }, "h", function(from)
		--: is(from, wire.Reader)
		local all = { fd = from:h() }
		--: is(all, SelectionReadAnswer)
		return all
	end, done)
end

function hear.SelectionOwnerChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(SelectionOwnerChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "SelectionOwnerChanged", "oa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { session_handle = from:o(), options_ = reading.aDsvE(from) }
		--: is(all, SelectionOwnerChangedSignal)
		return all
	end, heard)
end

function hear.SelectionTransfer(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(SelectionTransferSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "SelectionTransfer", "osu", function(from)
		--: is(from, wire.Reader)
		local all = { session_handle = from:o(), mime_type = from:s(), serial = from:u() }
		--: is(all, SelectionTransferSignal)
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
