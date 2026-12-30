-- org.freedesktop.portal.Print, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.portal.Print.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.portal.Print"

--: PreparePrintAnswer = { handle = String }
--: PrintAnswer = { handle = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { version = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local writing = {}

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.PreparePrint(object, parent_window, title, settings, page_setup, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(parent_window, String)
	--: is(title, String)
	--: is(settings, Map(String, values.Variant))
	--: is(page_setup, Map(String, values.Variant))
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(PreparePrintAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PreparePrint", signature = "ssa{sv}a{sv}a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(parent_window)
		to:s(title)
		writing.aDsvE(to, settings)
		writing.aDsvE(to, page_setup)
		writing.aDsvE(to, options_)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { handle = from:o() }
		--: is(all, PreparePrintAnswer)
		return all
	end, done)
end

function call.Print(object, parent_window, title, fd, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(parent_window, String)
	--: is(title, String)
	--: is(fd, libc.Descriptor)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(PrintAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Print", signature = "ssha{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(parent_window)
		to:s(title)
		to:h(fd)
		writing.aDsvE(to, options_)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { handle = from:o() }
		--: is(all, PrintAnswer)
		return all
	end, done)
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

return { call = call, read = read, NAME = NAME, follow = follow }
