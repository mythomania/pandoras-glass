-- org.freedesktop.Flatpak.Authenticator, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.Flatpak.Authenticator.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.Flatpak.Authenticator"

--: Struct_ssiaDsvE = { item1 = String, item2 = String, item3 = Number, item4 = Map(String, values.Variant) }
--: RequestRefTokensAnswer = { handle = String }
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

function writing.SssiaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_ssiaDsvE)
	--: returns()
	to:struct()
	to:s(value.item1)
	to:s(value.item2)
	to:i(value.item3)
	writing.aDsvE(to, value.item4)
end

function writing.aSssiaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_ssiaDsvE))
	--: returns()
	wire.write_items(to, 8, value, writing.SssiaDsvEE)
end

function call.RequestRefTokens(object, handle_token, authenticator_options, remote, remote_uri, refs, options_, parent_window, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle_token, String)
	--: is(authenticator_options, Map(String, values.Variant))
	--: is(remote, String)
	--: is(remote_uri, String)
	--: is(refs, List(Struct_ssiaDsvE))
	--: is(options_, Map(String, values.Variant))
	--: is(parent_window, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RequestRefTokensAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RequestRefTokens", signature = "sa{sv}ssa(ssia{sv})a{sv}s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(handle_token)
		writing.aDsvE(to, authenticator_options)
		to:s(remote)
		to:s(remote_uri)
		writing.aSssiaDsvEE(to, refs)
		writing.aDsvE(to, options_)
		to:s(parent_window)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { handle = from:o() }
		--: is(all, RequestRefTokensAnswer)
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
