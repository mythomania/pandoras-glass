-- org.freedesktop.ModemManager1.Cbm, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.ModemManager1.Cbm.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.ModemManager1.Cbm"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { State = Optional(Number),
--:     Text = Optional(String),
--:     Channel = Optional(Number),
--:     MessageCode = Optional(Number),
--:     Update = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}

function read.State(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "State", "u", calls.readers.u, options, done)
end

function read.Text(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Text", "s", calls.readers.s, options, done)
end

function read.Channel(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Channel", "u", calls.readers.u, options, done)
end

function read.MessageCode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MessageCode", "u", calls.readers.u, options, done)
end

function read.Update(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Update", "u", calls.readers.u, options, done)
end

local ROWS = {
	["State"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.State = from:u()
	end },
	["Text"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Text = from:s()
	end },
	["Channel"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Channel = from:u()
	end },
	["MessageCode"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MessageCode = from:u()
	end },
	["Update"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Update = from:u()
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
		State = calls.newer(all.State, old.State),
		Text = calls.newer(all.Text, old.Text),
		Channel = calls.newer(all.Channel, old.Channel),
		MessageCode = calls.newer(all.MessageCode, old.MessageCode),
		Update = calls.newer(all.Update, old.Update)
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

return { read = read, NAME = NAME, follow = follow }
