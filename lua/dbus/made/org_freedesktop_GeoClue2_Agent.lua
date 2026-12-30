-- org.freedesktop.GeoClue2.Agent, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.GeoClue2.Agent.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.GeoClue2.Agent"

--: AuthorizeAppAnswer = { authorized = Boolean, allowed_accuracy_level = Number }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { MaxAccuracyLevel = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}

function call.AuthorizeApp(object, desktop_id, req_accuracy_level, options, done)
	--: is(object, services.ObjectProxy)
	--: is(desktop_id, String)
	--: is(req_accuracy_level, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AuthorizeAppAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AuthorizeApp", signature = "su", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(desktop_id)
		to:u(req_accuracy_level)
	end }, "bu", function(from)
		--: is(from, wire.Reader)
		local all = { authorized = from:b(), allowed_accuracy_level = from:u() }
		--: is(all, AuthorizeAppAnswer)
		return all
	end, done)
end

function read.MaxAccuracyLevel(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MaxAccuracyLevel", "u", calls.readers.u, options, done)
end

local ROWS = {
	["MaxAccuracyLevel"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MaxAccuracyLevel = from:u()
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
		MaxAccuracyLevel = calls.newer(all.MaxAccuracyLevel, old.MaxAccuracyLevel)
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
