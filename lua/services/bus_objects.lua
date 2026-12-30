-- What a program on a bus has, all of it at one time, for programs with org.freedesktop.DBus.ObjectManager.
--
--   bus_objects.find(steps, object, fail, next): next(Objects) once, or fail(Trouble). object: the one with the ObjectManager
--   bus_objects.listen(object) -> listen(changed) -> stop, as services.polling wants it: whatever changes in it
--   Objects: by path, then by interface, then by property: dbus.variant_values' Variants. bus_objects.text(properties, name), number, flag, texts (none: empty), numbers of whole ones:
--     what is in one, nil if it isn't there or of another kind. The empty text and the path "/", which stands for no object, are nil, too
--   bus_objects.each(objects, interface) -> a list of { path, own }: those that have it, sorted by path
local bus_outcomes = require("services.bus_outcomes")
local live = require("dbus.mirrored_objects")
local results = require("results")
local services = require("dbus.service")
local values = require("dbus.variant_values")

local M = {}

--: Properties = Map(String, values.Variant)
--: Objects = Map(String, Map(String, Properties))
--: Each = { path = String, interface_properties = Properties, properties_by_interface = Map(String, Properties) }

M.OPTIONS = { timeout_ms = bus_outcomes.WITHIN_MS } --: is(M.OPTIONS, services.CallOptions)

function M.get_managed_objects(steps, object, fail, next_)
	--: is(steps, results.OperationSequence)
	--: is(object, services.ObjectProxy)
	--: is(fail, Function({ results.ErrorResult }, {}))
	--: is(next_, Function({ Objects }, {}))
	--: returns()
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

function M.listen(object)
	--: is(object, services.ObjectProxy)
	--: returns(Function({ Function({}, {}) }, { Function({}, {}) }))
	return function(changed) return live.objects(object, M.OPTIONS, function() changed() end).stop end
end

function M.text(own, name)
	--: is(own, Optional(Properties))
	--: is(name, String)
	--: returns(Optional(String))
	local value = own and values.find_value(own, name)
	local text = value and (values.as_text(value) or values.as_bytes(value))
	return text ~= "" and text ~= "/" and text or nil
end
function M.number(own, name)
	--: is(own, Optional(Properties))
	--: is(name, String)
	--: returns(Optional(Number))
	local value = own and values.find_value(own, name)
	if not value then return nil end
	local whole = values.as_whole(value)
	return values.as_number(value) or whole and tonumber(whole) or nil
end
function M.flag(own, name)
	--: is(own, Optional(Properties))
	--: is(name, String)
	--: returns(Boolean)
	local value = own and values.find_value(own, name)
	return value and values.as_flag(value) or false
end
function M.texts(own, name)
	--: is(own, Optional(Properties))
	--: is(name, String)
	--: returns(List(String))
	local value, all = own and values.find_value(own, name), {}
	--: is(all, List(String))
	for _, one in ipairs(value and values.as_items(value) or {}) do all[#all + 1] = values.as_text(one) or values.as_bytes(one) end
	return all
end

function M.list_objects_with_interface(objects, interface)
	--: is(objects, Objects)
	--: is(interface, String)
	--: returns(List(Each))
	local all = {} --: is(all, List(Each))
	for path, interfaces in pairs(objects) do
		local own = interfaces[interface]
		if own then all[#all + 1] = { path = path, interface_properties = own, properties_by_interface = interfaces } end
	end
	table.sort(all, function(a, b) return a.path < b.path end)
	return all
end

return M
