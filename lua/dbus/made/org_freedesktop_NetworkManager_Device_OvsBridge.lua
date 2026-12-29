-- org.freedesktop.NetworkManager.Device.OvsBridge, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.freedesktop.NetworkManager.Device.OvsBridge.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.live")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "org.freedesktop.NetworkManager.Device.OvsBridge"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Slaves = Optional(List(String)) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local read = {}
local reading = {}

function reading.ao(from)
	--: is(from, wire.Reader)
	local list = wire.items(from, 4, calls.reading.o)
	--: is(list, List(String))
	return list
end
--: is_function(reading.ao, { wire.Reader }, { List(String) })

function read.Slaves(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	return calls.read(object, NAME, "Slaves", "ao", reading.ao, options, done)
end

local ROWS = {
	["Slaves"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Slaves = reading.ao(from)
	end },
}
--: is(ROWS, Map(String, Row))

local function read_onto(old, from)
	--: is(old, Properties)
	--: is(from, wire.Reader)
	local all = {}
	--: is(all, Properties)
	calls.each_property(from, function(name, signature)
		local row = ROWS[name]
		if not row or row.signature ~= signature then return false end
		row.read(from, all)
		return true
	end)
	return {
		Slaves = calls.newer(all.Slaves, old.Slaves)
	}
end
--: is_function(read_onto, { Properties, wire.Reader }, { Properties })

-- All of its properties, now and whenever some change (dbus.live).
local function follow(object, options, tell)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(tell, Function({ Optional(Properties), Optional(problems.Problem) }, {}))
	local none = {}
	--: is(none, Properties)
	return live.kept(object, NAME, options, none, read_onto, tell)
end

return { read = read, NAME = NAME, follow = follow }
