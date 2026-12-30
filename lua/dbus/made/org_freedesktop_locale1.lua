-- org.freedesktop.locale1, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.locale1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.locale1"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Locale = Optional(List(String)),
--:     X11Layout = Optional(String),
--:     X11Model = Optional(String),
--:     X11Variant = Optional(String),
--:     X11Options = Optional(String),
--:     VConsoleKeymap = Optional(String),
--:     VConsoleKeymapToggle = Optional(String) }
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

function call.SetLocale(object, locale, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(locale, List(String))
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLocale", signature = "asb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, locale)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.SetVConsoleKeyboard(object, keymap, keymap_toggle, convert, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(keymap, String)
	--: is(keymap_toggle, String)
	--: is(convert, Boolean)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetVConsoleKeyboard", signature = "ssbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(keymap)
		to:s(keymap_toggle)
		to:b(convert)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.SetX11Keyboard(object, layout, model, variant, options_, convert, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(layout, String)
	--: is(model, String)
	--: is(variant, String)
	--: is(options_, String)
	--: is(convert, Boolean)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetX11Keyboard", signature = "ssssbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(layout)
		to:s(model)
		to:s(variant)
		to:s(options_)
		to:b(convert)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function read.Locale(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Locale", "as", reading.as, options, done)
end

function read.X11Layout(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "X11Layout", "s", calls.readers.s, options, done)
end

function read.X11Model(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "X11Model", "s", calls.readers.s, options, done)
end

function read.X11Variant(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "X11Variant", "s", calls.readers.s, options, done)
end

function read.X11Options(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "X11Options", "s", calls.readers.s, options, done)
end

function read.VConsoleKeymap(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "VConsoleKeymap", "s", calls.readers.s, options, done)
end

function read.VConsoleKeymapToggle(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "VConsoleKeymapToggle", "s", calls.readers.s, options, done)
end

local ROWS = {
	["Locale"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Locale = reading.as(from)
	end },
	["X11Layout"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.X11Layout = from:s()
	end },
	["X11Model"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.X11Model = from:s()
	end },
	["X11Variant"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.X11Variant = from:s()
	end },
	["X11Options"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.X11Options = from:s()
	end },
	["VConsoleKeymap"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.VConsoleKeymap = from:s()
	end },
	["VConsoleKeymapToggle"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.VConsoleKeymapToggle = from:s()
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
		Locale = calls.newer(all.Locale, old.Locale),
		X11Layout = calls.newer(all.X11Layout, old.X11Layout),
		X11Model = calls.newer(all.X11Model, old.X11Model),
		X11Variant = calls.newer(all.X11Variant, old.X11Variant),
		X11Options = calls.newer(all.X11Options, old.X11Options),
		VConsoleKeymap = calls.newer(all.VConsoleKeymap, old.VConsoleKeymap),
		VConsoleKeymapToggle = calls.newer(all.VConsoleKeymapToggle, old.VConsoleKeymapToggle)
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
