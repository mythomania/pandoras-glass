-- What a program on a bus has, all of it at one time, for programs with org.freedesktop.DBus.ObjectManager.
--
--   bus_objects.find(steps, object, fail, next): next(Objects) once, or fail(Trouble). object: the one with the ObjectManager
--   bus_objects.listen(object) -> listen(changed) -> stop, as services.looked_again wants it: whatever changes in it
--   Objects: by path, then by interface, then by property: dbus.values' Variants. bus_objects.text(properties, name), number, flag, texts (none: empty), numbers of whole ones:
--     what is in one, nil if it isn't there or of another kind. The empty text and the path "/", which stands for no object, are nil, too
--   bus_objects.each(objects, interface) -> a list of { path, own }: those that have it, sorted by path
local bus_outcomes = require("services.bus_outcomes")
local live = require("dbus.live")
local results = require("results")
local services = require("dbus.service")
local values = require("dbus.values")

local M = {}

--: Properties = Map(String, values.Variant)
--: Objects = Map(String, Map(String, Properties))
--: Each = { path = String, own = Properties, all = Map(String, Properties) }

M.OPTIONS = { within = bus_outcomes.WITHIN_MS } --: is(M.OPTIONS, services.Options)

function M.find(steps, object, fail, next_)
	--: is(steps, results.Steps)
	--: is(object, services.Object)
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({ Objects }, {}))
	bus_outcomes.ask(steps, false, function(done)
		local own = { stop = function() end }
		local following = live.objects(object, M.OPTIONS, function(all, problem)
			own.stop()
			done(all, problem)
		end)
		own.stop = following.stop
		return following.stop
	end, fail, next_)
end
--: is_function(M.find, { results.Steps, services.Object, Function({ results.Trouble }, {}), Function({ Objects }, {}) }, {})

function M.listen(object)
	--: is(object, services.Object)
	return function(changed) return live.objects(object, M.OPTIONS, function() changed() end).stop end
end
--: is_function(M.listen, { services.Object }, { Function({ Function({}, {}) }, { Function({}, {}) }) })

function M.text(own, name)
	--: is(own, Optional(Properties))
	--: is(name, String)
	local value = own and values.get(own, name)
	local text = value and (values.as_text(value) or values.as_bytes(value))
	return text ~= "" and text ~= "/" and text or nil
end
--: is_function(M.text, { Optional(Properties), String }, { Optional(String) })
function M.number(own, name)
	--: is(own, Optional(Properties))
	--: is(name, String)
	local value = own and values.get(own, name)
	if not value then return nil end
	local whole = values.as_whole(value)
	return values.as_number(value) or whole and tonumber(whole) or nil
end
--: is_function(M.number, { Optional(Properties), String }, { Optional(Number) })
function M.flag(own, name)
	--: is(own, Optional(Properties))
	--: is(name, String)
	local value = own and values.get(own, name)
	return value and values.as_flag(value) or false
end
--: is_function(M.flag, { Optional(Properties), String }, { Boolean })
function M.texts(own, name)
	--: is(own, Optional(Properties))
	--: is(name, String)
	local value, all = own and values.get(own, name), {}
	--: is(all, List(String))
	for _, one in ipairs(value and values.as_items(value) or {}) do all[#all + 1] = values.as_text(one) or values.as_bytes(one) end
	return all
end
--: is_function(M.texts, { Optional(Properties), String }, { List(String) })

function M.each(objects, interface)
	--: is(objects, Objects)
	--: is(interface, String)
	local all = {} --: is(all, List(Each))
	for path, interfaces in pairs(objects) do
		local own = interfaces[interface]
		if own then all[#all + 1] = { path = path, own = own, all = interfaces } end
	end
	table.sort(all, function(a, b) return a.path < b.path end)
	return all
end
--: is_function(M.each, { Objects, String }, { List(Each) })

return M
